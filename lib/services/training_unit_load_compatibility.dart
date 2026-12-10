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
    var matched = 0;
    var mismatched = 0;
    var missing = 0;
    final mismatches = <String>[];

    for (final exercise in exercises) {
      final id = exercise['id'];
      final name = exercise['exercise_name']?.toString() ?? 'تدريب غير مسمى';
      if (id is! int || doses[id] == null) {
        missing++;
        continue;
      }
      final observed = _classifyDose(doses[id]!['intensity']?.toString() ?? '');
      if (target != null && observed == target) {
        matched++;
      } else {
        mismatched++;
        mismatches.add('$name: المستهدف $targetIntensity، والمقترح ${doses[id]!['intensity'] ?? 'غير محدد'}');
      }
    }

    final total = exercises.length;
    final status = total == 0
        ? 'لا توجد تدريبات رئيسية للتحليل'
        : missing > 0
            ? 'غير مكتمل — توجد جرعات غير متاحة'
            : mismatched > 0
                ? 'يحتاج مراجعة — اختلاف تصنيفي'
                : 'متوافق تصنيفيًا مع الشدة المستهدفة';

    final reasons = <String>[];
    if (missing > 0) {
      reasons.add('تعذر توليد جرعة لـ $missing تدريب/تدريبات؛ راجع توزيع الزمن أو مكتبة التدريبات.');
    }
    if (mismatched > 0) {
      reasons.addAll(mismatches.take(3));
      if (mismatches.length > 3) reasons.add('وتوجد اختلافات أخرى (${mismatches.length - 3}).');
      reasons.add('راجع أهلية المصارعين والفروق الفردية أو غيّر الشدة المستهدفة/الجرعة يدويًا قبل الاعتماد.');
    }
    if (total > 0 && missing == 0 && mismatched == 0) {
      reasons.add('تصنيف شدة كل جرعة مولدة يطابق تصنيف شدة الوحدة.');
    }
    reasons.add('هذه مراجعة تصنيفية للاتساق فقط، وليست قياسًا فسيولوجيًا لشدة الوحدة أو إثباتًا لصحة الجرعات.');

    return <String, Object?>{
      'target_intensity': targetIntensity,
      'total_exercises': total,
      'matched_exercises': matched,
      'mismatched_exercises': mismatched,
      'missing_doses': missing,
      'status': status,
      'reasons': reasons,
      'requires_coach_review': total == 0 || missing > 0 || mismatched > 0,
    };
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
