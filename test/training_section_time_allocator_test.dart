import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_section_time_allocator.dart';

void main() {
  group('TrainingSectionTimeAllocator', () {
    test('allocates the exact budget and distributes remainder deterministically', () {
      final result = TrainingSectionTimeAllocator.allocate(
        exercises: [
          {'id': 1},
          {'id': 2},
          {'id': 3},
        ],
        totalSeconds: 100,
      );
      expect(result.map((item) => item['allocated_seconds']).toList(), [34, 33, 33]);
      expect(result.fold<int>(0, (sum, item) => sum + (item['allocated_seconds'] as int)), 100);
    });

    test('allows an empty section only when its budget is zero', () {
      expect(TrainingSectionTimeAllocator.allocate(exercises: [], totalSeconds: 0), isEmpty);
      expect(() => TrainingSectionTimeAllocator.allocate(exercises: [], totalSeconds: 10), throwsStateError);
    });

    test('rejects impossible per-exercise allocation', () {
      expect(
        () => TrainingSectionTimeAllocator.allocate(
          exercises: [{'id': 1}, {'id': 2}],
          totalSeconds: 1,
        ),
        throwsStateError,
      );
    });
  });
}
