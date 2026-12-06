import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_intensity_pattern.dart';

void main() {
  group('TrainingIntensityPattern', () {
    String at(String pattern, int index, {String phase = 'الإعداد العام', String low = 'متوسط'}) =>
        TrainingIntensityPattern.intensityFor(
          pattern: pattern,
          higherIntensity: 'أقصى',
          lowerIntensity: low,
          unitIndex: index,
          phase: phase,
        );

    test('1:1 alternates one higher and one lower unit', () {
      expect(List.generate(4, (i) => at('1:1', i)), ['أقصى', 'متوسط', 'أقصى', 'متوسط']);
    });

    test('1:2 places two higher units before one lower unit', () {
      expect(List.generate(6, (i) => at('1:2', i)), ['أقصى', 'أقصى', 'متوسط', 'أقصى', 'أقصى', 'متوسط']);
    });

    test('1:3 places three higher units before one lower unit', () {
      expect(List.generate(8, (i) => at('1:3', i)), ['أقصى', 'أقصى', 'أقصى', 'متوسط', 'أقصى', 'أقصى', 'أقصى', 'متوسط']);
    });

    test('2:1 places one higher unit before two lower units', () {
      expect(List.generate(6, (i) => at('2:1', i)), ['أقصى', 'متوسط', 'متوسط', 'أقصى', 'متوسط', 'متوسط']);
    });

    test('low intensity is converted to moderate outside transition phase', () {
      expect(at('1:1', 1, low: 'منخفض'), 'متوسط');
    });

    test('low intensity is allowed during transition phase', () {
      expect(at('1:1', 1, phase: 'المرحلة الانتقالية', low: 'منخفض'), 'منخفض');
    });

    test('coach may select high rather than maximum', () {
      final value = TrainingIntensityPattern.intensityFor(
        pattern: '1:1', higherIntensity: 'عالي', lowerIntensity: 'متوسط',
        unitIndex: 0, phase: 'الإعداد الخاص');
      expect(value, 'عالي');
    });
  });
}
