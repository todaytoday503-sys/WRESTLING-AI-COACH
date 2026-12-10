import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_unit_load_analyzer.dart';

void main() {
  group('TrainingUnitLoadAnalyzer', () {
    test('aggregates work, inter-set rest, density and categorical intensity distribution', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [
          {'id': 1, 'category': 'قدرات بدنية خاصة'},
          {'id': 2, 'category': 'قدرات بدنية عامة'},
        ],
        doses: const {
          1: {
            'sets': 3,
            'work_seconds': 40,
            'rest_between_sets_seconds': 20,
            'intensity': 'أقل من الأقصى مقترح (75–90%)',
            'dose_intensity_source': 'library_recorded_intensity',
          },
          2: {
            'sets': 2,
            'work_seconds': 30,
            'rest_between_sets_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'library_recorded_intensity',
          },
        },
      );
      expect(result['active_work_seconds'], 180);
      expect(result['rest_seconds'], 70);
      expect(result['main_elapsed_seconds'], 250);
      expect((result['density_percent'] as num).toStringAsFixed(1), '72.0');
      expect(result['analyzed_exercises'], 2);
      expect(result['independent_intensity_exercises'], 2);
      expect(result['inherited_intensity_exercises'], 0);
      expect(result['intensity_source_status'],
          'all_percentage_comparable_exercises_independently_specified');
      expect(result['independent_intensity_distribution'], {
        'أقصى': 0,
        'أقل من الأقصى': 1,
        'متوسط': 1,
        'خفيف': 0,
        'راحة إيجابية': 0,
      });
      expect(result.containsKey('weighted_exercise_intensity_percent'), false);
    });

    test('does not count unit-target fallback as independent exercise intensity', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [{'id': 1, 'category': 'قدرات بدنية خاصة'}],
        doses: const {
          1: {
            'sets': 2,
            'work_seconds': 30,
            'rest_between_sets_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'unit_target_fallback',
          },
        },
      );
      expect(result['independent_intensity_exercises'], 0);
      expect(result['inherited_intensity_exercises'], 1);
      final distribution = result['independent_intensity_distribution'] as Map<String, int>;
      expect(distribution['متوسط'], 0);
      expect(result['intensity_source_status'], 'no_independent_intensity_data');
    });

    test('tracks eligibility-adjusted intensity separately from unit fallback', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [{'id': 2, 'category': 'قدرات بدنية خاصة'}],
        doses: const {
          2: {
            'sets': 2,
            'work_seconds': 30,
            'intensity': 'أقل من الأقصى مقترح (75–90%)',
            'dose_intensity_source': 'eligibility_adjusted_library_intensity',
          },
        },
      );
      expect(result['independent_intensity_exercises'], 0);
      expect(result['inherited_intensity_exercises'], 0);
      expect(result['eligibility_adjusted_intensity_exercises'], 1);
    });

    test('does not fabricate a profile when no valid doses exist', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [{'id': 9, 'category': 'قدرات بدنية خاصة'}],
        doses: const {},
      );
      expect(result['active_work_seconds'], 0);
      expect(result['density_percent'], isNull);
      expect(result['independent_intensity_exercises'], 0);
      expect(result['intensity_source_status'], 'no_independent_intensity_data');
    });
  });
}
