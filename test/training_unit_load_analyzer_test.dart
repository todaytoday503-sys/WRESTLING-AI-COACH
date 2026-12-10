import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_unit_load_analyzer.dart';

void main() {
  group('TrainingUnitLoadAnalyzer', () {
    test('aggregates work, inter-set rest, density and weighted intensity', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [{'id': 1}, {'id': 2}],
        doses: const {
          1: {
            'sets': 3,
            'work_seconds': 40,
            'rest_between_sets_seconds': 20,
            'intensity': 'أقل من الأقصى مقترح (75–90%)',
          },
          2: {
            'sets': 2,
            'work_seconds': 30,
            'rest_between_sets_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
          },
        },
      );
      expect(result['active_work_seconds'], 180);
      expect(result['rest_seconds'], 70);
      expect(result['main_elapsed_seconds'], 250);
      expect((result['density_percent'] as num).toStringAsFixed(1), '72.0');
      expect((result['weighted_exercise_intensity_percent'] as num).toStringAsFixed(1), '75.8');
      expect(result['analyzed_exercises'], 2);
    });

    test('does not fabricate a profile when no valid doses exist', () {
      final result = TrainingUnitLoadAnalyzer.analyze(
        exercises: const [{'id': 9}],
        doses: const {},
      );
      expect(result['active_work_seconds'], 0);
      expect(result['density_percent'], isNull);
      expect(result['weighted_exercise_intensity_percent'], isNull);
    });
  });
}
