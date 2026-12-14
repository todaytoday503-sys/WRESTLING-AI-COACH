import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/exercise_execution_task_classifier.dart';
import '../lib/data/wrestling_exercise_seed.dart';

void main() {
  group('ExerciseExecutionTaskClassifier', () {
    test('warm-up and cool-down drills are excluded from technical/tactical execution records', () {
    expect(
      ExerciseExecutionTaskClassifier.classify({
        'category': 'مهارات فنية',
        'section': 'الإحماء',
      }),
      isNull,
    );
    expect(
      ExerciseExecutionTaskClassifier.classify({
        'category': 'مهارات فنية',
        'section': 'التهدئة',
      }),
      isNull,
    );
    expect(
      ExerciseExecutionTaskClassifier.classify({
        'category': 'مهارات فنية',
        'section': 'الجزء الرئيسي',
      }),
      'technical_skill',
    );
  });

  test('routes reviewed functional technical tasks to technical execution', () {
      for (final key in [
        'WAC-EX-081', 'WAC-EX-082', 'WAC-EX-083', 'WAC-EX-088',
        'WAC-EX-089', 'WAC-EX-091', 'WAC-EX-092', 'WAC-EX-093',
        'WAC-EX-095', 'WAC-EX-103', 'WAC-EX-104', 'WAC-EX-105',
        'WAC-EX-106', 'WAC-EX-108', 'WAC-EX-109', 'WAC-EX-110',
        'WAC-EX-111', 'WAC-EX-112', 'WAC-EX-115', 'WAC-EX-116',
        'WAC-EX-117', 'WAC-EX-118', 'WAC-EX-119', 'WAC-EX-120',
      ]) {
        expect(
          ExerciseExecutionTaskClassifier.classify({
            'catalog_key': key,
            'category': 'تدريبات وظيفية',
          }),
          'technical_skill',
          reason: key,
        );
      }
    });

    test('routes cue, opponent-response and transition tasks to tactical execution', () {
      for (final key in [
        'WAC-EX-084', 'WAC-EX-085', 'WAC-EX-087', 'WAC-EX-090',
        'WAC-EX-096', 'WAC-EX-097', 'WAC-EX-098', 'WAC-EX-107',
        'WAC-EX-113', 'WAC-EX-114', 'WAC-EX-121',
      ]) {
        expect(
          ExerciseExecutionTaskClassifier.classify({
            'catalog_key': key,
            'category': 'تدريبات وظيفية',
          }),
          'tactical_scenario',
          reason: key,
        );
      }
    });

    test('does not route conditioning-only functional tasks into technical records', () {
      for (final key in [
        'WAC-EX-086', 'WAC-EX-094', 'WAC-EX-099',
        'WAC-EX-100', 'WAC-EX-101', 'WAC-EX-102',
      ]) {
        expect(
          ExerciseExecutionTaskClassifier.classify({
            'catalog_key': key,
            'category': 'تدريبات وظيفية',
          }),
          isNull,
          reason: key,
        );
      }
    });

    test('keeps constrained bouts tactical and only explicit open bouts live', () {
      expect(
        ExerciseExecutionTaskClassifier.classify({
          'catalog_key': 'WAC-EX-194',
          'category': 'تدريبات تكتيكية',
          'exercise_name': 'منازلة من مسكة متعادلة',
        }),
        'tactical_scenario',
      );
      expect(
        ExerciseExecutionTaskClassifier.classify({
          'catalog_key': 'WAC-EX-242',
          'category': 'تدريبات تكتيكية',
          'exercise_name': 'منازلة Pummel قصيرة إلى نقطة في الوقوف',
        }),
        'live_wrestling',
      );
      expect(
        ExerciseExecutionTaskClassifier.classify({
          'catalog_key': 'WAC-EX-999',
          'category': 'تدريبات تكتيكية',
          'exercise_name': 'منازلة مفتوحة',
        }),
        'live_wrestling',
      );
    });

    test('retains category routing for existing technical-skill records', () {
      expect(
        ExerciseExecutionTaskClassifier.classify({
          'catalog_key': 'WAC-EX-126',
          'category': 'مهارات فنية',
        }),
        'technical_skill',
      );
    });
  });
  test('routes the ten additive Greco curriculum tasks by their actual task structure', () {
    for (final key in [
      'WAC-EX-233', 'WAC-EX-234', 'WAC-EX-235', 'WAC-EX-236',
      'WAC-EX-237', 'WAC-EX-238', 'WAC-EX-239', 'WAC-EX-240',
      'WAC-EX-241',
    ]) {
      expect(
        ExerciseExecutionTaskClassifier.classify({
          'catalog_key': key,
          'category': 'مهارات فنية',
          'section': 'الجزء الرئيسي',
        }),
        'technical_skill',
        reason: key,
      );
    }
    expect(
      ExerciseExecutionTaskClassifier.classify({
        'catalog_key': 'WAC-EX-242',
        'category': 'تدريبات تكتيكية',
        'section': 'الجزء الرئيسي',
      }),
      'live_wrestling',
    );
  });

  test('current phase-three catalog coverage remains explicit and non-numeric', () {
    final phaseThree = WrestlingExerciseSeed.entries.where((exercise) =>
      const {'مهارات فنية', 'تدريبات تكتيكية', 'تدريبات وظيفية'}
          .contains(exercise['category'])).toList();
    final technical = phaseThree.where((e) => e['category'] == 'مهارات فنية').toList();
    final tactical = phaseThree.where((e) => e['category'] == 'تدريبات تكتيكية').toList();
    final functional = phaseThree.where((e) => e['category'] == 'تدريبات وظيفية').toList();

    expect(WrestlingExerciseSeed.catalogVersion, 4);
    expect(WrestlingExerciseSeed.entries.length, 242);
    expect(phaseThree.length, 142);
    expect(technical.length, 75);
    expect(tactical.length, 26);
    expect(functional.length, 41);
    expect(technical.every((e) => ExerciseExecutionTaskClassifier.classify(e) == 'technical_skill'), isTrue);
    expect(tactical.every((e) => ExerciseExecutionTaskClassifier.classify(e) != null), isTrue);
    expect(functional.where((e) => ExerciseExecutionTaskClassifier.classify(e) != null).length, 35);
    expect(functional.where((e) => ExerciseExecutionTaskClassifier.classify(e) == null).length, 6);
    expect(phaseThree.every((e) =>
      e['recommended_sets'] == null &&
      e['recommended_reps'] == null &&
      e['recommended_work_seconds'] == null &&
      e['recommended_rest_seconds'] == null &&
      e['recommended_intensity'] == null), isTrue);
  });

}
