import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/athlete_case_study_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds full athlete case-study PDF', () async {
    final bytes = await AthleteCaseStudyPdf.buildFullReport({
      'demo_only': true,
      'athlete': {'name': 'مصارع تجريبي', 'weight_kg': 65},
      'initial_measurements': {'height_cm': 170, 'weight_kg': 65},
      'final_measurements': {'height_cm': 170, 'weight_kg': 64},
      'baseline_tests': [{'test_name': 'الوثب', 'result_value': 180, 'unit': 'سم'}],
      'post_tests': [{'test_name': 'الوثب', 'result_value': 190, 'unit': 'سم'}],
      'test_comparisons': [{'test_name': 'الوثب', 'baseline': 180,
        'follow_up': 190, 'difference': 10, 'unit': 'سم'}],
      'approved_goals': ['القوة المميزة بالسرعة'],
      'program': {'name': 'برنامج تجريبي', 'phases': []},
      'completed_sessions': [{'session_date': '2026-01-01', 'completed': true}],
      'load_guidance': [{'phase': 'الإعداد الخاص', 'intensity': 'مقترحة'}],
      'actual_loads': [{'session_date': '2026-01-01', 'rpe': 5,
        'actual_duration_minutes': 40, 'session_load': 200}],
    });
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('builds separate load guidance PDF', () async {
    final bytes = await AthleteCaseStudyPdf.buildLoadGuidance({
      'athlete': {'name': 'مصارع تجريبي', 'weight_kg': 65},
      'load_guidance': [{'phase': 'مرحلة أولى', 'intensity': 'مقترحة'}],
    });
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
