import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/data/strength_exercise_seed.dart';

void main() {
  test('strength exercise seed contains 20 complete, structured entries', () {
    expect(strengthExerciseSeed, hasLength(20));
    const required = <String>{
      'name', 'description', 'steps', 'targets', 'situation', 'focus',
      'errors', 'progression', 'regression', 'contra', 'equipment',
      'dosage', 'safety', 'age',
    };
    for (final exercise in strengthExerciseSeed) {
      expect(exercise.keys.toSet().containsAll(required), isTrue,
          reason: 'Missing structured fields for ${exercise['name']}');
      for (final key in required) {
        expect(exercise[key]?.toString().trim().isNotEmpty, isTrue,
            reason: 'Empty $key for ${exercise['name']}');
      }
    }
    expect(strengthExerciseSeed.map((e) => e['name']).toSet(), hasLength(20));
  });

  test('user-provided drills are not represented as published evidence', () {
    expect(strengthExerciseSeedSource, contains('مقدمة من المستخدم'));
    expect(strengthExerciseSeedSource, contains('لا تمثل مرجعًا علميًا منشورًا'));
  });
}
