/// Summarizes generated main-part doses at unit level.
/// This is a transparent planning profile, not a validated physiological load model.
class TrainingUnitLoadAnalyzer {
  static Map<String, Object?> analyze({
    required List<Map<String, Object?>> exercises,
    required Map<int, Map<String, Object?>> doses,
  }) {
    var activeWorkSeconds = 0;
    var restSeconds = 0;
    var weightedIntensityWork = 0.0;
    var weightedIntensitySeconds = 0;
    var analyzedExercises = 0;
    for (final exercise in exercises) {
      final id = exercise['id'];
      if (id is! int) continue;
      final dose = doses[id];
      if (dose == null) continue;
      final sets = (dose['sets'] as num?)?.toInt() ?? 0;
      final workPerSet = (dose['work_seconds'] as num?)?.toInt() ?? 0;
      final restBetweenSets =
          (dose['rest_between_sets_seconds'] as num?)?.toInt() ??
          (dose['rest_seconds'] as num?)?.toInt() ?? 0;
      if (sets < 1 || workPerSet < 1) continue;
      final work = sets * workPerSet;
      final rest = (sets - 1) * restBetweenSets;
      activeWorkSeconds += work;
      restSeconds += rest;
      analyzedExercises++;
      final intensityPercent = _representativeIntensityPercent(
        dose['intensity']?.toString() ?? '',
      );
      if (intensityPercent != null) {
        weightedIntensityWork += intensityPercent * work;
        weightedIntensitySeconds += work;
      }
    }
    final elapsedSeconds = activeWorkSeconds + restSeconds;
    final densityPercent = elapsedSeconds == 0
        ? null
        : activeWorkSeconds * 100 / elapsedSeconds;
    final weightedIntensityPercent = weightedIntensitySeconds == 0
        ? null
        : weightedIntensityWork / weightedIntensitySeconds;
    return <String, Object?>{
      'analyzed_exercises': analyzedExercises,
      'active_work_seconds': activeWorkSeconds,
      'rest_seconds': restSeconds,
      'main_elapsed_seconds': elapsedSeconds,
      'density_percent': densityPercent,
      'work_rest_ratio': restSeconds == 0
          ? (activeWorkSeconds > 0 ? 'عمل دون راحة بين المجموعات' : 'غير متاح')
          : '${(activeWorkSeconds / restSeconds).toStringAsFixed(2)}:1',
      'weighted_exercise_intensity_percent': weightedIntensityPercent,
      'basis': 'generated_main_part_doses; descriptive planning estimate only',
    };
  }

  /// Band midpoints are descriptive representatives for dose-weighting only,
  /// not a physiological conversion into whole-unit intensity.
  static double? _representativeIntensityPercent(String intensity) {
    if (intensity.contains('أقل من الأقصى')) return 82.5;
    if (intensity.contains('أقصى') && !intensity.contains('غير معتمد')) return 95;
    if (intensity.contains('متوسط')) return 62.5;
    if (intensity.contains('خفيف')) return 42.5;
    if (intensity.contains('راحة إيجابية')) return 15;
    return null;
  }

  static String format(Map<String, Object?> profile) {
    final work = (profile['active_work_seconds'] as num?)?.toInt() ?? 0;
    final rest = (profile['rest_seconds'] as num?)?.toInt() ?? 0;
    final elapsed = (profile['main_elapsed_seconds'] as num?)?.toInt() ?? 0;
    final density = profile['density_percent'] as num?;
    final weighted = profile['weighted_exercise_intensity_percent'] as num?;
    final count = (profile['analyzed_exercises'] as num?)?.toInt() ?? 0;
    String minutes(int seconds) => (seconds / 60).toStringAsFixed(1);
    return 'تحليل الجزء الرئيسي من الجرعات المولدة: $count تدريبات؛ '
        'زمن العمل الفعلي ${minutes(work)} دقيقة؛ '
        'الراحة بين المجموعات ${minutes(rest)} دقيقة؛ '
        'الزمن المحسوب للعمل والراحة ${minutes(elapsed)} دقيقة؛ '
        'كثافة العمل ${density == null ? 'غير متاحة' : '${density.toStringAsFixed(1)}%'}؛ '
        'نسبة العمل إلى الراحة ${profile['work_rest_ratio'] ?? 'غير متاحة'}؛ '
        'متوسط الشدة التقديري للجرعات موزونًا بزمن العمل '
        '${weighted == null ? 'غير متاح' : '${weighted.toStringAsFixed(1)}%'}؛ '
        'هذه مؤشرات وصفية لمحتوى الجرعات وليست قياسًا فسيولوجيًا مباشرًا لشدة الوحدة.';
  }
}
