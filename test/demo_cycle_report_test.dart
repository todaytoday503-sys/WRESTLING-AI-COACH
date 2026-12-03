import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/demo_cycle_report.dart';

void main() {
  group('DemoCycleReport', () {
    final athlete = {
      'name': 'مصارع تجريبي',
      'wrestling_style': 'حرة',
      'training_experience_years': 2,
    };
    final model = {
      'title': 'نموذج الانتقال',
      'objective': 'الانتقال الهجومي والدفاعي',
      'drills': ['تدريبات الخداع', 'مواقف مقيدة'],
    };

    test('connects athlete, tests, goals, model, and descriptive load', () {
      final report = DemoCycleReport.build(
        athlete: athlete,
        tests: [
          {'test_name': 'الوثب', 'result_value': 170, 'unit': 'سم', 'recorded_at': '2026-01-01'},
          {'test_name': 'الوثب', 'result_value': 175, 'unit': 'سم', 'recorded_at': '2026-02-01'},
          {'test_name': 'عدو', 'result_value': 2.4, 'unit': 'ث', 'recorded_at': '2026-02-01'},
        ],
        selectedGoals: ['القوة الانفجارية'],
        trainingModel: model,
        rpe: 6,
        actualDurationMinutes: 40,
      );
      expect(report['demo_only'], isTrue);
      expect(report['athlete_name'], 'مصارع تجريبي');
      expect(report['test_count'], 2);
      expect(report['selected_goals'], ['القوة الانفجارية']);
      expect(report['training_model'], 'نموذج الانتقال');
      expect(report['session_load_au'], 240);
      expect(report['comparison_available'], isFalse);
      expect(report['analysis_type'], contains('ليس ذكاءً اصطناعيًا'));
    });

    test('handles missing athlete details and empty data safely', () {
      final report = DemoCycleReport.build(
        athlete: const {},
        tests: const [],
        selectedGoals: const [],
        trainingModel: const {},
        rpe: 5,
        actualDurationMinutes: 45,
      );
      expect(report['athlete_name'], 'غير محدد');
      expect(report['test_count'], 0);
      expect(report['latest_tests'], isEmpty);
      expect(report['session_load_au'], 225);
    });

    test('includes optional follow-up comparison without changing demo boundary', () {
      final comparison = {'difference': -0.2, 'unit': 'ثانية'};
      final report = DemoCycleReport.build(
        athlete: athlete,
        tests: const [],
        selectedGoals: const [],
        trainingModel: model,
        rpe: 4,
        actualDurationMinutes: 30,
        comparison: comparison,
      );
      expect(report['comparison_available'], isTrue);
      expect(report['comparison'], comparison);
      expect(report['demo_only'], isTrue);
    });
  });
}
