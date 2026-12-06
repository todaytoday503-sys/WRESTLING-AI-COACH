import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_intensity_pattern.dart';

void main() {
  group('TrainingIntensityPattern', () {
    List<String> generate(String pattern, int total, {
      String phase = 'الإعداد العام',
      String low = 'متوسط',
      String high = 'أقصى',
      bool allowMaximum = true,
      int seed = 41,
    }) => List<String>.generate(total, (index) =>
      TrainingIntensityPattern.intensityFor(
        pattern: pattern,
        higherIntensity: high,
        lowerIntensity: low,
        unitIndex: index,
        totalUnits: total,
        seed: seed,
        phase: phase,
        allowMaximum: allowMaximum,
      ));

    int countHigher(List<String> values) =>
      values.where((value) => value == 'عالي' || value == 'أقصى').length;

    test('maintains 1:1 counts across the whole program', () {
      final values = generate('1:1', 12);
      expect(countHigher(values), 6);
      expect(values.where((value) => value == 'متوسط').length, 6);
    });

    test('maintains 1:2 lower:higher ratio over full program', () {
      final values = generate('1:2', 12);
      expect(countHigher(values), 8);
      expect(values.where((value) => value == 'متوسط').length, 4);
    });

    test('maintains 1:3 lower:higher ratio over full program', () {
      final values = generate('1:3', 12);
      expect(countHigher(values), 9);
      expect(values.where((value) => value == 'متوسط').length, 3);
    });

    test('maintains 2:1 lower:higher ratio over full program', () {
      final values = generate('2:1', 12);
      expect(countHigher(values), 4);
      expect(values.where((value) => value == 'متوسط').length, 8);
    });

    test('non-divisible totals use the nearest possible whole-unit ratio', () {
      final values = generate('2:1', 10);
      expect(countHigher(values), 3);
      expect(values.where((value) => value == 'متوسط').length, 7);
    });

    test('unit ordering is not locked to a repeating cycle', () {
      final first = generate('1:2', 12, seed: 41);
      final second = generate('1:2', 12, seed: 97);
      expect(first, isNot(equals(second)));
      expect(countHigher(first), 8);
      expect(countHigher(second), 8);
    });

    test('low intensity is never used outside transition phase', () {
      expect(generate('1:1', 8, low: 'منخفض'), isNot(contains('منخفض')));
    });

    test('transition phase can vary the lower band between moderate and low', () {
      final values = generate('1:1', 12,
        phase: 'المرحلة الانتقالية', low: 'متوسط');
      expect(values, contains('متوسط'));
      expect(values, contains('منخفض'));
    });

    test('maximum intensity is suppressed when not allowed', () {
      expect(generate('1:1', 8, allowMaximum: false), isNot(contains('أقصى')));
    });
  });
}
