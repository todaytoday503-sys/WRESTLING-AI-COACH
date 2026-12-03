import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/athlete_case_study_report.dart';

void main() {
  group('AthleteCaseStudyReport', () {
    test('pairs pre and post tests by stable test id and respects direction', () {
      final report = AthleteCaseStudyReport.build(
        athlete: {'name': 'لاعب تجريبي', 'weight_kg': 65},
        baselineTests: [
          {'test_id': 'sprint', 'test_name': 'عدو', 'result_value': 4.2,
           'unit': 'ثانية', 'improvement_direction': 'lower'},
          {'test_id': 'jump', 'test_name': 'وثب', 'result_value': 180,
           'unit': 'سم', 'improvement_direction': 'higher'},
        ],
        postTests: [
          {'test_id': 'sprint', 'test_name': 'عدو', 'result_value': 4.0,
           'unit': 'ثانية'},
          {'test_id': 'jump', 'test_name': 'وثب', 'result_value': 190,
           'unit': 'سم'},
        ],
        initialMeasurements: {'weight_kg': 65},
        finalMeasurements: {'weight_kg': 64},
      );
      final comparisons = report['test_comparisons'] as List;
      expect(comparisons, hasLength(2));
      expect(comparisons.first['improvement_value'], closeTo(0.2, 0.0001));
      expect(comparisons.last['improvement_value'], 10);
      expect(report['measurement_comparisons'], hasLength(1));
      expect(report['analysis_note'], contains('لا تستنتج الدلالة الإحصائية'));
    });

    test('does not invent comparisons when tests are missing or mismatched', () {
      final report = AthleteCaseStudyReport.build(
        athlete: {'name': 'لاعب'},
        baselineTests: [{'test_name': 'اختبار أ', 'result_value': 10, 'unit': 'تكرار'}],
        postTests: [{'test_name': 'اختبار ب', 'result_value': 12, 'unit': 'تكرار'}],
      );
      expect(report['test_comparisons'], isEmpty);
    });

    test('marks demo data explicitly and retains sessions and load guidance', () {
      final report = AthleteCaseStudyReport.build(
        athlete: {'name': 'نموذج'},
        completedSessions: [{'session_date': '2026-01-01', 'completed': true}],
        loadGuidance: [{'intensity': 'حسب بروتوكول المدرب'}],
      );
      expect(report['demo_only'], isTrue);
      expect(report['completed_sessions'], hasLength(1));
      expect(report['load_guidance'], hasLength(1));
    });
  });
}
