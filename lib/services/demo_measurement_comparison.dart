import 'dart:convert';

/// Compares entered demo re-measurement values without interpreting them as
/// normative scores or proof of training adaptation.
class DemoMeasurementComparison {
  static Map<String, Object?> compare({
    required String testName,
    required double baseline,
    required double followUp,
    required String unit,
    required bool lowerIsBetter,
  }) {
    final difference = followUp - baseline;
    final direction = difference == 0
        ? 'لا يوجد اختلاف رقمي'
        : difference > 0
            ? 'القيمة اللاحقة أعلى'
            : 'القيمة اللاحقة أقل';
    return {
      'test_name': testName,
      'baseline': baseline,
      'follow_up': followUp,
      'difference': difference,
      'unit': unit,
      'direction': direction,
      'lower_is_better': lowerIsBetter,
      'interpretation':
          'مقارنة رقمية افتراضية فقط؛ لا تثبت التحسن أو التكيف التدريبي ولا تقارن بمعايير عمرية.',
    };
  }

  static bool lowerIsBetterFromJson(Object? rawValues) {
    if (rawValues == null) return false;
    try {
      final decoded = jsonDecode(rawValues.toString());
      return decoded is Map && decoded['lower_is_better'] == true;
    } catch (_) {
      return false;
    }
  }
}
