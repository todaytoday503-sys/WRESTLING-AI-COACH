import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_intensity_pattern.dart';

void main() {
  group('TrainingIntensityPattern', () {
    List<String> week(int sessions, {
      String phase = 'الإعداد العام',
      String low = 'متوسط',
      String high = 'أقل من الأقصى',
    }) => List.generate(sessions, (i) => TrainingIntensityPattern.intensityFor(
      higherIntensity: high,
      lowerIntensity: low,
      unitIndex: i,
      sessionsPerWeek: sessions,
      phase: phase,
    ));

    test('three-session week undulates and ends with active recovery', () {
      expect(week(3), ['متوسط', 'أقل من الأقصى', 'راحة إيجابية']);
    });

    test('four-session week never places high loads consecutively', () {
      final result = week(4);
      expect(result, ['متوسط', 'أقل من الأقصى', 'متوسط', 'راحة إيجابية']);
      for (var i = 1; i < result.length; i++) {
        expect(result[i - 1] == 'أقل من الأقصى' && result[i] == 'أقل من الأقصى', isFalse);
      }
    });

    test('general preparation uses one high session in a five-session week', () {
      expect(week(5), ['متوسط', 'أقل من الأقصى', 'متوسط', 'متوسط', 'راحة إيجابية']);
    });

    test('special preparation may use two separated high sessions then recovery', () {
      expect(week(5, phase: 'الإعداد الخاص'),
          ['متوسط', 'أقل من الأقصى', 'متوسط', 'أقل من الأقصى', 'راحة إيجابية']);
    });

    test('transitional phase avoids high-load sessions', () {
      expect(week(4, phase: 'المرحلة الانتقالية'),
          ['خفيف', 'متوسط', 'متوسط', 'راحة إيجابية']);
    });

    test('selected maximum remains maximum only at high-load positions', () {
      expect(week(5, phase: 'الإعداد الخاص', high: 'أقصى'),
          ['متوسط', 'أقصى', 'متوسط', 'أقصى', 'راحة إيجابية']);
    });

    test('short weekly schedules do not force high or maximum load', () {
      expect(week(1), ['متوسط']);
      expect(week(2), ['متوسط', 'راحة إيجابية']);
      expect(week(2, high: 'أقصى'), ['متوسط', 'راحة إيجابية']);
    });

    test('light and positive recovery remain distinct', () {
      expect(week(6, low: 'خفيف')[4], 'خفيف');
      expect(week(6)[5], 'راحة إيجابية');
    });
  });
}
