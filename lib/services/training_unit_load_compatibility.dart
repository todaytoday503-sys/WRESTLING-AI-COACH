/// Checks whether generated main-part exercise intensity labels match the
/// unit intensity selected by the automatic weekly-load planner.
///
/// This is a categorical consistency check only. It does not estimate
/// physiological unit intensity or validate exercise-dose prescriptions.
class TrainingUnitLoadCompatibility {
  static Map<String, Object?> assess({
    required String targetIntensity,
    required List<Map<String, Object?>> exercises,
    required Map<int, Map<String, Object?>> doses,
  }) {
    final target = _normalizeTarget(targetIntensity);
    var independent = 0;
    var inherited = 0;
    var eligibilityAdjusted = 0;
    var missing = 0;
    var nonComparable = 0;
    var matched = 0;
    var mismatched = 0;
    var independentWork = 0.0;
    var independentWorkSeconds = 0;

    const percentageBasedCategories = {
      'قدرات بدنية عامة',
      'قدرات بدنية خاصة',
    };

    for (final exercise in exercises) {
      if (!percentageBasedCategories.contains(
        exercise['category']?.toString(),
      )) {
        nonComparable++;
        continue;
      }
      final id = exercise['id'];
      if (id is! int || doses[id] == null) {
        missing++;
        continue;
      }
      final dose = doses[id]!;
      final intensitySource = dose['dose_intensity_source']?.toString();
      if (intensitySource == 'eligibility_adjusted_library_intensity') {
        eligibilityAdjusted++;
        continue;
      }
      if (intensitySource != 'library_recorded_intensity') {
        inherited++;
        continue;
      }
      final intensity = _representativeIntensityPercent(
        dose['intensity']?.toString() ?? '',
      );
      final sets = (dose['sets'] as num?)?.toInt() ?? 1;
      final workPerSet = (dose['work_seconds'] as num?)?.toInt() ?? 0;
      final work = sets * workPerSet;
      if (intensity == null || work <= 0) {
        inherited++;
        continue;
      }
      independent++;
      final exerciseBand = _bandForPercent(intensity);
      if (target != null && exerciseBand == target) {
        matched++;
      } else {
        mismatched++;
      }
      independentWork += intensity * work;
      independentWorkSeconds += work;
    }

    final weightedIntensity = independentWorkSeconds == 0
        ? null
        : independentWork / independentWorkSeconds;
    final physicalComponentIntensity = weightedIntensity == null
        ? null
        : _bandForPercent(weightedIntensity);
    final total = exercises.length;
    final allPhysical = total > 0 && nonComparable == 0;
    final allIndependent = allPhysical && missing == 0 && inherited == 0 &&
        eligibilityAdjusted == 0 && independent == total;
    final derivedUnitIntensity = allIndependent
        ? physicalComponentIntensity
        : null;
    final status = total == 0
        ? 'لا توجد تدريبات رئيسية للتحليل'
        : missing > 0
            ? 'غير مكتمل — توجد جرعات بدنية غير متاحة'
            : nonComparable > 0
                ? 'تحقق جزئي — تضم الوحدة تدريبات بدنية ومهارية/تكتيكية بمقاييس شدة مختلفة؛ لا يصح اختزالها في متوسط نسبة واحدة'
                : independent == 0
                    ? 'غير قابل للتحقق المستقل — شدات التدريبات البدنية موروثة أو معدلة وفق الأهلية أو غير محددة'
                    : !allIndependent
                        ? 'تحقق جزئي — لم تُسجل شدة مستقلة لكل التدريبات البدنية'
                        : physicalComponentIntensity == null
                            ? 'غير قابل للتصنيف — المتوسط لا يقع داخل نطاق شدة محدد'
                            : target != null && physicalComponentIntensity == target
                                ? 'متوافق تصنيفيًا وفق متوسط شدات التدريبات البدنية المستقلة'
                                : 'يحتاج مراجعة — الشدة البدنية المستنتجة تختلف عن المستهدف';

    final reasons = <String>[];
    if (independent > 0) {
      reasons.add('تدريبات بدنية ذات شدة مستقلة مسجلة في المكتبة: $independent.');
      reasons.add('متوسط المكون البدني الموزون بزمن العمل: ${weightedIntensity!.toStringAsFixed(1)}%؛ تصنيفه: ${physicalComponentIntensity ?? 'غير قابل للتصنيف'}.');
    }
    if (inherited > 0) {
      reasons.add('تدريبات بدنية استخدمت هدف شدة الوحدة بدل شدة مستقلة: $inherited؛ لا تدخل في اشتقاق المكون البدني.');
    }
    if (eligibilityAdjusted > 0) {
      reasons.add('تدريبات بدنية خُفضت أو عُدلت شدتها بسبب قيود أهلية اللاعب: $eligibilityAdjusted؛ لا تدخل في اشتقاق الشدة المستقلة.');
    }
    if (missing > 0) {
      reasons.add('توجد $missing جرعة بدنية غير متاحة؛ يلزم استكمالها قبل الاعتماد.');
    }
    if (nonComparable > 0) {
      reasons.add('عدد التدريبات المهارية أو التكتيكية أو غير القائمة على النسب البدنية: $nonComparable؛ تعرض منفصلة ولا تحول إلى نسب مئوية افتراضية.');
    }
    if (allIndependent && derivedUnitIntensity != null && target != null &&
        derivedUnitIntensity == target) {
      reasons.add('تتوافق الشدة المستنتجة من المكون البدني مع الشدة المستهدفة تصنيفيًا.');
    } else {
      reasons.add('لا تُشتق شدة إجمالية للوحدة إلا إذا كانت جميع تدريباتها قابلة للمقارنة على مقياس واحد وكانت شداتها مستقلة ومسجلة.');
    }
    reasons.add('هذا تصنيف تخطيطي وصفي، وليس قياسًا فسيولوجيًا مباشرًا لشدة الوحدة.');

    return <String, Object?>{
      'target_intensity': targetIntensity,
      'derived_unit_intensity': derivedUnitIntensity,
      'derived_physical_component_intensity': physicalComponentIntensity,
      'weighted_independent_intensity_percent': weightedIntensity,
      'total_exercises': total,
      'independent_intensity_exercises': independent,
      'inherited_intensity_exercises': inherited,
      'eligibility_adjusted_intensity_exercises': eligibilityAdjusted,
      'non_comparable_intensity_exercises': nonComparable,
      'matched_exercises': matched,
      'mismatched_exercises': mismatched,
      'missing_doses': missing,
      'status': status,
      'reasons': reasons,
      'requires_coach_review': !allIndependent ||
          derivedUnitIntensity == null || target == null ||
          derivedUnitIntensity != target,
    };
  }

