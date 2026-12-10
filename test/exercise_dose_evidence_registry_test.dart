import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../lib/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  test('population-stratified evidence imports without changing coach exercise doses', () async {
    final db = await AppDatabase.instance.database;

    final evidenceTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name IN "
      "('exercise_evidence_sources','exercise_dose_evidence')",
    );
    expect(evidenceTables.length, 2);

    final evidenceCount = sqflite.Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM exercise_dose_evidence'),
    );
    expect(evidenceCount, 23); // 13 Wrestling+ + 9 youth-study + 1 adult elite female record.

    final sourceCount = sqflite.Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM exercise_evidence_sources'),
    );
    expect(sourceCount, 5); // Wrestling+ + Machaidze + Vasilescu + Yavuz + Bai.

    final cadetFreestyle = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ?',
      whereArgs: ['doi:10.1186/s13018-025-05911-z'],
    );
    expect(cadetFreestyle, hasLength(13));
    expect(cadetFreestyle.every((row) =>
      row['age_group'] == 'ناشئين' &&
      row['age_min'] == 16 &&
      row['age_max'] == 17 &&
      row['sex'] == 'ذكور' &&
      row['wrestling_style'] == 'حرة' &&
      row['training_level'] == 'متقدم'), isTrue);

    final cubGreco = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ?',
      whereArgs: ['doi:10.3390/sports13120428'],
    );
    expect(cubGreco, hasLength(5));
    expect(cubGreco.every((row) =>
      row['age_group'] == 'براعم' &&
      row['age_min'] == 10 &&
      row['age_max'] == 12 &&
      row['wrestling_style'] == 'رومانية' &&
      row['sex'] == 'غير محدد'), isTrue);

    final candidateDropJump = cubGreco.firstWhere(
      (row) => row['evidence_key'] == 'vasilescu_2025:drop-jump-candidate',
    );
    expect(candidateDropJump['exercise_id'], isNull);
    expect(candidateDropJump['candidate_exercise_name'],
      contains('ارتداد فوري'));
    expect(candidateDropJump['review_status'], 'pending_scientific_review');

    final circuitRows = await db.query(
      'exercise_dose_evidence',
      where: 'evidence_key = ?',
      whereArgs: ['yavuz_2025:calisthenic-circuit'],
      limit: 1,
    );
    final circuit = circuitRows.single;
    expect(circuit['age_group'], 'غير محدد');
    expect(circuit['sex'], 'ذكور');
    expect(circuit['wrestling_style'], 'غير محدد');
    expect(circuit['work_seconds'], 20);
    expect(circuit['rest_between_reps_seconds'], 40);
    expect(circuit['rest_between_sets_seconds'], 300);
    expect(circuit['review_status'], 'pending_scientific_review');

    final adultFemale = await db.query(
      'exercise_dose_evidence',
      where: 'evidence_key = ?',
      whereArgs: ['bai_2024:elite_female_drop_jump'],
      limit: 1,
    );
    expect(adultFemale, hasLength(1));
    expect(adultFemale.single['age_group'], 'المتقدمين');
    expect(adultFemale.single['sex'], 'إناث');
    expect(adultFemale.single['wrestling_style'], 'غير محدد');
    expect(adultFemale.single['training_level'], 'متقدم');
    expect(adultFemale.single['rest_between_sets_seconds'], 120);
    expect(adultFemale.single['review_status'], 'pending_scientific_review');

    final linkedExercises = await db.query(
      'exercise_library',
      where: 'catalog_key = ?',
      whereArgs: ['WAC-EX-065'],
      limit: 1,
    );
    final linkedExercise = linkedExercises.single;
    expect(linkedExercise['recommended_sets'], isNull);
    expect(linkedExercise['recommended_reps'], isNull);
    expect(linkedExercise['recommended_work_seconds'], isNull);
    expect(linkedExercise['recommended_rest_seconds'], isNull);
  });
}
