import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/exercise_execution_trend_analyzer.dart';

void main() {
  const analyzer = ExerciseExecutionTrendAnalyzer();
  test('compares only matching task types and needs three valid observations', () {
    final report = analyzer.analyze([
      {'task_type':'technical_skill','recorded_at':'2026-01-03T10:00:00','quality_score':8.0,'attempts_completed':10,'successful_attempts':8,'response_latency_ms':500},
      {'task_type':'tactical_scenario','recorded_at':'2026-01-02T10:00:00','quality_score':2.0},
      {'task_type':'technical_skill','recorded_at':'2026-01-01T10:00:00','quality_score':6.0,'attempts_completed':10,'successful_attempts':5,'response_latency_ms':700},
      {'task_type':'technical_skill','recorded_at':'2025-12-31T10:00:00','quality_score':7.0,'attempts_completed':10,'successful_attempts':6,'response_latency_ms':650},
    ]);
    expect(report.taskType,'technical_skill'); expect(report.sampleCount,3); expect(report.hasEnoughData,isTrue);
    expect(report.metrics.map((m)=>m.label),containsAll(['جودة الأداء','نسبة نجاح المحاولات','زمن الاستجابة']));
    expect(report.metrics.firstWhere((m)=>m.label=='جودة الأداء').direction,ExecutionTrendDirection.improving);
    expect(report.metrics.firstWhere((m)=>m.label=='زمن الاستجابة').direction,ExecutionTrendDirection.improving);
  });
  test('does not infer a trend from fewer than three valid values', () {
    final report=analyzer.analyze([{'task_type':'technical_skill','recorded_at':'2026-01-02','quality_score':8},{'task_type':'technical_skill','recorded_at':'2026-01-01','quality_score':7}]);
    expect(report.hasEnoughData,isFalse); expect(report.metrics,isEmpty);
  });
  test('does not calculate success rate with invalid denominators', () {
    final report=analyzer.analyze([
      {'task_type':'technical_skill','recorded_at':'2026-01-03','attempts_completed':0,'successful_attempts':0},
      {'task_type':'technical_skill','recorded_at':'2026-01-02','attempts_completed':5,'successful_attempts':8},
      {'task_type':'technical_skill','recorded_at':'2026-01-01','attempts_completed':10,'successful_attempts':5},
    ]);
    expect(report.metrics.where((m)=>m.label=='نسبة نجاح المحاولات'),isEmpty);
  });
}