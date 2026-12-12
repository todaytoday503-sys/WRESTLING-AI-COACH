import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wrestling_ai_coach/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dbPath = p.join(
      await databaseFactory.getDatabasesPath(),
      'wrestling_ai_coach_hybrid.db',
    );
    await databaseFactory.deleteDatabase(dbPath);
  });

  test('coach-approved targets link to a program and survive backup restore',
      () async {
    final appDb = AppDatabase.instance;
    final db = await appDb.database;
    final athletes = await db.query('athletes', columns: ['id'], limit: 1);
    expect(athletes, isNotEmpty);
    final athleteId = athletes.first['id'] as int;

    await appDb.saveDevelopmentTargetReview(
      athleteId: athleteId,
      targetName: 'قوة السحب الخاصة',
      source: 'اختبار تكامل',
      rationale: 'عنصر تجريبي وافق عليه المدرب',
    );
    final pending = await appDb.getDevelopmentTargetReviews(athleteId);
    expect(pending.single['status'], 'pending');

    await appDb.saveDevelopmentTargetReview(
      athleteId: athleteId,
      targetName: 'قوة السحب الخاصة',
      source: 'اختبار تكامل',
      rationale: 'عنصر تجريبي وافق عليه المدرب',
      status: 'approved',
      coachNote: 'مناسب لهدف البرنامج',
    );
    final approved = await appDb.getApprovedDevelopmentTargets(athleteId);
    expect(approved, hasLength(1));

    final now = DateTime.now().toIso8601String();
    final programId = await db.insert('training_programs', {
      'name': 'برنامج اختبار الأهداف المعتمدة',
      'start_date': now,
      'created_at': now,
    });
    await db.insert('training_program_athletes', {
      'program_id': programId,
      'athlete_id': athleteId,
      'created_at': now,
    });

    final inserted =
        await appDb.importApprovedDevelopmentTargetsToProgram(programId);
    expect(inserted, 1);
    final objectives = await appDb.getProgramAthleteObjectives(programId);
    expect(objectives.single['capacity_name'], 'قوة السحب الخاصة');
    expect(objectives.single['selection_source'], 'coach_review');

    final backup = jsonDecode(await appDb.exportBackupJson())
        as Map<String, dynamic>;
    expect(backup['athlete_development_target_reviews'], hasLength(1));
    await appDb.importBackupJson(jsonEncode(backup));

    final restored = await appDb.getApprovedDevelopmentTargets(athleteId);
    expect(restored, hasLength(1));
    expect(restored.single['coach_note'], 'مناسب لهدف البرنامج');
  });
}
