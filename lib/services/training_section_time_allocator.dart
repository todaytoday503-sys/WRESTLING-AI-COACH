/// Allocates an exact section time budget across selected exercises.
/// The allocation is scheduling time (including transitions/instruction), not a
/// claim that the exercise's active work/rest prescription consumes every second.
class TrainingSectionTimeAllocator {
  static List<Map<String, Object?>> allocate({
    required List<Map<String, Object?>> exercises,
    required int totalSeconds,
  }) {
    if (totalSeconds < 0) throw ArgumentError.value(totalSeconds, 'totalSeconds');
    if (exercises.isEmpty) {
      if (totalSeconds == 0) return <Map<String, Object?>>[];
      throw StateError('Cannot allocate positive time to an empty section.');
    }
    if (totalSeconds < exercises.length) {
      throw StateError('There are not enough seconds to allocate at least one second per exercise.');
    }
    final base = totalSeconds ~/ exercises.length;
    final remainder = totalSeconds % exercises.length;
    return List<Map<String, Object?>>.generate(exercises.length, (index) =>
      Map<String, Object?>.from(exercises[index])
        ..['allocated_seconds'] = base + (index < remainder ? 1 : 0));
  }
}
