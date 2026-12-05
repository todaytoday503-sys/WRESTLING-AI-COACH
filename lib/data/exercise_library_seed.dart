import 'strength_exercise_seed.dart';
import 'wrestling_exercise_batch_one_seed.dart';
import 'wrestling_research_exercise_seed.dart';
import 'wrestling_research_exercise_batch_two_seed.dart';
import 'wrestling_research_exercise_batch_three_seed.dart';
import 'wrestling_research_exercise_batch_four_seed.dart';

/// The single source of truth for built-in exercise-library entries.
///
/// Source-specific files retain the original provenance and data organization,
/// while the app database and all consumers import this unified collection.
/// New built-in exercise batches must be added here rather than seeded through
/// a second database table or a separate in-app library.
final List<Map<String, Object?>> exerciseLibrarySeed =
    List<Map<String, Object?>>.unmodifiable([
  ...strengthExerciseSeed,
  ...wrestlingExerciseBatchOneSeed,
  ...wrestlingResearchExerciseSeed,
  ...wrestlingResearchExerciseBatchTwo,
  ...wrestlingResearchExerciseBatchThree,
  ...wrestlingResearchExerciseBatchFour,
]);

/// Returns a stable comparison key for reviewing possible duplicate names.
/// This is diagnostic only: similar names are not deleted automatically.
String exerciseLibraryNameKey(Object? value) {
  return value
      .toString()
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[ًٌٍَُِّْـ]'), '')
      .toLowerCase();
}

/// Lists possible duplicate names without discarding source-specific entries.
Map<String, List<Map<String, Object?>>> findExerciseLibraryNameCollisions() {
  final grouped = <String, List<Map<String, Object?>>>{};
  for (final exercise in exerciseLibrarySeed) {
    final key = exerciseLibraryNameKey(exercise['name']);
    if (key.isEmpty) continue;
    grouped.putIfAbsent(key, () => <Map<String, Object?>>[]).add(exercise);
  }
  return Map<String, List<Map<String, Object?>>>.unmodifiable({
    for (final entry in grouped.entries)
      if (entry.value.length > 1) entry.key: List.unmodifiable(entry.value),
  });
}
