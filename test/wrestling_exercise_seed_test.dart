import 'package:flutter_test/flutter_test.dart';
import '../lib/data/wrestling_exercise_seed.dart';

void main() {
  test('wrestling seed catalog has more than 200 distinct, evidence-labelled exercises', () {
    final entries = WrestlingExerciseSeed.entries;
    // The hybrid catalog is additive: protect the current 242 entries from
    // accidental replacement or deletion during future enrichment.
    expect(entries.length, 242);
    final ageGroups = entries.map((entry) => entry['age_group']).toSet();
    expect(ageGroups, containsAll(['براعم وناشئون', 'ناشئين']));
    expect(ageGroups, everyElement(isIn(['براعم وناشئون', 'ناشئين'])));
    expect(ageGroups, isNot(contains('متقدم')));
    expect(entries.where((entry) => entry['age_group'] == 'براعم وناشئون').length, 228);
    expect(entries.where((entry) => entry['age_group'] == 'ناشئين').length, 14);
    expect(entries.every((entry) => (entry['dose_basis']?.toString().isNotEmpty ?? false)), isTrue);
    final keys = entries.map((entry) => entry['catalog_key']).toSet();
    final names = entries.map((entry) => entry['exercise_name']).toSet();
    expect(keys.length, entries.length);
    expect(names.length, entries.length);
    expect(entries.every((entry) => (entry['evidence_class']?.toString().isNotEmpty ?? false)), isTrue);
    final directProtocols = entries.where((entry) =>
      entry['dose_evidence_class'] == 'direct_protocol').toList();
    expect(entries.where((entry) => entry['evidence_class'] == 'source_extracted').length, 9);
    expect(directProtocols.length, 9);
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
    for (final key in ['WAC-EX-221', 'WAC-EX-223', 'WAC-EX-225', 'WAC-EX-226']) {
      final candidate = entries.firstWhere((entry) => entry['catalog_key'] == key);
      expect(candidate['evidence_class'], 'coach_adaptation');
      expect(candidate['dose_evidence_class'], 'not_established');
      expect(candidate['dose_basis'], 'not_reported');
      expect(candidate['recommended_sets'], isNull);
      expect(candidate['recommended_reps'], isNull);
    }
    final retainedAdaptation = entries.firstWhere((entry) =>
      entry['catalog_key'] == 'WAC-EX-219');
    expect(retainedAdaptation['evidence_class'], 'coach_adaptation');
    expect(retainedAdaptation['dose_evidence_class'], 'not_established');
    expect(retainedAdaptation['dose_basis'], 'not_reported');
  });
}
