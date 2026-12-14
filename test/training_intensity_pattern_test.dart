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

    test('guided mode offers a separated two-high-session pattern when schedule permits', () {
      expect(
        TrainingIntensityPattern.weekPattern(
          mode: 'موجّه',
          higherIntensity: 'أقل من الأقصى',
          lowerIntensity: 'متوسط',
          sessionsPerWeek: 5,
          phase: 'الإعداد الخاص',
          guidedPattern: 'مرتفعان منفصلان',
        ),
        ['متوسط', 'أقل من الأقصى', 'متوسط', 'أقل من الأقصى', 'راحة إيجابية'],
      );
    });

    test('manual mode preserves coach choices separately for each week', () {
      final result = TrainingIntensityPattern.weekPattern(
        mode: 'يدوي',
        higherIntensity: 'أقل من الأقصى',
        lowerIntensity: 'متوسط',
        sessionsPerWeek: 3,
        phase: 'الإعداد العام',
        weekNumber: 2,
        manualIntensities: const {'2-0': 'خفيف', '2-1': 'أقصى'},
      );
      expect(result, ['خفيف', 'أقصى', 'راحة إيجابية']);
    });

    test('automatic mode remains the default-equivalent baseline', () {
      final automatic = TrainingIntensityPattern.weekPattern(
        mode: 'تلقائي ذكي',
        higherIntensity: 'أقل من الأقصى',
        lowerIntensity: 'متوسط',
        sessionsPerWeek: 3,
        phase: 'الإعداد العام',
      );
      expect(automatic, week(3));
    });

    test('guided 1:1 ratio creates equal lower and higher sessions', () {
      expect(TrainingIntensityPattern.weekPattern(
        mode: 'موجّه', higherIntensity: 'أقل من الأقصى',
        lowerIntensity: 'متوسط', sessionsPerWeek: 4,
        phase: 'الإعداد الخاص', guidedPattern: '1:1',
      ), ['متوسط', 'أقل من الأقصى', 'متوسط', 'أقل من الأقصى']);
    });

    test('guided 1:2 ratio preserves one lower to two higher sessions', () {
      expect(TrainingIntensityPattern.weekPattern(
        mode: 'موجّه', higherIntensity: 'أقل من الأقصى',
        lowerIntensity: 'متوسط', sessionsPerWeek: 3,
        phase: 'الإعداد الخاص', guidedPattern: '1:2',
      ), ['متوسط', 'أقل من الأقصى', 'أقل من الأقصى']);
    });

    test('guided 1:3 ratio preserves one lower to three higher sessions', () {
      expect(TrainingIntensityPattern.weekPattern(
        mode: 'موجّه', higherIntensity: 'أقصى',
        lowerIntensity: 'متوسط', sessionsPerWeek: 4,
        phase: 'الإعداد الخاص', guidedPattern: '1:3',
      ), ['متوسط', 'أقصى', 'أقصى', 'أقصى']);
    });

    test('guided 2:1 ratio preserves two lower to one higher session', () {
      expect(TrainingIntensityPattern.weekPattern(
        mode: 'موجّه', higherIntensity: 'أقل من الأقصى',
        lowerIntensity: 'خفيف', sessionsPerWeek: 3,
        phase: 'الإعداد الخاص', guidedPattern: '2:1',
      ), ['خفيف', 'خفيف', 'أقل من الأقصى']);
    });

    test('transition phase suppresses guided high-load ratios', () {
      final result = TrainingIntensityPattern.weekPattern(
        mode: 'موجّه', higherIntensity: 'أقصى',
        lowerIntensity: 'متوسط', sessionsPerWeek: 4,
        phase: 'المرحلة الانتقالية', guidedPattern: '1:3',
      );
      expect(result, ['خفيف', 'متوسط', 'متوسط', 'راحة إيجابية']);
      expect(result, isNot(contains('أقصى')));
    });

    test('manual pattern warnings identify consecutive high-load units', () {
      final warnings = TrainingIntensityPattern.validateWeek(
        ['أقل من الأقصى', 'أقصى', 'راحة إيجابية'],
      );
      expect(warnings, isNotEmpty);
      expect(warnings.first, contains('متتاليتان'));
    });
  });
}
