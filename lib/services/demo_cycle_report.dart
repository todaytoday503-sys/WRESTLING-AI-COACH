/// Builds a transparent, demo-only summary from the values already shown in
/// the isolated demo cycle. It does not call an AI model or persist any data.
class DemoCycleReport {
  static Map<String, Object?> build({
    required Map<String, Object?> athlete,
    required List<Map<String, Object?>> tests,
    required List<String> selectedGoals,
    required Map<String, Object> trainingModel,
    required int rpe,
    required int actualDurationMinutes,
    Map<String, Object?>? comparison,
  }) {
    final latestByName = <String, Map<String, Object?>>{};
    for (final row in tests) {
      final name = row['test_name']?.toString().trim() ?? '';
      if (name.isEmpty || row['result_value'] is! num) continue;
      final previous = latestByName[name];
      if (previous == null ||
          (row['recorded_at']?.toString() ?? '')
              .compareTo(previous['recorded_at']?.toString() ?? '') > 0) {
        latestByName[name] = row;
      }
    }
    final hasComparison = comparison != null;
    return {
      'demo_only': true,
      'athlete_name': athlete['name']?.toString() ?? 'غير محدد',
      'wrestling_style': athlete['wrestling_style']?.toString() ?? 'غير محدد',
      'experience_years': athlete['training_experience_years'],
      'test_count': latestByName.length,
      'latest_tests': latestByName.values.toList()
        ..sort((a, b) => (a['test_name'] ?? '').toString()
            .compareTo((b['test_name'] ?? '').toString())),
      'selected_goals': List<String>.unmodifiable(selectedGoals),
      'training_model': trainingModel['title']?.toString() ?? 'غير محدد',
      'model_objective': trainingModel['objective']?.toString() ?? '',
      'example_drills': List<String>.from(
        (trainingModel['drills'] as List?)?.map((e) => e.toString()) ?? const [],
      ),
      'rpe': rpe,
      'actual_duration_minutes': actualDurationMinutes,
      'session_load_au': rpe * actualDurationMinutes,
      'comparison': comparison == null
          ? null
          : Map<String, Object?>.unmodifiable(comparison),
      'comparison_available': hasComparison,
      'analysis_type': 'تلخيص حسابي وقاعدي للبيانات المعروضة؛ ليس ذكاءً اصطناعيًا توليديًا.',
      'limitations': [
        'جميع البيانات في هذا التقرير افتراضية ومعزولة عن ملفات المصارعين الحقيقيين.',
        'الحمل = RPE × المدة الفعلية بوحدة اعتباطية وصفية، وليس حدًا آمنًا أو توصية تدريبية.',
        'المقارنة الرقمية لا تثبت وحدها حدوث تكيف أو تحسن سببي.',
        'لا يصدر التقرير تشخيصًا طبيًا أو تصنيفًا معياريًا للمستوى.',
        'البرنامج والتدريبات أمثلة تعليمية، ويظل تقنين الجرعات وقرار التطبيق للمدرب.',
      ],
    };
  }
}
