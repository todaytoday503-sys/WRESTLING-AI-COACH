import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/demo_measurement_comparison.dart';

void main() {
  group('DemoMeasurementComparison', () {
    test('reports raw difference without claiming improvement', () {
      final result = DemoMeasurementComparison.compare(
        testName: 'الوثب العريض',
        baseline: 150,
        followUp: 154,
        unit: 'سم',
        lowerIsBetter: false,
      );
      expect(result['difference'], 4.0);
      expect(result['interpretation'], contains('لا تثبت التحسن'));
    });

    test('handles a lower follow-up value without inferring adaptation', () {
      final result = DemoMeasurementComparison.compare(
        testName: 'عدو 10 أمتار',
        baseline: 2.5,
        followUp: 2.4,
        unit: 'ثانية',
        lowerIsBetter: true,
      );
      expect(result['difference'], closeTo(-0.1, 0.0001));
      expect(result['lower_is_better'], isTrue);
      expect(result['percent_change'], closeTo(-4.0, 0.0001));
      expect(result['numeric_direction'], contains('موافق لاتجاه الأفضل'));
      expect(result['interpretation'], contains('افتراضية فقط'));
    });

    test('safely parses direction metadata', () {
      expect(DemoMeasurementComparison.lowerIsBetterFromJson(
        '{"lower_is_better":true}'), isTrue);
      expect(DemoMeasurementComparison.lowerIsBetterFromJson('invalid'), isFalse);
    });
  });
}
