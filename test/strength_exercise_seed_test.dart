import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/data/strength_exercise_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_exercise_batch_one_seed.dart';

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

  test('first wrestler batch contains 100 structured entries from the supplied file', () {
    expect(wrestlingExerciseBatchOneSeed, hasLength(100));
    expect(wrestlingExerciseBatchOneSeed.map((e) => e['name']).toSet(), hasLength(100));
    for (final exercise in wrestlingExerciseBatchOneSeed) {
      expect(exercise['description']?.toString().trim().isNotEmpty, isTrue);
      expect(exercise['steps']?.toString().trim().isNotEmpty, isTrue);
      expect(exercise['equipment']?.toString().trim().isNotEmpty, isTrue);
      expect(exercise['dosage']?.toString().trim().isNotEmpty, isTrue);
      expect(exercise['source_title'], wrestlingExerciseBatchOneSource);
      expect(exercise['coach_notes']?.toString(), contains('مبتدئ'));
      expect(exercise['coach_notes']?.toString(), contains('متقدم'));
      expect(exercise['review_status'], isNull);
    }
  });
}
