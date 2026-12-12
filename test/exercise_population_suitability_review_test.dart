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

  test('population suitability requires scientific source review before coach approval', () async {
    final appDb = AppDatabase.instance;
    final db = await appDb.database;
    final records = await appDb.getExercisePopulationSuitability();
    final record = records.firstWhere(
      (row) => row['suitability_status'] != 'غير موصى به حاليًا',
    );
    final id = record['id'] as int;

    await expectLater(
      appDb.reviewExercisePopulationByCoach(
        suitabilityId: id,
        approvalStatus: 'coach_approved',
        coachName: 'مدرب الاختبار',
      ),
      throwsA(isA<StateError>()),
    );

    final sources = await appDb.getExerciseEvidenceSources();
    final source = sources.firstWhere((row) =>
      row['title']?.toString().trim().isNotEmpty == true &&
      row['authors']?.toString().trim().isNotEmpty == true &&
      row['year'] != null);
    final sourceId = source['source_id'].toString();

    await expectLater(
      appDb.reviewExercisePopulationScientifically(
        suitabilityId: id,
        reviewStatus: 'scientifically_approved',
        reviewerName: 'مراجع علمي',
        sourceId: sourceId,
      ),
      throwsA(isA<ArgumentError>()),
    );

    await appDb.reviewExercisePopulationScientifically(
      suitabilityId: id,
      reviewStatus: 'scientifically_approved',
      reviewerName: 'مراجع علمي',
      sourceId: sourceId,
      sourceSection: 'إرشادات ملاءمة تدريبات الناشئين',
      notes: 'اختبار مسار المراجعة',
    );

    final afterScience = await appDb.getExercisePopulationSuitability(
      exerciseId: record['exercise_id'] as int,
      ageGroup: record['age_group'].toString(),
    );
    final reviewed = afterScience.firstWhere((row) => row['id'] == id);
    expect(reviewed['review_status'], 'scientifically_approved');
    expect(reviewed['coach_approval_status'], 'pending_coach_review');
    expect(reviewed['source_id'], sourceId);

    await appDb.reviewExercisePopulationByCoach(
      suitabilityId: id,
      approvalStatus: 'coach_approved',
      coachName: 'مدرب الاختبار',
      notes: 'اعتماد بعد المراجعة العلمية',
    );

    final history = await appDb.getExercisePopulationReviewHistory(id);
    expect(history.map((row) => row['review_stage']).toSet(),
      containsAll({'scientific', 'coach'}));
  });

  test('not-recommended suitability remains blocked even after scientific approval', () async {
    final appDb = AppDatabase.instance;
    final records = await appDb.getExercisePopulationSuitability();
    final record = records.firstWhere(
      (row) => row['suitability_status'] == 'غير موصى به حاليًا',
    );
    final sources = await appDb.getExerciseEvidenceSources();
    final source = sources.firstWhere((row) =>
      row['title']?.toString().trim().isNotEmpty == true &&
      row['authors']?.toString().trim().isNotEmpty == true &&
      row['year'] != null);

    await appDb.reviewExercisePopulationScientifically(
      suitabilityId: record['id'] as int,
      reviewStatus: 'scientifically_approved',
      reviewerName: 'مراجع علمي',
      sourceId: source['source_id'].toString(),
      sourcePage: '8',
    );

    await expectLater(
      appDb.reviewExercisePopulationByCoach(
        suitabilityId: record['id'] as int,
        approvalStatus: 'coach_approved',
        coachName: 'مدرب الاختبار',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('population suitability cannot be coach-approved when scientific review rejects it', () async {
    final appDb = AppDatabase.instance;
    final records = await appDb.getExercisePopulationSuitability();
    final record = records.firstWhere(
      (row) => row['suitability_status'] != 'غير موصى به حاليًا',
    );
    final sources = await appDb.getExerciseEvidenceSources();
    final source = sources.firstWhere((row) =>
      row['title']?.toString().trim().isNotEmpty == true &&
      row['authors']?.toString().trim().isNotEmpty == true &&
      row['year'] != null);

    await appDb.reviewExercisePopulationScientifically(
      suitabilityId: record['id'] as int,
      reviewStatus: 'scientific_rejected',
      reviewerName: 'مراجع علمي',
      sourceId: source['source_id'].toString(),
      sourcePage: '12',
    );

    await expectLater(
      appDb.reviewExercisePopulationByCoach(
        suitabilityId: record['id'] as int,
        approvalStatus: 'coach_approved',
        coachName: 'مدرب الاختبار',
      ),
      throwsA(isA<StateError>()),
    );
  });
}
