import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/exercise_execution_trend_analyzer.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_engine.dart';
import 'package:wrestling_ai_coach/services/performance_load_alignment.dart';

void main() {
  const analyzer = ExerciseExecutionTrendAnalyzer();

  ExerciseExecutionTrendReport report(ExecutionTrendDirection direction) =>
      ExerciseExecutionTrendReport(
        taskType: 'technical_skill',
        sampleCount: 3,
        hasEnoughData: true,
        metrics: [
          ExecutionMetricTrend(
            label: 'جودة الأداء',
            direction: direction,
            samples: 3,
            firstValue: 6,
            latestValue: direction == ExecutionTrendDirection.improving ? 8 : 5,
            change: 2,
            summary: 'اختبار',
          ),
        ],
      );

  FuzzyLoadResult load(double rpe, double fatigue, double recovery) =>
      const FuzzyTrainingLoadEngine().assess(
        FuzzyLoadInput(rpe: rpe, fatigue: fatigue, recovery: recovery),
      );

  test('flags improving performance with slight load increase as aligned', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.improving),
      load: load(3, 2, 9),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.aligned);
  });

  test('flags declining performance with slight load increase as conflict', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.declining),
      load: load(3, 2, 9),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.conflicting);
  });

  test('flags declining performance with load reduction as aligned', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.declining),
      load: load(10, 10, 0),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.aligned);
  });

  test('flags stable performance with maintained load as aligned', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.stable),
      load: load(5, 5, 5),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.aligned);
  });

  test('does not label improving performance with maintained load as conflict', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.improving),
      load: load(5, 5, 5),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.mixed);
  });

  test('safety hold takes precedence over apparent performance improvement', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: report(ExecutionTrendDirection.improving),
      load: const FuzzyTrainingLoadEngine().assess(
        const FuzzyLoadInput(rpe: 4, fatigue: 3, recovery: 7, pain: PainLevel.reported),
      ),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.safetyHold);
  });

  test('mixed performance metrics do not get collapsed into a single direction', () {
    final mixed = ExerciseExecutionTrendReport(
      taskType: 'technical_skill',
      sampleCount: 3,
      hasEnoughData: true,
      metrics: [
        report(ExecutionTrendDirection.improving).metrics.first,
        report(ExecutionTrendDirection.declining).metrics.first,
      ],
    );
    final result = PerformanceLoadAlignment.analyze(
      trend: mixed,
      load: load(5, 5, 5),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.mixed);
  });

  test('insufficient trend data remains explicitly insufficient', () {
    final result = PerformanceLoadAlignment.analyze(
      trend: analyzer.analyze([
        {'task_type': 'technical_skill', 'recorded_at': '2026-01-01', 'quality_score': 6},
      ]),
      load: load(5, 5, 5),
    );
    expect(result.status, PerformanceLoadAlignmentStatus.insufficientData);
  });
}
