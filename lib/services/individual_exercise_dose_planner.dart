import '../models/athlete.dart';
import 'wrestling_load_dosage_engine.dart';
import 'exercise_dose_evidence_matcher.dart';

/// Creates transparent, per-athlete proposals only for athletes assigned
/// to a given exercise. Each proposal receives that athlete's own experience
/// and level; no group average is substituted.
class IndividualExerciseDosePlanner {
  static Map<int, Map<String, Object?>> generate({
    required Map<String, Object?> exercise,
    required List<Athlete> athletes,
    required Map<int, String> objectivesByAthlete,
    required String ageGroup,
    required String unitIntensity,
    required String section,
    required int timeBudgetSeconds,
    required String trainingMethod,
    required Map<String, Object?>? sharedDose,
    List<Map<String, Object?>> doseEvidenceRecords = const <Map<String, Object?>>[],
  }) {
    final result = <int, Map<String, Object?>>{};
    for (final entry in objectivesByAthlete.entries) {
      final matchingAthletes = athletes.where((item) => item.id == entry.key).toList();
      if (matchingAthletes.isEmpty || timeBudgetSeconds < 8) continue;
      final athlete = matchingAthletes.first;
      final experienceNote = athlete.trainingExperienceYears == null
          ? 'لا توجد سنوات خبرة مسجلة لهذا اللاعب؛ لم تُفترض قيمة بديلة.'
          : 'استخدمت سنوات الخبرة المسجلة لهذا اللاعب بصورة فردية.';
      final proposal = WrestlingLoadDosageEngine.generate(
        exercise: exercise,
        ageGroup: ageGroup,
        unitIntensity: unitIntensity,
        timeBudgetSeconds: timeBudgetSeconds,
        section: section,
        trainingMethod: trainingMethod,
        trainingLevel: athlete.trainingLevel,
        averageExperienceYears: athlete.trainingExperienceYears,
        experienceContextNote: experienceNote,
        hasAssessmentData: false,
      );
      if (proposal == null ||
          WrestlingLoadDosageEngine.totalSeconds(proposal) != timeBudgetSeconds) {
        continue;
      }
      final evidenceAssessment = ExerciseDoseEvidenceMatcher.assess(
        athlete: athlete,
        exerciseId: (exercise['id'] as num?)?.toInt() ?? -1,
        records: doseEvidenceRecords,
      );
      final eligibleEvidence = evidenceAssessment['eligible_records'] as List;
      final excludedEvidence = evidenceAssessment['excluded_records'] as List;
      final evidenceNote = eligibleEvidence.isEmpty
          ? 'لا توجد جرعة منشورة مطابقة ومجازة يمكن الاستناد إليها لهذا اللاعب؛ السجلات المرتبطة: ${evidenceAssessment['linked_record_count']}، المستبعدة لعدم اكتمال المطابقة أو الاعتماد: ${excludedEvidence.length}. لا تُنقل جرعة دراسة تلقائيًا.'
          : 'يوجد ${eligibleEvidence.length} سجل مباشر اجتاز فحص السياق والمراجعة؛ لا يمثل وصفة جاهزة، ويظل فحص تفاصيل المصدر وحدود التطبيق واعتماد المدرب لازمًا.';
      final fields = [
        'sets',
        'reps',
        'work_seconds',
        'rest_seconds',
        'rest_between_reps_seconds',
        'intensity',
        'total_seconds',
      ];
      final sameAsShared = sharedDose != null &&
          fields.every((key) => proposal[key]?.toString() == sharedDose[key]?.toString());
      result[entry.key] = {
        ...proposal,
        '_dose_evidence_assessment': evidenceAssessment,
        '_objective_name': entry.value,
        '_comparison_to_shared': sharedDose == null
            ? 'no_shared_proposal'
            : sameAsShared
                ? 'same_as_shared'
                : 'differs_from_shared',
        '_individualization_note': [
          'مقترح آلي فردي قائم على قواعد تصنيفية، وليس جرعة منشورة أو مثبتة علميًا.',
          evidenceNote,
          'المستوى: ${athlete.trainingLevel}.',
          athlete.trainingExperienceYears == null
              ? 'الخبرة التدريبية غير مسجلة.'
              : 'الخبرة المسجلة: ${athlete.trainingExperienceYears} سنة.',
          sharedDose == null
              ? 'لم يتوفر مقترح مشترك للمقارنة؛ يراجع المدرب الجرعة قبل الاعتماد.'
              : sameAsShared
                  ? 'لم ينتج عن بيانات اللاعب اختلاف عن المقترح المشترك.'
                  : 'يجب مراجعة الاختلاف مع المدرب قبل الاعتماد.',
        ].join(' '),
      };
    }
    return result;
  }
}
