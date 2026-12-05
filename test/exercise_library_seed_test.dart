import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/data/exercise_library_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_research_exercise_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_research_exercise_batch_two_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_research_exercise_batch_three_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_research_exercise_batch_four_seed.dart';
import 'package:wrestling_ai_coach/data/wrestling_research_reference_seed.dart';

void main() {
  final expectedCount = 120 + wrestlingResearchExerciseSeed.length + wrestlingResearchExerciseBatchTwo.length + wrestlingResearchExerciseBatchThree.length + wrestlingResearchExerciseBatchFour.length;

  test('all built-in exercises are exposed through one unified library seed', () {
    expect(wrestlingResearchExerciseSeed, hasLength(36));
    expect(wrestlingResearchExerciseBatchTwo, hasLength(16));
    expect(wrestlingResearchExerciseBatchThree, hasLength(20));
    expect(wrestlingResearchExerciseBatchFour, hasLength(6));
    expect(exerciseLibrarySeed, hasLength(expectedCount));
    expect(exerciseLibrarySeed.where((e) => e['name'] != null), hasLength(expectedCount));
    expect(exerciseLibrarySeed, isA<List<Map<String, Object?>>>());
  });

  test('research batch entries carry provenance, coaching context and safety notes', () {
    for (final entry in [...wrestlingResearchExerciseSeed, ...wrestlingResearchExerciseBatchTwo, ...wrestlingResearchExerciseBatchThree, ...wrestlingResearchExerciseBatchFour]) {
      expect(entry['name'], isA<String>());
      expect(entry['description'], isA<String>());
      expect(entry['steps'], isA<String>());
      expect(entry['targets'], isA<String>());
      expect(entry['dosage'], isA<String>());
      expect(entry['safety'], isA<String>());
      expect(entry['source_title'], isA<String>());
      expect(entry['source_author'], isA<String>());
      expect(entry['source_year'], isA<int>());
      expect(entry['source_url'], startsWith('https://'));
      expect(entry['coach_notes'].toString().trim(), isNotEmpty);
    }
  });

  test('all reviewed literature references are seeded with unique identifiers', () {
    expect(wrestlingResearchReferenceSeed, hasLength(53));
    final dois = wrestlingResearchReferenceSeed.map((e) => e['doi']).whereType<String>().toList();
    expect(dois.toSet(), hasLength(dois.length));
    for (final reference in wrestlingResearchReferenceSeed) {
      expect(reference['title'], isA<String>());
      expect(reference['authors'], isA<String>());
      expect(reference['year'], isA<int>());
      expect(reference['topic'], isA<String>());
      expect(reference['qualityNotes'], isA<String>());
    }
  });

  test('potential same-name entries are reported, not silently discarded', () {
    final collisions = findExerciseLibraryNameCollisions();
    for (final group in collisions.values) {
      expect(group.length, greaterThan(1));
    }
    expect(exerciseLibrarySeed, hasLength(expectedCount));
  });

  test('the name comparison key ignores extra spaces and Arabic diacritics', () {
    expect(
      exerciseLibraryNameKey('  القُرْفُصاء   بالبار '),
      exerciseLibraryNameKey('القرفصاء بالبار'),
    );
  });
}
