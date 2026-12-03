import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_execution_coverage.dart';

void main() {
  group('TrainingExecutionCoverage', () {
    test('calculates athlete-specific record coverage', () {
      expect(TrainingExecutionCoverage.ratio(
        plannedUnits: 8, loadRecordedUnits: 6,
      ), 0.75);
      expect(TrainingExecutionCoverage.missingRecords(
        plannedUnits: 8, loadRecordedUnits: 6,
      ), 2);
    });

    test('returns no ratio when there are no planned units', () {
      expect(TrainingExecutionCoverage.ratio(
        plannedUnits: 0, loadRecordedUnits: 0,
      ), isNull);
    });

    test('clamps excessive and negative record counts safely', () {
      expect(TrainingExecutionCoverage.ratio(
        plannedUnits: 4, loadRecordedUnits: 9,
      ), 1.0);
      expect(TrainingExecutionCoverage.ratio(
        plannedUnits: 4, loadRecordedUnits: -2,
      ), 0.0);
    });

    test('handles numeric strings and invalid values', () {
      expect(TrainingExecutionCoverage.ratio(
        plannedUnits: '5', loadRecordedUnits: '2',
      ), 0.4);
      expect(TrainingExecutionCoverage.missingRecords(
        plannedUnits: 'bad', loadRecordedUnits: null,
      ), 0);
    });
  });
}
