import 'dart:convert';
import '../models/athlete.dart';
import 'wrestling_load_dosage_engine.dart';
import 'exercise_dose_evidence_matcher.dart';
import 'training_textbook_load_principles.dart';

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
      final exclusionReasons = excludedEvidence
          .expand((item) => item is Map && item['match_reasons'] is List
              ? (item['match_reasons'] as List).map((reason) => reason.toString())
              : const <String>[])
          .toSet()
          .take(3)
          .join('؛ ');
      final matchedSources = eligibleEvidence.take(2).map((item) {
        if (item is! Map) return 'مصدر مباشر';
        final title = item['source_title']?.toString() ?? 'مصدر غير مسمى';
        final year = item['source_year']?.toString();
        final page = item['source_page']?.toString();
        return [title, if (year != null) year, if (page != null) 'ص $page'].join(' — ');
      }).join('؛ ');
      String doseFieldLabel(String key) {
        const labels = {
          'sets': 'المجموعات',
          'reps': 'التكرارات',
          'work_seconds': 'زمن العمل',
          'rest_between_reps_seconds': 'الراحة بين التكرارات',
          'rest_between_sets_seconds': 'الراحة بين المجموعات',
          'intensity_value': 'الشدة',
          'intensity_method': 'طريقة تحديد الشدة',
          'frequency_per_week': 'التكرار الأسبوعي',
          'intervention_weeks': 'مدة البرنامج',
          'session_duration_seconds': 'زمن الوحدة',
        };
        return labels[key] ?? key;
      }
      List<String> evidenceFieldList(Object? raw) {
        if (raw is List) return raw.map((value) => value.toString()).toList();
        if (raw is! String || raw.trim().isEmpty) return const [];
        try {
          final decoded = jsonDecode(raw);
          return decoded is List
              ? decoded.map((value) => value.toString()).toList()
              : const [];
        } catch (_) {
          return const [];
        }
      }
      final directProtocolDetails = eligibleEvidence.take(2).map((item) {
        if (item is! Map) return '';
        final reported = <String>[];
        final unreported = <String>[];
        for (final key in [
          'sets', 'reps', 'work_seconds', 'rest_between_reps_seconds',
          'rest_between_sets_seconds', 'rest_protocol_text', 'sets_protocol_text',
          'intensity_value', 'intensity_method', 'frequency_per_week',
          'intervention_weeks', 'session_duration_seconds',
        ]) {
          final value = item[key];
          if (value != null && value.toString().trim().isNotEmpty) {
            reported.add('${doseFieldLabel(key)}: $value');
          }
        }
        final explicitlyReported = evidenceFieldList(item['reported_fields_json']);
        final explicitlyUnreported = evidenceFieldList(item['unreported_fields_json']);
        final fieldNames = <String, String>{
          'sets': 'المجموعات',
          'reps': 'التكرارات',
          'work_seconds': 'زمن العمل الرقمي',
          'exercise_work_seconds_numeric': 'زمن العمل الرقمي',
          'rest_between_reps_seconds': 'الراحة بين التكرارات',
          'rest_between_sets_seconds': 'الراحة بين المجموعات',
          'intensity_value': 'قيمة الشدة',
          'intensity_method': 'طريقة تحديد الشدة',
          'frequency_per_week': 'التكرار الأسبوعي',
          'intervention_weeks': 'مدة التدخل بالأسابيع',
          'session_duration_seconds': 'زمن الوحدة',
          'exercise_work_protocol_text': 'وصف تنفيذ التدريب',
          'exercise_specific_progression': 'التدرج الخاص بالتدريب',
        };
        for (final field in explicitlyUnreported) {
          unreported.add(fieldNames[field] ?? field);
        }
        // Older evidence records may not carry explicit field inventories.
        // Use null numeric fields as a fallback only when that inventory is absent.
        if (explicitlyUnreported.isEmpty) {
          for (final key in [
            'sets', 'reps', 'work_seconds', 'rest_between_reps_seconds',
            'rest_between_sets_seconds', 'intensity_value', 'intensity_method',
          ]) {
            if (item[key] == null) unreported.add(doseFieldLabel(key));
          }
        }
        final protocolTexts = <String>[];
        for (final key in [
          'sets_protocol_text', 'rest_protocol_text', 'execution_protocol',
          'progression_description', 'sample_description',
        ]) {
          final value = item[key]?.toString().trim();
          if (value != null && value.isNotEmpty) {
            final label = key == 'sets_protocol_text'
                ? 'وصف المجموعات/التكرارات'
                : key == 'rest_protocol_text'
                    ? 'وصف الراحة'
                    : key == 'execution_protocol'
                        ? 'بروتوكول التنفيذ'
                        : key == 'progression_description'
                            ? 'التدرج'
                            : 'وصف العينة';
            protocolTexts.add('$label: $value');
          }
        }
        final location = [
          item['source_section']?.toString(),
          item['table_figure']?.toString(),
          if (item['source_page'] != null) 'ص ${item['source_page']}',
        ].where((value) => value != null && value.trim().isNotEmpty).join(' — ');
        return [
          if (reported.isNotEmpty) 'البيانات الرقمية المسجلة: ${reported.join('، ')}.',
          if (protocolTexts.isNotEmpty) protocolTexts.join(' '),
          if (explicitlyReported.isNotEmpty)
            'حقول وثّقها سجل المصدر: ${explicitlyReported.map((field) => fieldNames[field] ?? field).join('، ')}.',
          if (unreported.isNotEmpty)
            'حقول صُنفت صراحةً على أنها غير مذكورة: ${unreported.toSet().join('، ')}.',
          if (location.isNotEmpty) 'موضع التوثيق: $location.',
          if ((item['limitations']?.toString().trim().isNotEmpty ?? false))
            'حدود المصدر: ${item['limitations']}.',
          if ((item['safety_constraints']?.toString().trim().isNotEmpty ?? false))
            'اعتبارات السلامة: ${item['safety_constraints']}.',
        ].join(' ');
      }).where((value) => value.isNotEmpty).join(' ');
      final textbookReview = TrainingTextbookLoadPrinciples.review(
        objective: entry.value,
        category: exercise['category']?.toString() ?? '',
        intensity: proposal['intensity']?.toString() ?? '',
        sets: (proposal['sets'] as num?)?.toInt() ?? 0,
        workSeconds: (proposal['work_seconds'] as num?)?.toInt() ?? 0,
        restSeconds: (proposal['rest_between_sets_seconds'] as num?)?.toInt() ??
            (proposal['rest_seconds'] as num?)?.toInt() ?? 0,
        allocatedSeconds: timeBudgetSeconds,
        section: section,
      );
      final textbookReviewNote = (textbookReview['notes'] as List).join(' ');
      final evidenceNote = eligibleEvidence.isEmpty
          ? 'لا توجد جرعة منشورة مباشرة اجتازت مراجعة المصدر واعتماد المدرب ومطابقة السياق لهذا اللاعب. السجلات المرتبطة: ${evidenceAssessment['linked_record_count']}؛ المستبعدة: ${excludedEvidence.length}. أسباب الاستبعاد: ${exclusionReasons.isEmpty ? 'لا توجد سجلات مرتبطة' : exclusionReasons}. الجرعة أدناه مقترح آلي تصنيفي، وليست جرعة مثبتة أو منقولة من دراسة.'
          : 'اجتاز ${eligibleEvidence.length} سجل بروتوكول مباشر فحص السياق والمراجعة: $matchedSources. المطابقة لا تعني أن الدراسة ذكرت جميع عناصر الجرعة ولا تجعل البروتوكول وصفة جاهزة. $directProtocolDetails وتظل الجرعة المعروضة أدناه مقترحًا آليًا مستقلًا؛ لا تُنقل جرعة الدراسة تلقائيًا، ويُراجع المدرب مدى ملاءمتها.';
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
        'textbook_load_review': textbookReview,
        '_textbook_load_review_note': textbookReviewNote,
        '_dose_evidence_assessment': evidenceAssessment,
        '_objective_name': entry.value,
        '_comparison_to_shared': sharedDose == null
            ? 'no_shared_proposal'
            : sameAsShared
                ? 'same_as_shared'
                : 'differs_from_shared',
        '_individualization_note': [
          'مقترح آلي فردي قائم على قواعد تصنيفية، وليس جرعة منشورة أو مثبتة علميًا.',
          'مراجعة مبادئ الكتاب: ${textbookReview['principle']}. $textbookReviewNote',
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
