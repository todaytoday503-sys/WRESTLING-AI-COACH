import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/demo_cycle_report_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('creates a readable PDF byte stream for a demo report', () async {
    final bytes = await DemoCycleReportPdf.build({
      'demo_only': true,
      'athlete_name': 'مصارع تجريبي',
      'wrestling_style': 'حرة',
      'experience_years': 2,
      'latest_tests': [
        {
          'test_name': 'الوثب العريض',
          'result_value': 180,
          'unit': 'سم',
          'recorded_at': '2026-12-01',
        }
      ],
      'selected_goals': ['القوة الانفجارية'],
      'training_model': 'نموذج تجريبي',
      'model_objective': 'التطوير الحركي',
      'example_drills': ['تدريبات الوثب'],
      'rpe': 5,
      'actual_duration_minutes': 40,
      'session_load_au': 200,
      'comparison': null,
      'analysis_type': 'تلخيص قاعدي وليس ذكاءً اصطناعيًا توليديًا.',
      'limitations': ['بيانات افتراضية فقط.'],
    });
    expect(bytes, isNotEmpty);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
