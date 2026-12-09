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

    final stored = await db.query(
      'fuzzy_recommendation_decisions',
      where: 'id = ?',
      whereArgs: [decisionId],
    );
    expect(stored, hasLength(1));
    expect(stored.single['output_score'], -0.8);
    await db.close();
  });
}
