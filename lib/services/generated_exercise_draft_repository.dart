import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// Persists generated exercise drafts separately from the approved exercise
/// library. Drafts never become catalogue entries through this repository.
class GeneratedExerciseDraftRepository {
  GeneratedExerciseDraftRepository._();

  static final instance = GeneratedExerciseDraftRepository._();

  Future<Database> _database() async {
    final db = await AppDatabase.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS generated_exercise_drafts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        age_group TEXT NOT NULL CHECK(age_group IN ('براعم','ناشئين')),
        wrestling_style TEXT NOT NULL,
        experience_level TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        scientific_review_status TEXT NOT NULL DEFAULT 'pending'
          CHECK(scientific_review_status IN ('pending','approved','rejected')),
        coach_approval_status TEXT NOT NULL DEFAULT 'pending'
          CHECK(coach_approval_status IN ('pending','approved','rejected')),
        scientific_review_note TEXT,
        coach_note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS generated_draft_session_links(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        draft_id INTEGER NOT NULL,
        session_id INTEGER NOT NULL,
        section TEXT NOT NULL CHECK(section IN ('الإحماء','الجزء الرئيسي','التهدئة')),
        created_at TEXT NOT NULL,
        UNIQUE(draft_id, session_id),
        FOREIGN KEY(draft_id) REFERENCES generated_exercise_drafts(id) ON DELETE CASCADE,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE
      )
    ''');
    return db;
  }

  Future<int> saveDraft(Map<String, Object?> exercise) async {
    if (exercise['generation_origin'] != 'ai_generated_draft' ||
        exercise['catalog_status'] != 'draft_not_in_catalog') {
      throw ArgumentError('لا يمكن حفظ سجل لا يحمل تصنيف مسودة تدريب مولّد.');
    }
    final db = await _database();
    final now = DateTime.now().toIso8601String();
    return db.insert('generated_exercise_drafts', {
      'name': exercise['name']?.toString() ?? 'تدريب مولّد',
      'age_group': exercise['age_group'],
      'wrestling_style': exercise['wrestling_style'],
      'experience_level': exercise['training_level'],
      'payload_json': jsonEncode(exercise),
      'scientific_review_status': 'pending',
      'coach_approval_status': 'pending',
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getDrafts({
    String? ageGroup,
    String? wrestlingStyle,
  }) async {
    final db = await _database();
    final clauses = <String>[
      if (ageGroup != null) 'age_group = ?',
      if (wrestlingStyle != null) 'wrestling_style = ?',
    ];
    final arguments = <Object?>[
      if (ageGroup != null) ageGroup,
      if (wrestlingStyle != null) wrestlingStyle,
    ];
    final rows = await db.query(
      'generated_exercise_drafts',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : arguments,
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map((row) {
      final result = Map<String, Object?>.from(row);
      try {
        result['exercise'] = Map<String, Object?>.from(
          jsonDecode(row['payload_json']?.toString() ?? '{}') as Map,
        );
      } catch (_) {
        result['exercise'] = <String, Object?>{};
      }
      return result;
    }).toList();
  }


  Future<List<Map<String, Object?>>> getApprovedDrafts() async {
    final db = await _database();
    return db.query(
      'generated_exercise_drafts',
      where: "scientific_review_status = 'approved' AND coach_approval_status = 'approved'",
      orderBy: 'updated_at DESC, id DESC',
    );
  }

  Future<int> attachApprovedDraft({
    required int draftId,
    required int sessionId,
    required String section,
  }) async {
    if (!{'الإحماء', 'الجزء الرئيسي', 'التهدئة'}.contains(section)) {
      throw ArgumentError('جزء الوحدة غير صالح.');
    }
    final db = await _database();
    final rows = await db.query(
      'generated_exercise_drafts',
      columns: ['scientific_review_status', 'coach_approval_status'],
      where: 'id = ?',
      whereArgs: [draftId],
      limit: 1,
    );
    if (rows.isEmpty ||
        rows.single['scientific_review_status'] != 'approved' ||
        rows.single['coach_approval_status'] != 'approved') {
      throw StateError('لا يمكن ربط التدريب بالوحدة قبل اجتياز المراجعة العلمية واعتماد المدرب.');
    }
    return db.insert('generated_draft_session_links', {
      'draft_id': draftId,
      'session_id': sessionId,
      'section': section,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getSessionDraftLinks(int sessionId) async {
    final db = await _database();
    final rows = await db.rawQuery('''
      SELECT l.id AS link_id, l.section, l.created_at AS linked_at,
             d.id AS draft_id, d.name, d.payload_json,
             d.scientific_review_status, d.coach_approval_status
      FROM generated_draft_session_links l
      JOIN generated_exercise_drafts d ON d.id = l.draft_id
      WHERE l.session_id = ?
      ORDER BY l.id
    ''', [sessionId]);
    return rows.map((row) {
      final result = Map<String, Object?>.from(row);
      try {
        result['exercise'] = Map<String, Object?>.from(
          jsonDecode(row['payload_json']?.toString() ?? '{}') as Map,
        );
      } catch (_) {
        result['exercise'] = <String, Object?>{};
      }
      return result;
    }).toList();
  }

  Future<void> removeSessionDraftLink(int linkId) async {
    final db = await _database();
    await db.delete('generated_draft_session_links', where: 'id = ?', whereArgs: [linkId]);
  }

  Future<void> updateReview({
    required int id,
    required String reviewType,
    required String status,
    String? note,
  }) async {
    const statuses = {'pending', 'approved', 'rejected'};
    if (!statuses.contains(status)) {
      throw ArgumentError('حالة المراجعة غير صالحة.');
    }
    final column = switch (reviewType) {
      'scientific' => 'scientific_review_status',
      'coach' => 'coach_approval_status',
      _ => throw ArgumentError('نوع المراجعة غير صالح.'),
    };
    final db = await _database();
    await db.update(
      'generated_exercise_drafts',
      {
        column: status,
        reviewType == 'scientific' ? 'scientific_review_note' : 'coach_note': note,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
