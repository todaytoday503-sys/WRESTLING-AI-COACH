import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wrestling_ai_coach/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Reuse the app's seeded test database without deleting the shared file.
    // Other database suites run concurrently; deleting this path here can
    // race their fixtures and make evidence links disappear mid-test.
  });

  test('task execution context columns are available after the additive database migration', () async {
    final db = await AppDatabase.instance.database;
    final columns = (await db.rawQuery('PRAGMA table_info(session_task_execution_records)'))
        .map((row) => row['name']?.toString())
        .toSet();
    expect(columns, containsAll([
      'task_openness',
      'cue_source',
      'response_latency_ms',
      'bout_type',
      'partner_compatibility',
      'competitive_pressure_rating',
      'tactical_objective',
    ]));
  });

  test('longitudinal task execution history is empty for an unknown athlete and exercise', () async {
    final history = await AppDatabase.instance.getAthleteExerciseTaskExecutionHistory(
      -1,
      -1,
    );
    expect(history, isEmpty);
  });

  test('competitive pressure validation rejects values outside the observed 1–5 scale', () async {
    final appDb = AppDatabase.instance;
    await expectLater(
      appDb.saveTaskExecutionRecord(
        sessionId: -1,
        sessionExerciseId: -1,
        athleteId: -1,
        taskType: 'live_wrestling',
        competitivePressureRating: 6,
      ),
      throwsArgumentError,
    );
  });

  test('individual doses follow the current athlete assignment without changing shared dose', () async {
    final appDb = AppDatabase.instance;
    final db = await appDb.database;
    final athletes = await db.query('athletes', columns: ['id'], limit: 2);
    final exercises = await db.query('exercise_library', columns: ['id'], limit: 1);
    expect(athletes.length, 2);
    expect(exercises, isNotEmpty);

    final firstAthleteId = athletes[0]['id'] as int;
    final secondAthleteId = athletes[1]['id'] as int;
    final exerciseId = exercises.first['id'] as int;
    final now = DateTime.now().toIso8601String();

    final programId = await appDb.addTrainingProgram(
      name: 'اختبار دورة الجرعات الفردية',
      season: 'ناشئين - حرة',
      startDate: now,
      objective: 'اختبار سلامة إسناد الجرعات الفردية',
    );
    await appDb.setTrainingProgramAthletes(programId, [
      firstAthleteId,
      secondAthleteId,
    ]);
    await appDb.setProgramAthleteObjectives(programId, {
      firstAthleteId: ['القوة العضلية'],
      secondAthleteId: ['القدرة العضلية'],
    });

    final sessionId = await appDb.addTrainingSession(
      programId: programId,
      sessionDate: now,
      phase: 'الإعداد الخاص',
      objective: 'اختبار التخصيص الفردي',
      durationMinutes: 30,
      intensity: 'متوسط',
      mainContent: 'تدريب اختبار',
    );
    final sessionExerciseId = await appDb.addExerciseToSession(
      sessionId: sessionId,
      exerciseId: exerciseId,
      orderIndex: 0,
      objectiveLink: 'القوة العضلية',
      sets: 3,
      reps: '8',
      workSeconds: 20,
      restSeconds: 30,
      allocatedSeconds: 150,
      intensity: 'متوسط',
    );

    await appDb.setSessionExerciseAthleteAssignments(
      sessionExerciseId,
      {firstAthleteId: 'القوة العضلية'},
    );
    await appDb.setSessionExerciseAthleteDoses(sessionExerciseId, {
      firstAthleteId: {
        '_objective_name': 'القوة العضلية',
        '_comparison_to_shared': 'differs_from_shared',
        '_individualization_note': 'مقترح تجريبي يحتاج مراجعة المدرب.',
        'sets': 2,
        'reps': '6',
        'work_seconds': 25,
        'rest_seconds': 35,
        'intensity': 'متوسط مقترح',
        'total_seconds': 150,
        'dose_evidence_class': 'experimental_proposed',
      },
    });

    var saved = await appDb.getSessionExerciseAthleteDoses(sessionExerciseId);
    expect(saved, hasLength(1));
    expect(saved.single['athlete_id'], firstAthleteId);
    expect(saved.single['objective_name'], 'القوة العضلية');
    final firstDose = jsonDecode(saved.single['dose_json'] as String) as Map<String, dynamic>;
    expect(firstDose['dose_evidence_class'], 'experimental_proposed');
    expect(saved.single['context_note'], contains('يحتاج مراجعة المدرب'));

    var shared = await appDb.getSessionExercises(sessionId);
    expect(shared.single['sets'], 3);
    expect(shared.single['reps'], '8');
    expect(shared.single['work_seconds'], 20);
    expect(shared.single['rest_seconds'], 30);

    // Changing the assigned athlete invalidates the old individual dose.
    await appDb.setSessionExerciseAthleteAssignments(
      sessionExerciseId,
      {secondAthleteId: 'القدرة العضلية'},
    );
    expect(await appDb.getSessionExerciseAthleteDoses(sessionExerciseId), isEmpty);

    await appDb.setSessionExerciseAthleteDoses(sessionExerciseId, {
      secondAthleteId: {
        '_objective_name': 'القدرة العضلية',
        '_comparison_to_shared': 'differs_from_shared',
        '_individualization_note': 'مقترح جديد للمصارع الثاني.',
        'sets': 3,
        'reps': '5',
        'work_seconds': 20,
        'rest_seconds': 35,
        'intensity': 'أقل من الأقصى مقترح',
        'total_seconds': 150,
        'dose_evidence_class': 'experimental_proposed',
      },
    });
    saved = await appDb.getSessionExerciseAthleteDoses(sessionExerciseId);
    expect(saved, hasLength(1));
    expect(saved.single['athlete_id'], secondAthleteId);

    // Clearing the assignment restores shared scope and removes individual doses.
    await appDb.setSessionExerciseAthleteAssignments(sessionExerciseId, {});
    expect(await appDb.getSessionExerciseAthleteDoses(sessionExerciseId), isEmpty);
    shared = await appDb.getSessionExercises(sessionId);
    expect(shared.single['sets'], 3);
    expect(shared.single['reps'], '8');
  });
}
