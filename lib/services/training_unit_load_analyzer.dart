/// Summarizes generated main-part doses at unit level.
/// This is a transparent planning profile, not a validated physiological load model.
class TrainingUnitLoadAnalyzer {
  static Map<String, Object?> analyze({
    required List<Map<String, Object?>> exercises,
    required Map<int, Map<String, Object?>> doses,
  }) {
    var activeWorkSeconds = 0;
    var restSeconds = 0;
    var independentIntensityExercises = 0;
    var inheritedIntensityExercises = 0;
    var eligibilityAdjustedIntensityExercises = 0;
    var unclassifiedIntensityExercises = 0;
    var nonComparableIntensityExercises = 0;
    var percentageComparableExercises = 0;
    var analyzedExercises = 0;
    final intensityDistribution = <String, int>{
      'أقصى': 0,
      'أقل من الأقصى': 0,
      'متوسط': 0,
      'خفيف': 0,
      'راحة إيجابية': 0,
    };

    for (final exercise in exercises) {
      final id = exercise['id'];
      if (id is! int) continue;
      final isPhysicalCapacity = const {
        'قدرات بدنية عامة',
        'قدرات بدنية خاصة',
      }.contains(exercise['category']?.toString());
      if (isPhysicalCapacity) {
        percentageComparableExercises++;
      } else {
        nonComparableIntensityExercises++;
      }

      final dose = doses[id];
      if (dose == null) continue;
      final sets = (dose['sets'] as num?)?.toInt() ?? 0;
      final workPerSet = (dose['work_seconds'] as num?)?.toInt() ?? 0;
      final restBetweenSets =
          (dose['rest_between_sets_seconds'] as num?)?.toInt() ??
          (dose['rest_seconds'] as num?)?.toInt() ?? 0;
      if (sets < 1 || workPerSet < 1) continue;

      activeWorkSeconds += sets * workPerSet;
      restSeconds += (sets - 1) * restBetweenSets;
      analyzedExercises++;
      if (!isPhysicalCapacity) continue;

      final source = dose['dose_intensity_source']?.toString();
      if (source == 'unit_target_fallback') {
        inheritedIntensityExercises++;
        continue;
      }
      if (source == 'eligibility_adjusted_library_intensity') {
        eligibilityAdjustedIntensityExercises++;
        continue;
      }
      if (source != 'library_recorded_intensity') {
        unclassifiedIntensityExercises++;
        continue;
      }

      final band = _intensityBand(dose['intensity']?.toString() ?? '');
      if (band == null) {
        unclassifiedIntensityExercises++;
        continue;
      }
      independentIntensityExercises++;
      intensityDistribution[band] = (intensityDistribution[band] ?? 0) + 1;
    }

    final elapsedSeconds = activeWorkSeconds + restSeconds;
    final densityPercent = elapsedSeconds == 0
        ? null
        : activeWorkSeconds * 100 / elapsedSeconds;
    return <String, Object?>{
      'analyzed_exercises': analyzedExercises,
      'active_work_seconds': activeWorkSeconds,
      'rest_seconds': restSeconds,
      'main_elapsed_seconds': elapsedSeconds,
      'density_percent': densityPercent,
      'work_rest_ratio': restSeconds == 0
          ? (activeWorkSeconds > 0 ? 'عمل دون راحة بين المجموعات' : 'غير متاح')
          : '\${(activeWorkSeconds / restSeconds).toStringAsFixed(2)}:1',
      'independent_intensity_exercises': independentIntensityExercises,
      'inherited_intensity_exercises': inheritedIntensityExercises,
      'eligibility_adjusted_intensity_exercises':
          eligibilityAdjustedIntensityExercises,
      'unclassified_intensity_exercises': unclassifiedIntensityExercises,
      'non_comparable_intensity_exercises': nonComparableIntensityExercises,
      'percentage_comparable_exercises': percentageComparableExercises,
      'independent_intensity_distribution': intensityDistribution,
      'intensity_source_status':
          independentIntensityExercises == percentageComparableExercises &&
                  percentageComparableExercises > 0
              ? 'all_percentage_comparable_exercises_independently_specified'
              : independentIntensityExercises > 0
                  ? 'partially_independently_specified'
                  : 'no_independent_intensity_data',
      'basis': 'generated_main_part_doses; descriptive planning estimate only',
    };
  }

  static String? _intensityBand(String intensity) {
    if (intensity.contains('غير معتمد')) return null;
    if (intensity.contains('أقل من الأقصى')) return 'أقل من الأقصى';
    if (intensity.contains('أقصى')) return 'أقصى';
    if (intensity.contains('متوسط')) return 'متوسط';
    if (intensity.contains('خفيف')) return 'خفيف';
    if (intensity.contains('راحة إيجابية')) return 'راحة إيجابية';
    return null;
  }

  static String format(Map<String, Object?> profile) {
    final work = (profile['active_work_seconds'] as num?)?.toInt() ?? 0;
    final rest = (profile['rest_seconds'] as num?)?.toInt() ?? 0;
    final elapsed = (profile['main_elapsed_seconds'] as num?)?.toInt() ?? 0;
    final density = profile['density_percent'] as num?;
    final independentCount =
        (profile['independent_intensity_exercises'] as num?)?.toInt() ?? 0;
    final inheritedCount =
        (profile['inherited_intensity_exercises'] as num?)?.toInt() ?? 0;
    final adjustedCount =
        (profile['eligibility_adjusted_intensity_exercises'] as num?)?.toInt() ??
            0;
    final distribution =
        profile['independent_intensity_distribution'] as Map? ?? const {};
    final distributionText = distribution.entries
        .where((entry) => (entry.value as num?)?.toInt() != 0)
        .map((entry) => '\${entry.key}: \${entry.value}')
        .join('، ');
    final count = (profile['analyzed_exercises'] as num?)?.toInt() ?? 0;
    String minutes(int seconds) => (seconds / 60).toStringAsFixed(1);
    return 'تحليل الجزء الرئيسي من الجرعات المولدة: $count تدريبات؛ '
        'زمن العمل الفعلي \${minutes(work)} دقيقة؛ '
        'الراحة بين المجموعات \${minutes(rest)} دقيقة؛ '
        'الزمن المحسوب للعمل والراحة \${minutes(elapsed)} دقيقة؛ '
        'كثافة العمل \${density == null ? 'غير متاحة' : '\${density.toStringAsFixed(1)}%'}؛ '
        'نسبة العمل إلى الراحة \${profile['work_rest_ratio'] ?? 'غير متاحة'}؛ '
        'توزيع تصنيفات الشدة المستقلة المسجلة للمكون البدني: '
        '\${distributionText.isEmpty ? 'غير متاح' : distributionText}؛ '
        'التدريبات البدنية ذات الشدة المسجلة في المكتبة: $independentCount؛ '
        'الموروثة من هدف الوحدة: $inheritedCount؛ '
        'المعدلة وفق أهلية اللاعب: $adjustedCount؛ '
        'التدريبات المهارية/التكتيكية أو غير القابلة للمقارنة بالنسبة المئوية: '
        '\${profile['non_comparable_intensity_exercises'] ?? 0}؛ '
        'لا يُحسب متوسط نسب افتراضي ولا تُشتق شدة فسيولوجية إجمالية للوحدة من هذه التصنيفات.';
  }
}
