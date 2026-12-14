import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/data/wrestling_warmup_cooldown_seed.dart';

void main() {
  group('WrestlingWarmupCooldownSeed', () {
    test('contains 30 warm-up and 20 cool-down entries with unique keys', () {
      final entries = WrestlingWarmupCooldownSeed.entries;
      final keys = entries.map((entry) => entry['catalog_key']).toSet();
      expect(entries, hasLength(50));
      expect(keys, hasLength(50));
      expect(entries.where((entry) => entry['category'] == 'إحماء'), hasLength(30));
      expect(entries.where((entry) => entry['category'] == 'تهدئة'), hasLength(20));
      expect(WrestlingWarmupCooldownSeed.generalReferences, hasLength(9));
    });

    test('all entries distinguish proposed doses from published protocols', () {
      for (final entry in WrestlingWarmupCooldownSeed.entries) {
        expect(entry['dose_basis'], 'coach_proposed');
        expect(entry['dose_evidence_class'], 'not_established');
        expect(entry['review_status'], 'needs_review');
        expect(entry['age_group'], 'براعم وناشئون');
        expect(entry.containsKey('catalog_role'), isFalse);
      }
    });

    test('wrestling bridge is retained as a conditional entry', () {
      final bridge = WrestlingWarmupCooldownSeed.entries.singleWhere(
        (entry) => entry['catalog_key'] == 'WAC-WC-026',
      );
      expect(bridge['safety_notes'].toString(), contains('للمعتادين فقط'));
    });
  });
}
