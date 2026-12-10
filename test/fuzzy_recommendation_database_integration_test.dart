import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wrestling_ai_coach/database/app_database.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_assessment_service.dart';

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

  test('coach fuzzy decision is saved, readable, and survives backup restore',
      () async {
    final appDatabase = AppDatabase.instance;
    final db = await appDatabase.database;

    final athletes = await db.query('athletes', columns: ['id'], limit: 1);
    expect(athletes, isNotEmpty);
    final athleteId = athletes.first['id'] as int;

    final now = DateTime.now().toIso8601String();
    final programId = await db.insert('training_programs', {
      'name': 'اختبار تكامل محرك الحمل',
      'start_date': now,
      'created_at': now,
    });
    final sessionId = await db.insert('training_sessions', {
      'program_id': programId,
      'session_date': '2026-12-09',
      'phase': 'إعداد خاص',
      'objective': 'اختبار تسجيل التوصية',
      'duration_minutes': 60,
      'intensity': 'متوسط',
      'main_content': 'محتوى اختباري',
      'created_at': now,
    });
    await db.insert('training_program_athletes', {
      'program_id': programId,
      'athlete_id': athleteId,
      'created_at': now,
    });
    await db.update('training_sessions', {'completed': 1},
      where: 'id = ?', whereArgs: [sessionId]);
    await db.insert('training_load_records', {
      'session_id': sessionId,
      'athlete_id': athleteId,
      'rpe': 7.0,
      'actual_duration_minutes': 45,
      'session_load': 315.0,
      'recorded_at': now,
    });

    const trace = [
      {
        'ruleLabel': 'RPE مرتفع + تعب متوسط + استشفاء منخفض',
        'activation': 0.7,
        'consequent': 'خفض الحمل',
      },
    ];
    final traceJson = jsonEncode(trace);
    await expectLater(
      appDatabase.saveFuzzyRecommendationDecision(
        athleteId: athleteId,
        sessionId: sessionId,
        recommendation: 'خفض الحمل',
        outputScore: -0.8,
        decision: 'modified',
        ruleTraceJson: traceJson,
      ),
      throwsArgumentError,
    );
    final decisionId = await appDatabase.saveFuzzyRecommendationDecision(
      athleteId: athleteId,
      sessionId: sessionId,
      recommendation: 'خفض الحمل',
      outputScore: -0.8,
      decision: 'modified',
      coachNote: 'تم تعديل التوصية بعد مراجعة المدرب',
      ruleTraceJson: traceJson,
    );
    expect(decisionId, greaterThan(0));

    final historyBefore = await appDatabase.getFuzzyRecommendationDecisions(
      athleteId,
    );
    expect(historyBefore, hasLength(1));
    expect(historyBefore.single['decision'], 'modified');
    expect(historyBefore.single['coach_note'], contains('مراجعة المدرب'));
    expect(historyBefore.single['rule_trace_json'], traceJson);
    expect(historyBefore.single['session_date'], '2026-12-09');

    final backup = jsonDecode(await appDatabase.exportBackupJson())
        as Map<String, dynamic>;
    final exportedDecisions =
        backup['fuzzy_recommendation_decisions'] as List<dynamic>;
    expect(exportedDecisions, hasLength(1));
    expect(exportedDecisions.single['id'], decisionId);
    expect(exportedDecisions.single['rule_trace_json'], traceJson);

    await appDatabase.importBackupJson(jsonEncode(backup));

    final historyAfter = await appDatabase.getFuzzyRecommendationDecisions(
      athleteId,
    );
    expect(historyAfter, hasLength(1));
    expect(historyAfter.single['id'], decisionId);
    expect(historyAfter.single['decision'], 'modified');
    expect(historyAfter.single['coach_note'], contains('مراجعة المدرب'));
    expect(historyAfter.single['rule_trace_json'], traceJson);

    await appDatabase.saveDevelopmentTargetReview(
      athleteId: athleteId,
      targetName: 'تطوير مهارة الهجوم',
      source: 'تحليل وصفي',
      rationale: 'مؤشر للمراجعة فقط',
      status: 'approved',
      coachNote: 'اعتماد المدرب',
    );
    await appDatabase.saveDevelopmentTargetReview(
      athleteId: athleteId,
      targetName: 'تطوير تحمل القوة',
      source: 'المدرب',
      rationale: 'ما زال قيد المراجعة',
      status: 'pending',
    );
    await appDatabase.saveDevelopmentTargetReview(
      athleteId: athleteId,
      targetName: 'تطوير المرونة',
      source: 'المدرب',
      rationale: 'قرر المدرب عدم استهدافه حالياً',
      status: 'rejected',
    );
    final targetBackup = jsonDecode(await appDatabase.exportBackupJson())
        as Map<String, dynamic>;
    final exportedTargets =
        targetBackup['athlete_development_target_reviews'] as List<dynamic>;
    expect(exportedTargets, hasLength(3));
    await appDatabase.importBackupJson(jsonEncode(targetBackup));
    final restoredTargets =
        await appDatabase.getDevelopmentTargetReviews(athleteId);
    expect(restoredTargets, hasLength(3));
    expect(restoredTargets.map((r) => r['status']).toSet(),
        {'approved', 'pending', 'rejected'});
    final approvedTarget = restoredTargets.singleWhere(
      (r) => r['target_name'] == 'تطوير مهارة الهجوم');
    await appDatabase.updateDevelopmentTargetReview(
      id: approvedTarget['id'] as int,
      targetName: 'تطوير مهارة الهجوم الأرضي',
      rationale: 'تم تحرير الهدف بعد المراجعة',
      coachNote: 'اعتماد المدرب بعد التعديل',
    );
    final importedObjectives =
        await appDatabase.importApprovedDevelopmentTargetsToProgram(programId);
    expect(importedObjectives, 1);
    expect(await appDatabase.importApprovedDevelopmentTargetsToProgram(programId), 0);
    final programObjectives =
        await appDatabase.getProgramAthleteObjectives(programId);
    expect(programObjectives, hasLength(1));
    expect(programObjectives.single['capacity_name'], 'تطوير مهارة الهجوم الأرضي');
    expect(programObjectives.single['selection_source'], 'coach_review');

    final stored = await db.query(
      'fuzzy_recommendation_decisions',
      where: 'id = ?',
      whereArgs: [decisionId],
    );
    expect(stored, hasLength(1));
    expect(stored.single['output_score'], -0.8);
    // Prove the post response and RPE/load are one atomic database operation.
    await db.execute('''
      CREATE TRIGGER fail_test_load_insert
      BEFORE INSERT ON training_load_records
      WHEN NEW.session_id = $sessionId AND NEW.athlete_id = $athleteId
      BEGIN SELECT RAISE(ABORT, 'forced integration-test failure'); END
    ''');
    await expectLater(
      appDatabase.savePostSessionResponseAndLoad(
        athleteId: athleteId,
        sessionId: sessionId,
        fatigueLevel: 3,
        sorenessLevel: 2,
        painScore: 0,
        rpe: 6,
        actualDurationMinutes: 45,
      ),
      throwsA(isA<Exception>()),
    );
    final rolledBack = await db.query(
      'athlete_response_records',
      where: 'athlete_id = ? AND session_id = ? AND response_stage = ?',
      whereArgs: [athleteId, sessionId, 'post'],
    );
    expect(rolledBack, isEmpty);
    await db.execute('DROP TRIGGER fail_test_load_insert');

    final savedLoadId = await appDatabase.savePostSessionResponseAndLoad(
      athleteId: athleteId,
      sessionId: sessionId,
      fatigueLevel: 3,
      sorenessLevel: 2,
      painScore: 0,
      rpe: 6,
      actualDurationMinutes: 45,
      responseNotes: 'استجابة بعد الوحدة',
    );
    expect(savedLoadId, greaterThan(0));
    final committedResponse = await db.query(
      'athlete_response_records',
      where: 'athlete_id = ? AND session_id = ? AND response_stage = ?',
      whereArgs: [athleteId, sessionId, 'post'],
    );
    expect(committedResponse, hasLength(1));
    final committedLoad = await db.query(
      'training_load_records',
      where: 'athlete_id = ? AND session_id = ?',
      whereArgs: [athleteId, sessionId],
    );
    expect(committedLoad, hasLength(1));
    expect(committedLoad.single['session_load'], 270.0);

    // Assessment must be scoped to an athlete actually rostered in the
    // program that owns the selected training session.
    const assessmentService = FuzzyTrainingLoadAssessmentService();
    final rosteredAssessment = await assessmentService
        .assessLatestCompletedSession(athleteId, sessionId: sessionId);
    expect(rosteredAssessment, isNotNull);
    expect(rosteredAssessment!.sessionId, sessionId);

    await db.delete(
      'training_program_athletes',
      where: 'program_id = ? AND athlete_id = ?',
      whereArgs: [programId, athleteId],
    );
    final unrosteredAssessment = await assessmentService
        .assessLatestCompletedSession(athleteId, sessionId: sessionId);
    expect(unrosteredAssessment, isNull);

    await db.close();
  });
}
