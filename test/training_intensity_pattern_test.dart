import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_intensity_pattern.dart';

void main() {
  group('TrainingIntensityPattern', () {
    String at(String pattern, int index, {
      String phase = 'الإعداد العام',
      String low = 'متوسط',
      String high = 'أقصى',
    }) => TrainingIntensityPattern.intensityFor(
      pattern: pattern,
      higherIntensity: high,
      lowerIntensity: low,
      unitIndex: index,
      phase: phase,
    );

    test('1:1 starts with one lower then one higher unit', () {
      expect(List.generate(4, (i) => at('1:1', i)),
          ['متوسط', 'أقصى', 'متوسط', 'أقصى']);
    });

    test('1:2 starts with one lower then two higher units', () {
      expect(List.generate(6, (i) => at('1:2', i)),
          ['متوسط', 'أقصى', 'أقصى', 'متوسط', 'أقصى', 'أقصى']);
    });

    test('1:3 starts with one lower then three higher units', () {
      expect(List.generate(8, (i) => at('1:3', i)),
          ['متوسط', 'أقصى', 'أقصى', 'أقصى', 'متوسط', 'أقصى', 'أقصى', 'أقصى']);
    });

    test('2:1 starts with two lower then one higher unit', () {
      expect(List.generate(6, (i) => at('2:1', i)),
          ['متوسط', 'متوسط', 'أقصى', 'متوسط', 'متوسط', 'أقصى']);
    });

    test('book terminology for below-maximum load is retained', () {
      expect(at('2:1', 2, high: 'أقل من الأقصى'), 'أقل من الأقصى');
    });

    test('light and active recovery remain distinct lower-load grades', () {
      expect(at('2:1', 0, low: 'خفيف'), 'خفيف');
      expect(at('2:1', 1, low: 'راحة إيجابية'), 'راحة إيجابية');
    });
  });
}
