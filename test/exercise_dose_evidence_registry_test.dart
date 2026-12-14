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
    expect(evidenceCount, 64); // 41 population-stratified source records + 23 separately classified youth-dose inference records.

    final sourceCount = sqflite.Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM exercise_evidence_sources'),
    );
    expect(sourceCount, greaterThanOrEqualTo(29)); // Merge-base migrations may contribute an additional independently seeded source.

    // Program-level sources are preserved without inventing exercise-level dose links.
    const programLevelSources = [
      'doi:10.3390/ijerph19159325',
      'doi:10.52082/jssm.2024.455',
      'doi:10.1186/s13102-026-01885-5',
      'doi:10.5604/01.3001.0054.6754',
      'doi:10.3389/fphys.2025.1492446',
    ];
    for (final sourceId in programLevelSources) {
      final sourceRows = await db.query(
        'exercise_evidence_sources',
        where: 'source_id = ?',
        whereArgs: [sourceId],
        limit: 1,
      );
      expect(sourceRows, hasLength(1), reason: 'Missing program-level source: $sourceId');
      final linkedDoseRows = await db.query(
        'exercise_dose_evidence',
        where: 'source_id = ?',
        whereArgs: [sourceId],
      );
      expect(linkedDoseRows, isEmpty,
          reason: 'Program-level source must not be linked to unverified exercise doses: $sourceId');
    }

    final tosunSource = await db.query(
      'exercise_evidence_sources',
      columns: ['source_type'],
      where: 'source_id = ?',
      whereArgs: ['doi:10.3389/fphys.2025.1492446'],
      limit: 1,
    );
    expect(tosunSource.single['source_type'], 'peer_reviewed_controlled_intervention_study');


    final cadetFreestyle = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ? AND exercise_id IS NOT NULL',
      whereArgs: ['doi:10.1186/s13018-025-05911-z'],
    );
    expect(cadetFreestyle, hasLength(9));
    expect(cadetFreestyle.every((row) => row['exercise_id'] != null), isTrue);
    expect(cadetFreestyle.map((row) => row['evidence_key']).toSet(), {
      'wrestling_plus_2025:WAC-EX-213',
      'wrestling_plus_2025:WAC-EX-214',
      'wrestling_plus_2025:WAC-EX-215',
      'wrestling_plus_2025:WAC-EX-216',
      'wrestling_plus_2025:WAC-EX-217',
      'wrestling_plus_2025:WAC-EX-218',
      'wrestling_plus_2025:WAC-EX-220',
      'wrestling_plus_2025:WAC-EX-222',
      'wrestling_plus_2025:WAC-EX-224',
    });
    expect(cadetFreestyle.every((row) =>
      row['age_group'] == 'ناشئين' &&
      row['age_min'] == 16 &&
      row['age_max'] == 17 &&
      row['sex'] == 'ذكور' &&
      row['wrestling_style'] == 'حرة' &&
      row['training_level'] == 'متقدم'), isTrue);

    final wrestlingPlusSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.1186/s13018-025-05911-z'],
      limit: 1,
    );
    expect(wrestlingPlusSource.single['source_type'],
        'peer_reviewed_controlled_intervention_study');
    expect(wrestlingPlusSource.single['quality_assessment'],
        contains('allocation is described inconsistently'));

    final wrestlingPlusProgram = await db.query(
      'exercise_dose_evidence',
      where: 'evidence_key = ?',
      whereArgs: ['wrestling_plus_2025:program-level'],
      limit: 1,
    );
    expect(wrestlingPlusProgram, hasLength(1));
    expect(wrestlingPlusProgram.single['exercise_id'], isNull);
    expect(wrestlingPlusProgram.single['dose_class'], 'direct_protocol');
    expect(wrestlingPlusProgram.single['session_duration_seconds'], 1200);
    expect(wrestlingPlusProgram.single['frequency_per_week'], 3);
    expect(wrestlingPlusProgram.single['intervention_weeks'], 24);

    for (final key in ['WAC-EX-221', 'WAC-EX-223', 'WAC-EX-225', 'WAC-EX-226']) {
      final exercise = await db.query(
        'exercise_library',
        columns: ['dose_basis', 'dose_evidence_class', 'recommended_sets', 'recommended_reps'],
        where: 'catalog_key = ?',
        whereArgs: [key],
        limit: 1,
      );
      expect(exercise, hasLength(1));
      expect(exercise.single['dose_basis'], 'not_reported');
      expect(exercise.single['dose_evidence_class'], 'not_established');
      expect(exercise.single['recommended_sets'], isNull);
      expect(exercise.single['recommended_reps'], isNull);
      expect(await db.query(
        'exercise_dose_evidence',
        where: 'evidence_key = ?',
        whereArgs: ['wrestling_plus_2025:$key'],
      ), isEmpty);
    }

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

    final grecoLateralPenetration = cubGreco.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2025:WAC-EX-065',
    );
    expect(grecoLateralPenetration['exercise_id'], isNull);
    expect(grecoLateralPenetration['limitations'], contains('no cross-style transfer'));
    final grecoGuardJump = cubGreco.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2025:WAC-EX-066',
    );
    expect(grecoGuardJump['exercise_id'], isNotNull);
    final grecoVerticalMedicineBall = cubGreco.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2025:WAC-EX-026',
    );
    expect(grecoVerticalMedicineBall['exercise_id'], isNotNull);
    final grecoLateralMedicineBall = cubGreco.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2025:WAC-EX-051',
    );
    expect(grecoLateralMedicineBall['exercise_id'], isNull);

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
    expect(adultFemale.single['age_group'], 'غير محدد'); // Adult sample; not one of the app's youth age groups.
    expect(adultFemale.single['sex'], 'إناث');
    expect(adultFemale.single['wrestling_style'], 'غير محدد');
    expect(adultFemale.single['training_level'], 'متقدم');
    expect(adultFemale.single['rest_between_sets_seconds'], 120);
    expect(adultFemale.single['review_status'], 'pending_scientific_review');

    final aydinRows = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ?',
      whereArgs: ['doi:10.32706/tusbid.1301113'],
    );
    expect(aydinRows, hasLength(5));
    expect(aydinRows.every((row) =>
      row['age_group'] == 'غير محدد' &&
      row['age_min'] == 13 &&
      row['age_max'] == 17 &&
      row['sex'] == 'ذكور' &&
      row['wrestling_style'] == 'غير محدد' &&
      row['training_age_years_min'] == 4 &&
      row['training_age_years_max'] == 8 &&
      row['review_status'] == 'pending_scientific_review' &&
      row['coach_approval_status'] == 'pending_coach_review'), isTrue);

    final wristRoller = aydinRows.singleWhere(
      (row) => row['evidence_key'] == 'aydin_2023:WAC-EX-059',
    );
    final wristRollerCatalog = await db.query(
      'exercise_library',
      columns: ['id'],
      where: 'catalog_key = ?',
      whereArgs: ['WAC-EX-059'],
      limit: 1,
    );
    expect(wristRoller['exercise_id'], wristRollerCatalog.single['id']);
    expect(wristRoller['sets'], 4);
    expect(wristRoller['reps'], '15');
    expect(wristRoller['frequency_per_week'], 3);
    expect(wristRoller['intervention_weeks'], 8);
    expect(wristRoller['rest_between_sets_seconds'], isNull);
    expect(wristRoller['limitations'], contains('conflicts with Methods text'));

    final aydinCandidates = aydinRows.where((row) => row['exercise_id'] == null);
    expect(aydinCandidates, hasLength(4));

    final femaleProfile = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.3390/sports8060081'],
      limit: 1,
    );
    expect(femaleProfile, hasLength(1));
    expect(femaleProfile.single['source_type'], 'cross_sectional_population_profile');
    expect(femaleProfile.single['metadata_json'], contains('U-12'));

    final femaleAssessmentSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.22161/jhed.7.4.7'],
      limit: 1,
    );
    expect(femaleAssessmentSource, hasLength(1));
    expect(femaleAssessmentSource.single['metadata_json'], contains('30 m high-start run'));
    expect(femaleAssessmentSource.single['metadata_json'], contains('age 15 n=22'));

    final femaleKurashSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.65149/eajss.2025.v5i11.a001'],
      limit: 1,
    );
    expect(femaleKurashSource, hasLength(1));
    expect(femaleKurashSource.single['source_type'], 'female_youth_assessment_study');
    expect(femaleKurashSource.single['metadata_json'], contains('20 minutes'));

    final youthMethodologySource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.65149/eajss.2026.v6i5.a001'],
      limit: 1,
    );
    expect(youthMethodologySource, hasLength(1));
    expect(youthMethodologySource.single['metadata_json'], contains('24 wrestlers aged 13–15'));
    expect(youthMethodologySource.single['metadata_json'], contains('not reproducibly listed'));

    final femaleCoreSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.1177/17479541251346725'],
      limit: 1,
    );
    expect(femaleCoreSource, hasLength(1));
    expect(femaleCoreSource.single['metadata_json'], contains('30 minutes/day'));
    expect(femaleCoreSource.single['metadata_json'], contains('3 days/week'));
    expect(femaleCoreSource.single['metadata_json'], contains('6 weeks'));

    final femaleYouthAssessment = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?',
      whereArgs: ['doi:10.22161/jhed.7.4.7'],
      limit: 1,
    );
    expect(femaleYouthAssessment, hasLength(1));
    expect(femaleYouthAssessment.single['source_type'], 'female_youth_assessment_selection');


    final sadullaevichRows = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ?',
      whereArgs: ['doi:10.37547/ijp/volume06issue04-98'],
    );
    expect(sadullaevichRows, hasLength(9));
    expect(sadullaevichRows.every((row) =>
      row['age_group'] == 'ناشئين' &&
      row['age_min'] == 14 &&
      row['age_max'] == 16 &&
      row['sex'] == 'ذكور' &&
      row['wrestling_style'] == 'حرة' &&
      row['training_age_years_min'] == 3 &&
      row['training_age_years_max'] == 4 &&
      row['frequency_per_week'] == 3 &&
      row['intervention_weeks'] == 8 &&
      row['review_status'] == 'pending_scientific_review' &&
      row['coach_approval_status'] == 'pending_coach_review'), isTrue);

    final depthJumpCandidate = sadullaevichRows.singleWhere(
      (row) => row['evidence_key'] == 'sadullaevich_2026:candidate-depth-jumps',
    );
    expect(depthJumpCandidate['exercise_id'], isNull);
    expect(depthJumpCandidate['sets_protocol_text'], contains('40 cm'));
    expect(depthJumpCandidate['limitations'], contains('male freestyle'));

    final squatJump = sadullaevichRows.singleWhere(
      (row) => row['evidence_key'] == 'sadullaevich_2026:WAC-EX-027:squat-jumps',
    );
    final squatCatalog = await db.query(
      'exercise_library', columns: ['id'],
      where: 'catalog_key = ?', whereArgs: ['WAC-EX-027'], limit: 1,
    );
    expect(squatJump['exercise_id'], squatCatalog.single['id']);
    expect(squatJump['sets'], 3);
    expect(squatJump['reps'], '8');
    expect(squatJump['rest_between_sets_seconds'], isNull);
    expect(squatJump['intensity_value'], isNull);

    final turalCoreSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.26466/OPUS.856167'], limit: 1,
    );
    expect(turalCoreSource, hasLength(1));
    expect(turalCoreSource.single['metadata_json'], contains('12 core exercises'));
    expect(turalCoreSource.single['metadata_json'], contains('2 × 45 s'));
    final machaidzeFullTextSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.56580/geomedi65'], limit: 1,
    );
    expect(machaidzeFullTextSource, hasLength(1));
    expect(machaidzeFullTextSource.single['metadata_json'], contains('3–5 min rest'));
    expect(machaidzeFullTextSource.single['metadata_json'], contains('assessment tests'));


    final vasilescuStrengthRows = await db.query(
      'exercise_dose_evidence',
      where: 'source_id = ?',
      whereArgs: ['doi:10.29081/gsjesh.2023.24.2.03'],
    );
    expect(vasilescuStrengthRows, hasLength(7));
    expect(vasilescuStrengthRows.every((row) =>
      row['exercise_id'] == null &&
      row['age_group'] == 'غير محدد' &&
      row['age_min'] == 16 &&
      row['age_max'] == 18 &&
      row['sex'] == 'غير محدد' &&
      row['wrestling_style'] == 'غير محدد' &&
      row['sample_size'] == 18 &&
      row['frequency_per_week'] == 3 &&
      row['session_duration_seconds'] == 2400 &&
      row['review_status'] == 'pending_scientific_review' &&
      row['coach_approval_status'] == 'pending_coach_review'), isTrue);
    final plankCandidate = vasilescuStrengthRows.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2023_strength_candidate:fitness-ball-plank',
    );
    expect(plankCandidate['work_seconds'], 60);
    expect(plankCandidate['sets'], isNull);
    expect(plankCandidate['rest_between_sets_seconds'], isNull);
    expect(plankCandidate['reported_fields_json'], contains('work_seconds'));
    expect(plankCandidate['reported_fields_json'], isNot(contains('"sets"')));
    expect(plankCandidate['unreported_fields_json'], contains('sets'));
    expect(plankCandidate['unreported_fields_json'], contains('reps'));
    expect(plankCandidate['unreported_fields_json'], contains('rest_between_sets_seconds'));
    final deadliftCandidate = vasilescuStrengthRows.singleWhere(
      (row) => row['evidence_key'] == 'vasilescu_2023_strength_candidate:barbell-deadlift',
    );
    expect(deadliftCandidate['sets'], 4);
    expect(deadliftCandidate['reps'], '10');
    expect(deadliftCandidate['rest_between_sets_seconds'], 60);
    expect(deadliftCandidate['intervention_weeks'], isNull);
    expect(deadliftCandidate['unreported_fields_json'], contains('work_seconds'));

    final coordinationSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.33607/BJSHS.V3I70.484'], limit: 1,
    );
    expect(coordinationSource, hasLength(1));
    expect(coordinationSource.single['metadata_json'], contains('84 sessions'));
    expect(coordinationSource.single['metadata_json'], contains('180 minutes per examined coordination ability'));
    final adamenkoSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.24195/olympicus/2025-3.2'], limit: 1,
    );
    expect(adamenkoSource, hasLength(1));
    expect(adamenkoSource.single['metadata_json'], contains('Two academic hours per session'));
    final eyeTrackingSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.52188/ijpess.v5i4.1473'], limit: 1,
    );
    expect(eyeTrackingSource, hasLength(1));
    expect(eyeTrackingSource.single['metadata_json'], contains('90 minutes/session'));
    expect(eyeTrackingSource.single['metadata_json'], contains('Not separately quantified'));
    final gameBasedSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.15314/tsed.1743497'], limit: 1,
    );
    expect(gameBasedSource, hasLength(1));
    expect(gameBasedSource.single['metadata_json'], contains('capture the flag'));
    expect(gameBasedSource.single['metadata_json'], contains('approximately 60 min/session'));
    final takedownSkillSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.18662/rrem/15.4/796'], limit: 1,
    );
    expect(takedownSkillSource, hasLength(1));
    expect(takedownSkillSource.single['metadata_json'], contains('six instructional sessions'));
    final arabicYouthSource = await db.query(
      'exercise_evidence_sources',
      where: 'source_id = ?', whereArgs: ['doi:10.31185/wjoss.536'], limit: 1,
    );
    expect(arabicYouthSource, hasLength(1));
    expect(arabicYouthSource.single['metadata_json'], contains('2.591 years'));
    expect(arabicYouthSource.single['metadata_json'], contains('Not reported: weekly frequency'));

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
