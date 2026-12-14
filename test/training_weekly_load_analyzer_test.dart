import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_weekly_load_analyzer.dart';

void main() {
  group('TrainingWeeklyLoadAnalyzer', () {
    test('aggregates planned wave and independent exercise intensity records', () {
      final result = TrainingWeeklyLoadAnalyzer.analyze(units: [
        {
          'intensity': 'متوسط',
          'profile': {
            'independent_intensity_exercises': 2,
            'independent_intensity_distribution': {'متوسط': 2},
            'inherited_intensity_exercises': 0,
            'eligibility_adjusted_intensity_exercises': 0,
            'unclassified_intensity_exercises': 0,
            'non_comparable_intensity_exercises': 1,
          },
          'compatibility': {'mismatched_exercises': 0, 'missing_doses': 0},
        },
        {
          'intensity': 'أقل من الأقصى',
          'profile': {
            'independent_intensity_exercises': 1,
            'independent_intensity_distribution': {'أقل من الأقصى': 1},
            'inherited_intensity_exercises': 1,
            'eligibility_adjusted_intensity_exercises': 0,
            'unclassified_intensity_exercises': 0,
            'non_comparable_intensity_exercises': 0,
          },
          'compatibility': {'mismatched_exercises': 1, 'missing_doses': 0},
        },
        {
          'intensity': 'راحة إيجابية',
          'profile': {
            'independent_intensity_exercises': 0,
            'independent_intensity_distribution': {},
            'inherited_intensity_exercises': 0,
            'eligibility_adjusted_intensity_exercises': 0,
            'unclassified_intensity_exercises': 1,
            'non_comparable_intensity_exercises': 0,
          },
          'compatibility': {'mismatched_exercises': 0, 'missing_doses': 1},
        },
      ]);

      expect(result['units'], 3);
      expect(result['independent_intensity_exercises'], 3);
      expect(result['inherited_intensity_exercises'], 1);
      expect(result['mismatched_exercises'], 1);
      expect(result['missing_doses'], 1);
      expect((result['planned_intensity_distribution'] as Map)['متوسط'], 1);
      expect((result['recorded_exercise_intensity_distribution'] as Map)['أقل من الأقصى'], 1);
      expect(result['units_with_independent_data'], 2);
    });

    test('warns about consecutive high units and units without independent evidence', () {
      final result = TrainingWeeklyLoadAnalyzer.analyze(units: [
        {'intensity': 'أقل من الأقصى', 'profile': {}, 'compatibility': {}},
        {'intensity': 'أقصى', 'profile': {}, 'compatibility': {}},
      ]);

      final warnings = (result['warnings'] as List).join(' ');
      expect(warnings, contains('متتاليتان'));
      expect(warnings, contains('لا توجد بيانات شدة مستقلة'));
    });

    test('does not claim a physiological weekly load', () {
      final result = TrainingWeeklyLoadAnalyzer.analyze(units: []);
      expect(result['basis'], contains('not physiological load'));
      expect(TrainingWeeklyLoadAnalyzer.format(result), contains('ليس حسابًا للحمل الفسيولوجي'));
    });
  });
}
