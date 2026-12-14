/// Checks whether recorded physical-exercise intensity labels match the
/// unit intensity selected by the weekly-load planner.
/// This is categorical consistency only, not a physiological unit-load measure.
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
    var unclassified = 0;
    var missing = 0;
    var nonComparable = 0;
    var matched = 0;
    var mismatched = 0;
    final distribution = <String, int>{
      'أقصى': 0,
      'أقل من الأقصى': 0,
      'متوسط': 0,
      'خفيف': 0,
      'راحة إيجابية': 0,
    };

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
      final sets = (dose['sets'] as num?)?.toInt() ?? 0;
      final workSeconds = (dose['work_seconds'] as num?)?.toInt() ?? 0;
      if (sets < 1 || workSeconds < 1) {
        missing++;
        continue;
      }
      final source = dose['dose_intensity_source']?.toString();
      if (source == 'eligibility_adjusted_library_intensity') {
        eligibilityAdjusted++;
        continue;
      }
      if (source == 'unit_target_fallback') {
        inherited++;
        continue;
      }
      if (source != 'library_recorded_intensity') {
        unclassified++;
        continue;
      }
      final band = _intensityBand(dose['intensity']?.toString() ?? '');
      if (band == null) {
        unclassified++;
        continue;
      }
      independent++;
      distribution[band] = (distribution[band] ?? 0) + 1;
      if (target == null) {
        continue;
      } else if (band == target) {
        matched++;
      } else {
        mismatched++;
      }
    }

    final total = exercises.length;
    final allPhysical = total > 0 && nonComparable == 0;
    final allIndependent = allPhysical &&
        missing == 0 &&
        inherited == 0 &&
        eligibilityAdjusted == 0 &&
        unclassified == 0 &&
        independent == total;
    final status = total == 0
        ? 'لا توجد تدريبات رئيسية للتحليل'
        : target == null
            ? 'لا يمكن إجراء المقارنة التصنيفية — شدة الوحدة المستهدفة غير محددة'
            : missing > 0
                ? 'غير مكتمل — توجد جرعات بدنية غير متاحة'
                : nonComparable > 0
                    ? 'تحقق جزئي — تضم الوحدة تدريبات بدنية ومهارية/تكتيكية بمقاييس مختلفة؛ لا يمكن اختزالها في شدة نسبية واحدة'
                    : eligibilityAdjusted > 0
                        ? 'تحقق جزئي — توجد شدات بدنية عُدلت وفق أهلية اللاعب'
                        : inherited > 0
                            ? 'غير قابل للتحقق المستقل — بعض شدات التدريبات موروثة من هدف الوحدة'
                            : unclassified > 0
                                ? 'تحقق جزئي — توجد تدريبات بدنية دون تصنيف شدة مستقل قابل للمقارنة'
                                : !allIndependent
                                    ? 'تحقق جزئي — لم تُسجل شدة مستقلة لكل التدريبات البدنية'
                                    : mismatched > 0
                                        ? 'تحتاج مراجعة — توجد تدريبات بدنية لا تطابق تصنيف الشدة المستهدف'
                                        : 'تطابق تصنيفي في شدات تدريبات المكون البدني مع المستهدف؛ لا يمثل قياسًا لشدة الوحدة';

    final reasons = <String>[];
    if (independent > 0) {
      reasons.add('التدريبات البدنية ذات الشدة المستقلة المسجلة في المكتبة: $independent من ${independent + inherited + eligibilityAdjusted + unclassified + missing}.');
      reasons.add('المطابقة التصنيفية: $matched؛ المختلفة: $mismatched.');
      final distributionText = distribution.entries
          .where((entry) => entry.value > 0)
          .map((entry) => '${entry.key}: ${entry.value}')
          .join('، ');
      reasons.add('توزيع الشدات المستقلة: $distributionText.');
    }
    if (inherited > 0) {
      reasons.add('تدريبات بدنية استخدمت هدف شدة الوحدة بدل شدة مستقلة: $inherited.');
    }
    if (eligibilityAdjusted > 0) {
      reasons.add('تدريبات بدنية عُدلت شدتها بسبب قيود أهلية اللاعب: $eligibilityAdjusted؛ لا تعامل كشدات مستقلة مسجلة.');
    }
    if (unclassified > 0) {
      reasons.add('تدريبات بدنية دون تصنيف شدة قابل للمقارنة: $unclassified.');
    }
    if (missing > 0) {
      reasons.add('توجد $missing جرعة بدنية غير متاحة؛ يلزم استكمالها قبل الاعتماد.');
    }
    if (nonComparable > 0) {
      reasons.add('التدريبات المهارية أو التكتيكية أو غير القائمة على النسب البدنية: $nonComparable؛ تعرض منفصلة ولا تحول إلى نسب مئوية افتراضية.');
    }
    reasons.add('المقارنة تفحص توافق تصنيفات الشدة المسجلة للتدريبات البدنية مع مستهدف الوحدة فقط؛ ولا تثبت أن الشدة الفسيولوجية الفعلية للوحدة مساوية له.');
    return <String, Object?>{
      'target_intensity': targetIntensity,
      'derived_unit_intensity': null,
      'derived_physical_component_intensity': null,
      'weighted_independent_intensity_percent': null,
      'total_exercises': total,
      'independent_intensity_exercises': independent,
      'inherited_intensity_exercises': inherited,
      'eligibility_adjusted_intensity_exercises': eligibilityAdjusted,
      'unclassified_intensity_exercises': unclassified,
      'non_comparable_intensity_exercises': nonComparable,
      'matched_exercises': matched,
      'mismatched_exercises': mismatched,
      'missing_doses': missing,
      'independent_intensity_distribution': distribution,
      'status': status,
      'reasons': reasons,
      'requires_coach_review': !allIndependent ||
          target == null ||
          matched != independent ||
          nonComparable > 0,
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

  static String format(Map<String, Object?> result) {
    final reasons = (result['reasons'] as List?)?.join(' ') ?? '';
    return 'مراجعة توافق تصنيفات شدات التدريبات مع شدة الوحدة: ${result['status']}. '
        'الشدة المستهدفة للوحدة: ${result['target_intensity']}؛ '
        'التدريبات المطابقة: ${result['matched_exercises']}؛ '
        'المختلفة: ${result['mismatched_exercises']}؛ '
        'الموروثة من هدف الوحدة: ${result['inherited_intensity_exercises']}؛ '
        'المعدلة وفق الأهلية: ${result['eligibility_adjusted_intensity_exercises']}؛ '
        'غير المصنفة: ${result['unclassified_intensity_exercises']}؛ '
        'الجرعات غير المتاحة: ${result['missing_doses']}؛ '
        'غير القابلة للمقارنة بالنسبة: ${result['non_comparable_intensity_exercises']}. '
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