  static double? _representativeIntensityPercent(String intensity) {
    if (intensity.contains('أقل من الأقصى')) return 82.5;
    if (intensity.contains('أقصى') && !intensity.contains('غير معتمد')) return 95;
    if (intensity.contains('متوسط')) return 62.5;
    if (intensity.contains('خفيف')) return 42.5;
    if (intensity.contains('راحة إيجابية')) return 15;
    return null;
  }

  static String? _bandForPercent(double value) {
    if (value >= 90 && value <= 100) return 'أقصى';
    if (value >= 75 && value < 90) return 'أقل من الأقصى';
    if (value >= 50 && value < 75) return 'متوسط';
    if (value >= 35 && value < 50) return 'خفيف';
    if (value < 30) return 'راحة إيجابية';
    return null;
  }

  static String format(Map<String, Object?> result) {
    final reasons = (result['reasons'] as List?)?.join(' ') ?? '';
    return 'مراجعة توافق جرعات الوحدة: ${result['status']}. '
        'الشدة المستهدفة: ${result['target_intensity']}؛ شدة الوحدة المستنتجة: ${result['derived_unit_intensity'] ?? 'غير متاحة'}؛ ' 
        'شدة المكون البدني: ${result['derived_physical_component_intensity'] ?? 'غير متاحة'}؛ '
        'متوسط الشدات المستقلة: ${result['weighted_independent_intensity_percent'] == null ? 'غير متاح' : '${(result['weighted_independent_intensity_percent'] as num).toStringAsFixed(1)}%'}. '
        'الجرعات التي تطابق تصنيف الشدة المستهدف: ${result['matched_exercises']}؛ '
        'ذات تصنيف مختلف: ${result['mismatched_exercises']}؛ غير المتاحة: ${result['missing_doses']}؛ غير القابلة للمقارنة بالنسب: ${result['non_comparable_intensity_exercises'] ?? 0}. '
        '$reasons';
  }

  static String? _normalizeTarget(String value) {
    if (value == 'أقصى' || value == 'قصوى') return 'أقصى';
    if (value == 'أقل من الأقصى' || value == 'عالي' || value == 'مرتفعة') {
      return 'أقل من الأقصى';
    }
    if (value == 'متوسط' || value == 'متوسطة') return 'متوسط';
    if (value == 'خفيف' || value == 'منخفض' || value == 'منخفضة') return 'خفيف';
    if (value == 'راحة إيجابية') return 'راحة إيجابية';
    return null;
  }

}
