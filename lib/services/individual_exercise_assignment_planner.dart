/// Plans one additional available library exercise per athlete and unit
/// when its declared target exactly matches a coach-selected individual goal.
/// Draft entries are eligible but remain visibly provisional in their source metadata.
class IndividualExerciseAssignmentPlanner {
  static Map<int, Map<int, String>> plan({
    required Map<int, List<String>> targetsByAthlete,
    required List<Map<String, Object?>> availableExercises,
    required List<String> allowedCategories,
    required Set<int> excludedExerciseIds,
    int rotationOffset = 0,
  }) {
    final categories = allowedCategories.toSet();
    final eligible = availableExercises.where((exercise) {
      final id = exercise['id'];
      return id is int &&
          !excludedExerciseIds.contains(id) &&
          categories.contains(exercise['category']) &&
          (exercise['wrestling_situation']?.toString().trim().isNotEmpty ?? false) &&
          (exercise['technical_focus']?.toString().trim().isNotEmpty ?? false);
    }).toList()
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));

    final assignments = <int, Map<int, String>>{};
    final athleteIds = targetsByAthlete.keys.toList()..sort();
    for (final athleteId in athleteIds) {
      final targets = (targetsByAthlete[athleteId] ?? const <String>[])
          .map((target) => target.trim())
          .where((target) => target.isNotEmpty)
          .toList();
      for (var targetIndex = 0; targetIndex < targets.length; targetIndex++) {
        final target = targets[targetIndex];
        final candidates = eligible.where((exercise) {
          final declared = (exercise['target_capacities']?.toString() ?? '')
              .split(RegExp(r'[,،;\n•|]'))
              .map((value) => value.trim())
              .where((value) => value.isNotEmpty)
              .toSet();
          return declared.contains(target);
        }).toList();
        if (candidates.isEmpty) continue;
        final selectedIndex = (rotationOffset + athleteId.abs() + targetIndex) % candidates.length;
        final exerciseId = candidates[selectedIndex]['id'] as int;
        assignments.putIfAbsent(exerciseId, () => <int, String>{})[athleteId] = target;
        break; // Keep the individual addition bounded to one per athlete per unit.
      }
    }
    return assignments;
  }
}
