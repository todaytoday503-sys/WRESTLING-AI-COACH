import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/models/athlete.dart';
import 'package:wrestling_ai_coach/services/individual_exercise_dose_planner.dart';
import 'package:wrestling_ai_coach/services/wrestling_load_dosage_engine.dart';

void main() {
  Athlete athlete({
    required int id,
    required String name,
    required String level,
    required double? experience,
  }) => Athlete(
        id: id,
        name: name,
        trainingLevel: level,
        trainingExperienceYears: experience,
        createdAt: '2026-01-01T00:00:00.000',
      );

  test('creates athlete-specific proposals without replacing the shared dose', () {
    final exercise = <String, Object?>{
      'category': 'قدرات بدنية خاصة',
      'target_capacities': 'قوة عضلية',
    };
    const budget = 150;
    final shared = WrestlingLoadDosageEngine.generate(
      exercise: exercise,
      ageGroup: 'ناشئين',
      unitIntensity: 'متوسطة',
      section: 'الجزء الرئيسي',
      timeBudgetSeconds: budget,
      trainingLevel: 'متوسط',
      averageExperienceYears: 3,
    );
    final athletes = [
      athlete(id: 11, name: 'لاعب مبتدئ', level: 'مبتدئ', experience: 0.5),
      athlete(id: 12, name: 'لاعب متقدم', level: 'متقدم', experience: 5),
      athlete(id: 13, name: 'خبرة غير مسجلة', level: 'متوسط', experience: null),
    ];
    final proposals = IndividualExerciseDosePlanner.generate(
      exercise: exercise,
      athletes: athletes,
      objectivesByAthlete: {
        11: 'القوة العضلية',
        12: 'القوة العضلية',
        13: 'القوة العضلية',
      },
      ageGroup: 'ناشئين',
      unitIntensity: 'متوسطة',
      section: 'الجزء الرئيسي',
      timeBudgetSeconds: budget,
      trainingMethod: 'فتري منخفض الشدة',
      sharedDose: shared,
    );

    expect(proposals.keys, containsAll([11, 12, 13]));
    for (final proposal in proposals.values) {
      expect(WrestlingLoadDosageEngine.totalSeconds(proposal), budget);
      expect(proposal['_objective_name'], 'القوة العضلية');
      expect(proposal['dose_evidence_class'], 'experimental_proposed');
      expect(proposal['_individualization_note'], contains('مقترح آلي فردي'));
    }
    expect(proposals[13]!['_individualization_note'], contains('غير مسجلة'));
    expect(shared, isNotNull);
    expect(WrestlingLoadDosageEngine.totalSeconds(shared!), budget);
  });

  test('does not generate proposals for unassigned athletes or missing athlete records', () {
    final proposals = IndividualExerciseDosePlanner.generate(
      exercise: {'category': 'مهارات فنية', 'target_capacities': 'تنفيذ مهارة'},
      athletes: [athlete(id: 1, name: 'لاعب', level: 'متوسط', experience: 2)],
      objectivesByAthlete: {1: 'مهارة هجومية', 2: 'مهارة دفاعية'},
      ageGroup: 'ناشئين',
      unitIntensity: 'متوسطة',
      section: 'الجزء الرئيسي',
      timeBudgetSeconds: 120,
      trainingMethod: 'مستمر',
      sharedDose: null,
    );
    expect(proposals.keys, [1]);
  });
}
