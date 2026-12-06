import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_intensity_pattern.dart';

void main() {
  group('TrainingIntensityPattern', () {
    String at(String pattern, int index, {
      String phase = 'الإعداد العام',
      String low = 'متوسط',
      String high = 'أقصى',
      bool allowMaximum = true,
    }) => TrainingIntensityPattern.intensityFor(
      pattern: pattern,
      higherIntensity: high,
      lowerIntensity: low,
      unitIndex: index,
      phase: phase,
      allowMaximum: allowMaximum,
    );

    test('1:1 alternates maximum/high and keeps lower band moderate', () {
      expect(List.generate(4, (i) => at('1:1', i)),
          ['أقصى', 'متوسط', 'عالي', 'متوسط']);
    });

    test('1:2 alternates higher units across cycles', () {
      expect(List.generate(6, (i) => at('1:2', i)),
          ['أقصى', 'عالي', 'متوسط', 'أقصى', 'عالي', 'متوسط']);
    });

    test('1:3 alternates maximum/high within the three higher units', () {
      expect(List.generate(8, (i) => at('1:3', i)),
          ['أقصى', 'عالي', 'أقصى', 'متوسط', 'عالي', 'أقصى', 'عالي', 'متوسط']);
    });

    test('2:1 alternates one higher unit and the two lower units', () {
      expect(List.generate(6, (i) => at(
        '2:1', i, phase: 'المرحلة الانتقالية', low: 'متوسط')),
          ['أقصى', 'متوسط', 'منخفض', 'عالي', 'متوسط', 'منخفض']);
    });

    test('low intensity is never used outside transition phase', () {
      expect(at('1:1', 1, low: 'منخفض'), 'متوسط');
    });

    test('transition phase alternates moderate and low', () {
      expect(List.generate(4, (i) => at('1:1', i,
          phase: 'المرحلة الانتقالية', low: 'متوسط')),
          ['أقصى', 'متوسط', 'عالي', 'منخفض']);
    });

    test('maximum is suppressed for age groups not allowed to use it', () {
      expect(List.generate(4, (i) => at('1:1', i, allowMaximum: false)),
          ['عالي', 'متوسط', 'عالي', 'متوسط']);
    });

    test('coach selection determines which band member appears first', () {
      expect(at('1:1', 0, high: 'عالي'), 'عالي');
      expect(at('1:1', 2, high: 'عالي'), 'أقصى');
    });
  });
}
