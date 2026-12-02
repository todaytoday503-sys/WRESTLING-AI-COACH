import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_decision_support_engine.dart';

void main() {
  group('TrainingDecisionSupportEngine', () {
    test('reports missing monitoring coverage without inventing a load signal', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: [{'week_key': '2026-48', 'load_recorded_units': 0, 'response_count': 0}],
        latestResponses: const [],
        approvedRules: const [],
        ruleSources: const {},
      );
      expect(result.any((item) => item.category == 'coverage'), isTrue);
      expect(result.any((item) => item.category == 'trend'), isFalse);
    });

    test('describes differences only when both weeks have values', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: [
          {'week_key': '2026-48', 'load_recorded_units': 2, 'total_load': 300, 'average_rpe': 6.0, 'response_count': 2},
          {'week_key': '2026-47', 'load_recorded_units': 2, 'total_load': 250, 'average_rpe': 5.0, 'response_count': 2},
        ],
        latestResponses: const [],
        approvedRules: const [],
        ruleSources: const {},
      );
      final trend = result.singleWhere((item) => item.category == 'trend');
      expect(trend.detail, contains('الحمل الداخلي الأسبوعي: +50.0'));
      expect(trend.coachPrompt, contains('لا تفسر'));
    });

    test('flags reported pain for coach review without assigning a diagnosis', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: [
          {'pain_score': 4, 'pain_location': 'الركبة', 'symptoms': ''},
        ],
        approvedRules: const [],
        ruleSources: const {},
      );
      final wellbeing = result.singleWhere((item) => item.category == 'wellbeing');
      expect(wellbeing.detail, contains('الركبة'));
      expect(wellbeing.coachPrompt, contains('لا يصدر التطبيق تشخيصًا'));
    });

    test('includes symptoms even when pain score is zero', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: [
          {'pain_score': 0, 'pain_location': '', 'symptoms': 'دوخة'},
        ],
        approvedRules: const [],
        ruleSources: const {},
      );
      expect(result.any((item) => item.category == 'wellbeing'), isTrue);
    });

    test('does not claim evidence-backed guidance without approved source pages', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: const [],
        approvedRules: [{'id': 1}],
        ruleSources: const {1: <Map<String, Object?>>[]},
      );
      expect(result.any((item) => item.category == 'evidence' && item.title.contains('لا توجد')), isTrue);
    });

    test('counts only source pages supplied as approved by the caller', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: const [],
        approvedRules: [{'id': 1}],
        ruleSources: const {1: [{'source_page': '24'}]},
      );
      expect(result.any((item) => item.detail.contains('1 إحالة مصدرية')), isTrue);
    });
  });
}
