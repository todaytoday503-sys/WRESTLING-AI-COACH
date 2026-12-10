import 'package:flutter_test/flutter_test.dart';
import '../lib/data/wrestling_exercise_seed.dart';

void main() {
  test('wrestling seed catalog has more than 200 distinct, evidence-labelled exercises', () {
    final entries = WrestlingExerciseSeed.entries;
    expect(entries.length, greaterThan(200));
    final keys = entries.map((entry) => entry['catalog_key']).toSet();
    final names = entries.map((entry) => entry['exercise_name']).toSet();
    expect(keys.length, entries.length);
    expect(names.length, entries.length);
    expect(entries.every((entry) => (entry['evidence_class']?.toString().isNotEmpty ?? false)), isTrue);
    expect(entries.where((entry) => entry['evidence_class'] == 'source_extracted').length, 14);
    expect(entries.every((entry) => entry['recommended_sets'] == null &&
      entry['recommended_reps'] == null &&
      entry['recommended_work_seconds'] == null &&
      entry['recommended_rest_seconds'] == null &&
      entry['recommended_intensity'] == null), isTrue);
    // A source about an exercise does not automatically establish its dose.
    // Keep unreported dosage fields empty until a matching protocol is verified.
    expect(entries.every((entry) => entry['dose_basis'] == 'not_reported'), isTrue);
    expect(entries.every((entry) => entry['recommended_sets'] == null &&
      entry['recommended_reps'] == null &&
      entry['recommended_work_seconds'] == null &&
      entry['recommended_rest_seconds'] == null), isTrue);
  });
}
