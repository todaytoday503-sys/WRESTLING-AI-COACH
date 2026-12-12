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

    final draftColumns = await db.rawQuery("PRAGMA table_info(generated_exercise_drafts)");
    final draftColumnNames = draftColumns.map((row) => row['name']?.toString()).toSet();
    if (!draftColumnNames.contains('generation_fingerprint')) {
      await db.execute('ALTER TABLE generated_exercise_drafts ADD COLUMN generation_fingerprint TEXT');
    }
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_generated_draft_fingerprint
      ON generated_exercise_drafts(generation_fingerprint)
      WHERE generation_fingerprint IS NOT NULL AND generation_fingerprint != ''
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
    final columns = await db.rawQuery("PRAGMA table_info(generated_exercise_drafts)");
    final existing = columns.map((row) => row['name']?.toString()).toSet();
    const additions = <String, String>{
      'scientific_reviewer_name': 'TEXT',
      'scientific_reviewed_at': 'TEXT',
      'scientific_review_rationale': 'TEXT',
      'scientific_source_title': 'TEXT',
      'scientific_source_author': 'TEXT',
      'scientific_source_year': 'INTEGER',
      'scientific_source_page': 'TEXT',
      'scientific_source_url': 'TEXT',
      'coach_reviewer_name': 'TEXT',
      'coach_reviewed_at': 'TEXT',
      'catalog_exercise_id': 'INTEGER',
      'promoted_at': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!existing.contains(entry.key)) {
        await db.execute('ALTER TABLE generated_exercise_drafts ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS generated_exercise_draft_review_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        draft_id INTEGER NOT NULL,
        review_stage TEXT NOT NULL CHECK(review_stage IN ('scientific','coach')),
        reviewer_name TEXT NOT NULL,
        previous_status TEXT NOT NULL,
        new_status TEXT NOT NULL,
        rationale TEXT NOT NULL,
        source_title TEXT,
        source_author TEXT,
        source_year INTEGER,
        source_page TEXT,
        source_url TEXT,
        reviewed_at TEXT NOT NULL,
        FOREIGN KEY(draft_id) REFERENCES generated_exercise_drafts(id) ON DELETE CASCADE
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
    final fingerprintParts = [
      exercise['category'], exercise['target_capacities'], exercise['age_group'],
      exercise['wrestling_style'], exercise['training_level'], exercise['task_description'],
    ].map((value) => (value?.toString() ?? '').trim().toLowerCase()).join('|');
    final fingerprint = base64Url.encode(utf8.encode(fingerprintParts));
    await db.insert('generated_exercise_drafts', {
      'generation_fingerprint': fingerprint,
      'name': exercise['name']?.toString() ?? 'تدريب مولّد',
      'age_group': exercise['age_group'],
      'wrestling_style': exercise['wrestling_style'],
      'experience_level': exercise['training_level'],
      'payload_json': jsonEncode(exercise),
      'scientific_review_status': 'pending',
      'coach_approval_status': 'pending',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final rows = await db.query('generated_exercise_drafts', columns: ['id'],
      where: 'generation_fingerprint = ?', whereArgs: [fingerprint], limit: 1);
    if (rows.isEmpty) throw StateError('تعذر حفظ أو استرجاع مسودة التدريب المولّد.');
    return rows.single['id'] as int;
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
    required String reviewerName,
    required String rationale,
    String? sourceTitle,
    String? sourceAuthor,
    int? sourceYear,
    String? sourcePage,
    String? sourceUrl,
  }) async {
    const statuses = {'pending', 'approved', 'rejected'};
    if (!statuses.contains(status)) {
      throw ArgumentError('حالة المراجعة غير صالحة.');
    }
    final cleanReviewer = reviewerName.trim();
    final cleanRationale = rationale.trim();
    if (cleanReviewer.isEmpty || cleanRationale.isEmpty) {
      throw ArgumentError('اسم المراجع ومبرر القرار إلزاميان.');
    }
    if (reviewType == 'scientific' &&
        status == 'approved' &&
        (sourceTitle == null || sourceTitle.trim().isEmpty ||
         sourcePage == null || sourcePage.trim().isEmpty)) {
      throw ArgumentError('اعتماد ملاءمة المهمة والسلامة يتطلب عنوان مرجع وموضعًا محددًا (صفحة/قسم).');
    }
    final statusColumn = switch (reviewType) {
      'scientific' => 'scientific_review_status',
      'coach' => 'coach_approval_status',
      _ => throw ArgumentError('نوع المراجعة غير صالح.'),
    };
    final db = await _database();
    final current = await db.query(
      'generated_exercise_drafts',
      columns: [statusColumn, 'catalog_exercise_id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (current.isEmpty) throw StateError('المسودة غير موجودة.');
    if (current.single['catalog_exercise_id'] != null && status != 'approved') {
      throw StateError(
        'أُضيف هذا التدريب إلى المكتبة بعد اكتمال الاعتمادين؛ لا يمكن سحب الاعتماد من شاشة المسودات. استخدم مسار مراجعة المكتبة المخصص لتغيير حالة المدخل.',
      );
    }
    final previousStatus = current.single[statusColumn]?.toString() ?? 'pending';
    final now = DateTime.now().toIso8601String();
    final values = <String, Object?>{
      statusColumn: status,
      'updated_at': now,
    };
    if (reviewType == 'scientific') {
      values.addAll({
        'scientific_review_note': cleanRationale,
        'scientific_reviewer_name': cleanReviewer,
        'scientific_reviewed_at': now,
        'scientific_review_rationale': cleanRationale,
        'scientific_source_title': sourceTitle?.trim(),
        'scientific_source_author': sourceAuthor?.trim(),
        'scientific_source_year': sourceYear,
        'scientific_source_page': sourcePage?.trim(),
        'scientific_source_url': sourceUrl?.trim(),
      });
    } else {
      values.addAll({
        'coach_note': cleanRationale,
        'coach_reviewer_name': cleanReviewer,
        'coach_reviewed_at': now,
      });
    }
    await db.transaction((txn) async {
      await txn.update(
        'generated_exercise_drafts',
        values,
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.insert('generated_exercise_draft_review_history', {
        'draft_id': id,
        'review_stage': reviewType,
        'reviewer_name': cleanReviewer,
        'previous_status': previousStatus,
        'new_status': status,
        'rationale': cleanRationale,
        'source_title': reviewType == 'scientific' ? sourceTitle?.trim() : null,
        'source_author': reviewType == 'scientific' ? sourceAuthor?.trim() : null,
        'source_year': reviewType == 'scientific' ? sourceYear : null,
        'source_page': reviewType == 'scientific' ? sourcePage?.trim() : null,
        'source_url': reviewType == 'scientific' ? sourceUrl?.trim() : null,
        'reviewed_at': now,
      });
    });
    final reviewState = await db.query(
      'generated_exercise_drafts',
      columns: ['scientific_review_status', 'coach_approval_status'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (reviewState.isNotEmpty &&
        reviewState.single['scientific_review_status'] == 'approved' &&
        reviewState.single['coach_approval_status'] == 'approved') {
      await promoteApprovedDraftToLibrary(id);
    }
  }

  /// Promotes a generated draft only after BOTH review stages approve it.
  /// The promoted catalogue entry keeps an unestablished dose unless a
  /// separately verified dose protocol is entered and linked.
  Future<int?> promoteApprovedDraftToLibrary(int draftId) async {
    final db = await _database();
    final rows = await db.query(
      'generated_exercise_drafts',
      where: 'id = ?',
      whereArgs: [draftId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('المسودة غير موجودة.');
    final draft = rows.single;
    if (draft['scientific_review_status'] != 'approved' ||
        draft['coach_approval_status'] != 'approved') {
      throw StateError('لا يمكن إضافة التدريب إلى المكتبة قبل اعتماد المراجعة العلمية والمدرب معًا.');
    }
    final existingId = draft['catalog_exercise_id'];
    if (existingId is int) return existingId;

    final exercise = Map<String, Object?>.from(
      jsonDecode(draft['payload_json']?.toString() ?? '{}') as Map,
    );
    final ageGroup = exercise['age_group']?.toString() ?? '';
    final style = exercise['wrestling_style']?.toString() ?? '';
    final category = exercise['category']?.toString().trim() ?? '';
    final target = exercise['target_capacities']?.toString().trim() ?? '';
    final name = exercise['name']?.toString().trim() ?? '';
    if (!{'براعم', 'ناشئين'}.contains(ageGroup) ||
        style.isEmpty || category.isEmpty || target.isEmpty || name.isEmpty) {
      throw StateError('بيانات التدريب المولّد غير مكتملة ولا يمكن إضافته للمكتبة.');
    }

    final sourceId = 'generated_draft_review:$draftId';
    final sourceTitle = draft['scientific_source_title']?.toString().trim() ?? '';
    final sourceAuthor = draft['scientific_source_author']?.toString().trim();
    final sourceYear = (draft['scientific_source_year'] as num?)?.toInt();
    final sourcePage = draft['scientific_source_page']?.toString().trim() ?? '';
    final sourceUrl = draft['scientific_source_url']?.toString().trim();
    if (sourceTitle.isEmpty || sourcePage.isEmpty) {
      throw StateError('يلزم ربط المراجعة العلمية بعنوان مرجع وصفحة/قسم محدد قبل الإضافة للمكتبة.');
    }

    final now = DateTime.now().toIso8601String();
    final catalogKey = 'WAC-GEN-DRAFT-$draftId';
    return db.transaction<int>((txn) async {
      final alreadyPromoted = await txn.query(
        'exercise_library',
        columns: ['id'],
        where: 'catalog_key = ?',
        whereArgs: [catalogKey],
        limit: 1,
      );
      if (alreadyPromoted.isNotEmpty) {
        final exerciseId = alreadyPromoted.single['id'] as int;
        await txn.update('generated_exercise_drafts', {
          'catalog_exercise_id': exerciseId,
          'promoted_at': now,
          'updated_at': now,
        }, where: 'id = ?', whereArgs: [draftId]);
        return exerciseId;
      }

      await txn.insert('exercise_evidence_sources', {
        'source_id': sourceId,
        'title': sourceTitle,
        'authors': sourceAuthor,
        'year': sourceYear,
        'doi': null,
        'url': sourceUrl,
        'source_type': 'reviewer_attested_generated_exercise_reference',
        'peer_reviewed': 0,
        'quality_assessment': 'Reference metadata entered during the scientific review of a generated exercise. Peer-review status and bibliographic details are not independently certified by this record; inspect the cited source before treating it as a peer-reviewed study.',
        'metadata_json': jsonEncode({
          'draft_id': draftId,
          'scientific_reviewer': draft['scientific_reviewer_name'],
          'scientific_rationale': draft['scientific_review_rationale'],
          'coach_reviewer': draft['coach_reviewer_name'],
          'coach_rationale': draft['coach_note'],
        }),
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      final exerciseId = await txn.insert('exercise_library', {
        'catalog_key': catalogKey,
        'exercise_name': name,
        'category': category,
        'description': exercise['objective']?.toString() ?? '',
        'execution_steps': exercise['task_description']?.toString() ?? '',
        'target_capacities': target,
        'age_group': ageGroup,
        'wrestling_style': style,
        'equipment': exercise['equipment']?.toString() ?? 'غير محدد',
        'dosage_notes': exercise['dose_note']?.toString() ??
            'لا توجد جرعة مباشرة مثبتة لهذا التدريب؛ لا تُستنتج جرعة من المراجعة.',
        'recommended_sets': null,
        'recommended_reps': null,
        'recommended_work_seconds': null,
        'recommended_rest_seconds': null,
        'recommended_intensity': null,
        'safety_notes': exercise['safety_note']?.toString() ?? 'راجع السلامة والملاءمة قبل التنفيذ.',
        'source_title': sourceTitle,
        'source_author': sourceAuthor,
        'source_year': sourceYear,
        'source_page': sourcePage,
        'source_url': sourceUrl,
        'review_status': 'approved',
        'coach_notes': 'أُنشئ هذا المدخل من مسودة مولّدة ثم اجتاز المراجعة العلمية واعتماد المدرب. لا يعني ذلك أن الجرعة أصبحت منشورة أو مثبتة.',
        'wrestling_situation': exercise['task_description']?.toString() ?? '',
        'technical_focus': target,
        'common_errors': exercise['common_errors']?.toString(),
        'progression': exercise['progression']?.toString(),
        'regression': exercise['regression']?.toString(),
        'contraindications': exercise['safety_note']?.toString(),
        'evidence_class': 'coach_adaptation',
        'evidence_note': 'تدريب مولّد آليًا ومراجع علميًا ومدربيًا من حيث وصف المهمة وملاءمتها؛ هذا الاعتماد لا يثبت جرعة تدريبية مباشرة.',
        'dose_basis': 'not_reported',
        'dose_evidence_class': 'not_established',
        'dose_evidence_note': 'لا توجد جرعة مباشرة موثقة لهذا المدخل. يجب تقنين الجرعة منفصلًا وربطها ببروتوكول مطابق إن توفر.',
        'created_at': now,
        'updated_at': now,
      });

      await txn.insert('exercise_population_suitability', {
        'suitability_key': 'generated_draft:$draftId:$ageGroup:v1',
        'exercise_id': exerciseId,
        'age_group': ageGroup,
        'suitability_status': 'مناسب بشروط',
        'training_level_guidance': exercise['training_level']?.toString() ?? 'يحدده المدرب بعد التقييم',
        'prerequisites': 'مراجعة علمية واعتماد مدرب مكتملان؛ مراجعة الحالة الفردية والألم والإصابة والإمكانات قبل التنفيذ.',
        'regression_guidance': 'تقليل سرعة المهمة أو مداها أو مقاومتها، أو أداؤها دون شريك وفق طبيعتها.',
        'progression_guidance': 'زيادة تعقيد القرار أو المقاومة أو السرعة تدريجيًا بعد ثبات جودة الأداء وبقرار المدرب.',
        'rationale': draft['scientific_review_rationale']?.toString() ?? 'مسودة مولّدة اجتازت المراجعتين المطلوبتين.',
        'evidence_basis': 'approved_generated_adaptation',
        'source_id': sourceId,
        'source_page': sourcePage,
        'source_section': 'مراجعة علمية لمسودة مولّدة',
        'review_status': 'scientifically_approved',
        'coach_approval_status': 'coach_approved',
        'created_at': now,
        'updated_at': now,
      });

      await txn.update('generated_exercise_drafts', {
        'catalog_exercise_id': exerciseId,
        'promoted_at': now,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [draftId]);
      return exerciseId;
    });
  }

  Future<List<Map<String, Object?>>> getReviewHistory(int draftId) async {
    final db = await _database();
    return db.query(
      'generated_exercise_draft_review_history',
      where: 'draft_id = ?',
      whereArgs: [draftId],
      orderBy: 'reviewed_at DESC, id DESC',
    );
  }
}
