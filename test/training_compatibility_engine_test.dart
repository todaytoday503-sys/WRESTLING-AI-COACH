import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_compatibility_engine.dart';

void main() {
  group('TrainingCompatibilityEngine', () {
    test('flags a unit whose section times do not equal its duration', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {
            'id': 1, 'session_date': '2026-12-01',
            'duration_minutes': 90, 'warmup_minutes': 10,
            'main_minutes': 70, 'cooldown_minutes': 5,
          },
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.issues.any((item) => item.title == 'عدم توافق زمن الوحدة'), isTrue);
    });

    test('recognizes the same library drill repeated in different units', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
          {'id': 2, 'session_date': '2026-12-03', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
          2: [
            {'id': 202, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
        },
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.warnings.any((item) => item.title == 'تكرار التدريب عبر الوحدات'), isTrue);
    });

    test('flags an individual assignment if its objective is no longer recorded', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
        },
        assignmentsByExercise: {
          101: [
            {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'القوة القصوى'},
          ],
        },
        individualObjectives: const [
          {'athlete_id': 5, 'capacity_name': 'التحمل الخاص'},
        ],
      );
      expect(report.issues.any((item) => item.title == 'تخصيص فردي يحتاج إلى تصحيح'), isTrue);
    });
  });
}
