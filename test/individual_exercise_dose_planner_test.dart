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

  test('explains which dose components a directly matched study did not report', () {
    final now = DateTime.now();
    final birthDate = DateTime(now.year - 16, now.month, now.day)
        .toIso8601String();
    final matchedAthlete = Athlete(
      id: 21,
      name: 'لاعب مطابق للسياق',
      birthDate: birthDate,
      sex: 'ذكر',
      wrestlingStyle: 'حرة',
      trainingLevel: 'متقدم',
      trainingExperienceYears: 4,
      createdAt: '2026-01-01T00:00:00.000',
    );
    final proposals = IndividualExerciseDosePlanner.generate(
      exercise: {
        'id': 901,
        'category': 'قدرات بدنية خاصة',
        'target_capacities': 'قوة عضلية',
      },
      athletes: [matchedAthlete],
      objectivesByAthlete: {21: 'القوة العضلية'},
      ageGroup: 'ناشئين',
      unitIntensity: 'متوسطة',
      section: 'الجزء الرئيسي',
      timeBudgetSeconds: 150,
      trainingMethod: 'فتري منخفض الشدة',
      sharedDose: null,
      doseEvidenceRecords: [
        {
          'exercise_id': 901,
          'dose_class': 'direct_protocol',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
          'age_min': 16,
          'age_max': 16,
          'sex': 'ذكور',
          'wrestling_style': 'حرة',
          'training_level': 'متقدم',
          'training_age_years_min': 2,
          'training_age_years_max': 6,
          'sets': 4,
          'reps': '10',
          'frequency_per_week': 3,
          'source_title': 'بروتوكول بحثي تجريبي',
          'source_year': 2025,
          'source_page': '12',
          'limitations': 'العينة محدودة ولا تثبت ملاءمة الجرعة لكل لاعب.',
        },
      ],
    );

    final note = proposals[21]!['_individualization_note'] as String;
    expect(note, contains('اجتاز 1 سجل بروتوكول مباشر'));
    expect(note, contains('المجموعات: 4'));
    expect(note, contains('التكرارات: 10'));
    expect(note, contains('حقول صُنفت صراحةً على أنها غير مذكورة'));
    expect(note, contains('الراحة بين المجموعات'));
    expect(note, contains('مقترحًا آليًا مستقلًا'));
  });

  test('uses explicit source field inventory and protocol text before labeling omissions', () {
    final now = DateTime.now();
    final athlete = Athlete(
      id: 31,
      name: 'لاعب عينة',
      birthDate: DateTime(now.year - 16, now.month, now.day)
          .toIso8601String(),
      sex: 'ذكر',
      wrestlingStyle: 'حرة',
      trainingLevel: 'متقدم',
      trainingExperienceYears: 4,
      createdAt: '2026-01-01T00:00:00.000',
    );
    final proposals = IndividualExerciseDosePlanner.generate(
      exercise: {'id': 902, 'category': 'قدرات بدنية خاصة'},
      athletes: [athlete],
      objectivesByAthlete: {31: 'القوة العضلية'},
      ageGroup: 'ناشئين',
      unitIntensity: 'متوسطة',
      section: 'الجزء الرئيسي',
      timeBudgetSeconds: 150,
      trainingMethod: 'فتري منخفض الشدة',
      sharedDose: null,
      doseEvidenceRecords: [
        {
          'exercise_id': 902,
          'dose_class': 'direct_protocol',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
          'age_min': 16,
          'age_max': 16,
          'sex': 'ذكور',
          'wrestling_style': 'حرة',
          'training_level': 'متقدم',
          'training_age_years_min': 2,
          'sets': null,
          'reps': null,
          'sets_protocol_text': 'ثلاث مجموعات؛ عشر تكرارات في كل مجموعة.',
          'reported_fields_json': '["sets_protocol_text","reps_protocol_text"]',
          'unreported_fields_json': '["rest_between_sets_seconds","intensity_value"]',
          'execution_protocol': 'أداء الحركة من وضع المصارعة مع ضبط فني.',
          'source_section': 'برنامج التدريبات',
          'table_figure': 'الجدول 2',
          'source_page': '7',
        },
      ],
    );
    final note = proposals[31]!['_individualization_note'] as String;
    expect(note, contains('وصف المجموعات/التكرارات'));
    expect(note, contains('ثلاث مجموعات؛ عشر تكرارات'));
    expect(note, contains('الراحة بين المجموعات'));
    expect(note, contains('قيمة الشدة'));
    expect(note, isNot(contains('لم تذكر الدراسة: المجموعات')));
    expect(note, contains('موضع التوثيق: برنامج التدريبات'));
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
