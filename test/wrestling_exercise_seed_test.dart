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
    final directProtocols = entries.where((entry) =>
      entry['dose_evidence_class'] == 'direct_protocol').toList();
    expect(entries.where((entry) => entry['evidence_class'] == 'source_extracted').length, 13);
    expect(directProtocols.length, 13);
    expect(directProtocols.every((entry) =>
      entry['dose_source_title'] != null &&
      entry['dose_source_author'] != null &&
      entry['dose_source_year'] != null &&
      entry['dose_source_page'] != null &&
      entry['dose_protocol_population'] != null &&
      entry['dose_protocol_context'] != null &&
      (entry['dose_evidence_note']?.toString().isNotEmpty ?? false)), isTrue);
    // Figure 4 reports work durations and, for some exercises, sets, but it
    // does not report a complete universal prescription (rest/intensity).
    // Keep the structured executable-dose fields empty rather than inventing
    // missing components or silently turning a protocol into a new prescription.
    expect(entries.every((entry) => entry['recommended_sets'] == null &&
      entry['recommended_reps'] == null &&
      entry['recommended_work_seconds'] == null &&
      entry['recommended_rest_seconds'] == null &&
      entry['recommended_intensity'] == null), isTrue);
    final retainedAdaptation = entries.firstWhere((entry) =>
      entry['catalog_key'] == 'WAC-EX-219');
    expect(retainedAdaptation['evidence_class'], 'coach_adaptation');
    expect(retainedAdaptation['dose_evidence_class'], 'not_established');
    expect(retainedAdaptation['dose_basis'], 'not_reported');
  });
}
