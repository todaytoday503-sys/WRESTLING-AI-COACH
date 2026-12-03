import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/development_target_evidence.dart';

void main() {
  group('DevelopmentTargetEvidence', () {
    test('returns only evidence linked to the exact development target', () {
      final mappings = <Map<String, Object?>>[
        {'capacity_id': 4, 'source_title': 'Reference A', 'source_page': 'p. 20'},
        {'capacity_id': 5, 'source_title': 'Reference B', 'source_page': 'p. 31'},
      ];

      final result = DevelopmentTargetEvidence.forCapacity(4, mappings);

      expect(result, hasLength(1));
      expect(result.single['source_title'], 'Reference A');
    });

    test('excludes entries without a verified reference title or page', () {
      final mappings = <Map<String, Object?>>[
        {'capacity_id': 4, 'source_title': 'Reference A', 'source_page': 'p. 20'},
        {'capacity_id': 4, 'source_title': 'Reference B', 'source_page': ''},
        {'capacity_id': 4, 'source_title': '', 'source_page': 'p. 40'},
      ];

      expect(DevelopmentTargetEvidence.forCapacity(4, mappings), hasLength(1));
    });

    test('does not infer evidence when target identifier is missing', () {
      expect(DevelopmentTargetEvidence.forCapacity(null, [
        {'capacity_id': 4, 'source_title': 'Reference A', 'source_page': 'p. 20'},
      ]), isEmpty);
    });
  });
}
