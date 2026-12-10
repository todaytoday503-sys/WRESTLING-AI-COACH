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
    var missing = 0;
    var independentWork = 0.0;
    var independentWorkSeconds = 0;
    final unverified = <String>[];

    for (final exercise in exercises) {
      final id = exercise['id'];
      final name = exercise['exercise_name']?.toString() ?? 'تدريب غير مسمى';
      if (id is! int || doses[id] == null) {
        missing++;
        continue;
      }
      final dose = doses[id]!;
      if (dose['dose_intensity_source']?.toString() !=
          'coach_library_recommendation') {
        inherited++;
        unverified.add(name);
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
        unverified.add(name);
        continue;
      }
      independent++;
      independentWork += intensity * work;
      independentWorkSeconds += work;
    }

    final weightedIntensity = independentWorkSeconds == 0
        ? null
        : independentWork / independentWorkSeconds;
    final derivedIntensity = weightedIntensity == null
        ? null
        : _bandForPercent(weightedIntensity);
    final total = exercises.length;
    final allIndependent = total > 0 && missing == 0 && inherited == 0 &&
        independent == total;
    final status = total == 0
        ? 'لا توجد تدريبات رئيسية للتحليل'
        : missing > 0
            ? 'غير مكتمل — توجد جرعات غير متاحة'
            : independent == 0
                ? 'غير قابل للتحقق المستقل — شدات التدريبات موروثة من هدف الوحدة أو غير محددة'
                : !allIndependent
                    ? 'تحقق جزئي — لم تُسجل شدة مستقلة لكل تدريبات الوحدة'
                    : derivedIntensity == null
                        ? 'غير قابل للتصنيف — المتوسط لا يقع داخل نطاق شدة محدد'
                        : target != null && derivedIntensity == target
                            ? 'متوافق تصنيفيًا وفق المتوسط الموزون للشدات المستقلة'
                            : 'يحتاج مراجعة — شدة الوحدة المستنتجة تختلف عن المستهدف';

    final reasons = <String>[];
    if (independent > 0) {
      reasons.add('تدريبات ذات شدة مستقلة مسجلة: $independent من $total.');
      reasons.add('المتوسط الموزون بزمن العمل: ${weightedIntensity!.toStringAsFixed(1)}%؛ الشدة التصنيفية المستنتجة: ${derivedIntensity ?? 'غير قابلة للتصنيف'}.');
    }
    if (inherited > 0) {
      reasons.add('تدريبات استخدمت هدف شدة الوحدة بدل شدة مستقلة: $inherited؛ لا تدخل في إثبات شدة الوحدة.');
    }
    if (missing > 0) {
      reasons.add('توجد $missing جرعة غير متاحة؛ يلزم استكمالها قبل الاعتماد.');
    }
    if (allIndependent && derivedIntensity != null && target != null &&
        derivedIntensity == target) {
      reasons.add('يتوافق التصنيف المستنتج من متوسط شدات التدريبات المستقلة مع الشدة المستهدفة.');
    } else {
      reasons.add('لا يُعلن التوافق المستقل إلا بعد تسجيل شدات التدريبات بصورة مستقلة ومراجعة المدرب لها.');
    }
    reasons.add('المتوسط التصنيفي مؤشر تخطيطي وصفي، وليس قياسًا فسيولوجيًا مباشرًا لشدة الوحدة.');

    return <String, Object?>{
      'target_intensity': targetIntensity,
      'derived_unit_intensity': derivedIntensity,
      'weighted_independent_intensity_percent': weightedIntensity,
      'total_exercises': total,
      'independent_intensity_exercises': independent,
      'inherited_intensity_exercises': inherited,
      'matched_exercises': independent,
      'mismatched_exercises': allIndependent &&
              derivedIntensity != null && target != null &&
              derivedIntensity != target
          ? 1
          : 0,
      'missing_doses': missing,
      'status': status,
      'reasons': reasons,
      'requires_coach_review': !allIndependent ||
          derivedIntensity == null || target == null ||
          derivedIntensity != target,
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
        'الشدة المستهدفة: ${result['target_intensity']}. '
        'الجرعات المطابقة تصنيفيًا: ${result['matched_exercises']} من ${result['total_exercises']}؛ '
        'المختلفة: ${result['mismatched_exercises']}؛ غير المتاحة: ${result['missing_doses']}. '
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

  static String? _classifyDose(String value) {
    if (value.contains('أقل من الأقصى')) return 'أقل من الأقصى';
    if (value.contains('أقصى') && !value.contains('غير معتمد')) return 'أقصى';
    if (value.contains('غير معتمد')) return 'غير معتمد';
    if (value.contains('متوسط')) return 'متوسط';
    if (value.contains('خفيف')) return 'خفيف';
    if (value.contains('راحة إيجابية')) return 'راحة إيجابية';
    return null;
  }
}
