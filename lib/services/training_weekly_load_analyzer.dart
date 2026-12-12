/// Aggregates unit-level dose evidence against the coach-approved weekly wave.
/// Descriptive planning review only; it does not calculate physiological load.
class TrainingWeeklyLoadAnalyzer {
  static Map<String, Object?> analyze({
    required List<Map<String, Object?>> units,
  }) {
    final plannedDistribution = <String, int>{
      'أقصى': 0,
      'أقل من الأقصى': 0,
      'متوسط': 0,
      'خفيف': 0,
      'راحة إيجابية': 0,
    };
    final recordedExerciseDistribution = <String, int>{
      'أقصى': 0,
      'أقل من الأقصى': 0,
      'متوسط': 0,
      'خفيف': 0,
      'راحة إيجابية': 0,
    };
    var independentExercises = 0;
    var inheritedExercises = 0;
    var adjustedExercises = 0;
    var unclassifiedExercises = 0;
    var nonComparableExercises = 0;
    var missingDoses = 0;
    var mismatchedExercises = 0;
    var unitsWithIndependentData = 0;
    final warnings = <String>[];

    String? band(Object? raw) {
      final value = raw?.toString() ?? '';
      if (value.contains('أقل من الأقصى')) return 'أقل من الأقصى';
      if (value.contains('أقصى')) return 'أقصى';
      if (value.contains('متوسط')) return 'متوسط';
      if (value.contains('راحة إيجابية')) return 'راحة إيجابية';
      if (value.contains('خفيف') || value.contains('منخفض')) return 'خفيف';
      return null;
    }

    bool isHigh(String? value) =>
        value == 'أقل من الأقصى' || value == 'أقصى';

    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      final planned = band(unit['intensity']);
      if (planned != null) {
        plannedDistribution[planned] = (plannedDistribution[planned] ?? 0) + 1;
      }
      if (i > 0) {
        final previous = band(units[i - 1]['intensity']);
        if (isHigh(previous) && isHigh(planned)) {
          warnings.add('الوحدتان ${i} و${i + 1} مرتفعتا الحمل ومتتاليتان؛ راجع الاستشفاء.');
        }
      }

      final profile = unit['profile'] is Map
          ? unit['profile'] as Map
          : const <Object?, Object?>{};
      final compatibility = unit['compatibility'] is Map
          ? unit['compatibility'] as Map
          : const <Object?, Object?>{};
      final independent = (profile['independent_intensity_exercises'] as num?)?.toInt() ?? 0;
      independentExercises += independent;
      inheritedExercises += (profile['inherited_intensity_exercises'] as num?)?.toInt() ?? 0;
      adjustedExercises += (profile['eligibility_adjusted_intensity_exercises'] as num?)?.toInt() ?? 0;
      unclassifiedExercises += (profile['unclassified_intensity_exercises'] as num?)?.toInt() ?? 0;
      nonComparableExercises += (profile['non_comparable_intensity_exercises'] as num?)?.toInt() ?? 0;
      missingDoses += (compatibility['missing_doses'] as num?)?.toInt() ?? 0;
      mismatchedExercises += (compatibility['mismatched_exercises'] as num?)?.toInt() ?? 0;
      if (independent > 0) unitsWithIndependentData++;
      final distribution = profile['independent_intensity_distribution'];
      if (distribution is Map) {
        for (final key in recordedExerciseDistribution.keys) {
          recordedExerciseDistribution[key] =
              (recordedExerciseDistribution[key] ?? 0) +
              ((distribution[key] as num?)?.toInt() ?? 0);
        }
      }
      final unitMismatches = (compatibility['mismatched_exercises'] as num?)?.toInt() ?? 0;
      if (unitMismatches > 0) {
        warnings.add('الوحدة ${i + 1}: توجد تدريبات بدنية لا تطابق تصنيف الشدة المستهدف.');
      }
      if (independent == 0) {
        warnings.add('الوحدة ${i + 1}: لا توجد بيانات شدة مستقلة كافية لتدقيق المكون البدني.');
      }
    }

    return <String, Object?>{
      'units': units.length,
      'planned_intensity_distribution': plannedDistribution,
      'recorded_exercise_intensity_distribution': recordedExerciseDistribution,
      'independent_intensity_exercises': independentExercises,
      'inherited_intensity_exercises': inheritedExercises,
      'eligibility_adjusted_intensity_exercises': adjustedExercises,
      'unclassified_intensity_exercises': unclassifiedExercises,
      'non_comparable_intensity_exercises': nonComparableExercises,
      'missing_doses': missingDoses,
      'mismatched_exercises': mismatchedExercises,
      'units_with_independent_data': unitsWithIndependentData,
      'warnings': warnings,
      'basis': 'weekly aggregation of unit dose records; descriptive only, not physiological load',
    };
  }

  static String format(Map<String, Object?> result) {
    String distributionText(Object? raw) {
      if (raw is! Map) return 'غير متاح';
      final parts = raw.entries
          .where((entry) => (entry.value as num?)?.toInt() != 0)
          .map((entry) => '${entry.key}: ${entry.value}')
          .toList();
      return parts.isEmpty ? 'لا توجد بيانات مستقلة' : parts.join('، ');
    }

    final warnings = (result['warnings'] as List?)?.cast<String>() ?? const <String>[];
    return 'مراجعة أسبوعية تربط تموج الوحدات ببيانات جرعاتها: عدد الوحدات ${result['units']}؛ '
        'توزيع الشدة المخطط: ${distributionText(result['planned_intensity_distribution'])}؛ '
        'توزيع الشدات المستقلة المسجلة للتدريبات البدنية: ${distributionText(result['recorded_exercise_intensity_distribution'])}؛ '
        'تدريبات ذات شدة مستقلة: ${result['independent_intensity_exercises']}؛ '
        'موروثة من هدف الوحدة: ${result['inherited_intensity_exercises']}؛ '
        'معدلة وفق الأهلية: ${result['eligibility_adjusted_intensity_exercises']}؛ '
        'غير مصنفة: ${result['unclassified_intensity_exercises']}؛ '
        'غير قابلة للمقارنة النسبية: ${result['non_comparable_intensity_exercises']}؛ '
        'جرعات مفقودة: ${result['missing_doses']}؛ '
        'اختلافات تصنيفية: ${result['mismatched_exercises']}؛ '
        'وحدات بها بيانات مستقلة: ${result['units_with_independent_data']}. '
        '${warnings.isEmpty ? 'لم تُسجل تحذيرات آلية في هذا الفحص.' : warnings.join(' ')} '
        'هذا فحص تنظيمي وصفي، وليس حسابًا للحمل الفسيولوجي الأسبوعي.';
  }
}
