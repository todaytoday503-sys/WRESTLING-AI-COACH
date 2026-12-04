import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/data/exercise_library_seed.dart';

void main() {
  test('all built-in exercises are exposed through one unified library seed', () {
    expect(exerciseLibrarySeed, hasLength(120));
    expect(exerciseLibrarySeed.where((e) => e['name'] != null), hasLength(120));
    expect(exerciseLibrarySeed, isA<List<Map<String, Object?>>>());
  });

  test('potential same-name entries are reported, not silently discarded', () {
    final collisions = findExerciseLibraryNameCollisions();
    for (final group in collisions.values) {
      expect(group.length, greaterThan(1));
    }
    expect(exerciseLibrarySeed, hasLength(120));
  });

  test('the name comparison key ignores extra spaces and Arabic diacritics', () {
    expect(
      exerciseLibraryNameKey('  القُرْفُصاء   بالبار '),
      exerciseLibraryNameKey('القرفصاء بالبار'),
    );
  });
}
