import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/program_objective_coverage_analysis.dart';

void main() {
  group('ProgramObjectiveCoverageAnalysis', () {
    final objective = {
      'athlete_id': 7,
      'athlete_name': 'مصارع تجريبي',
      'capacity_name': 'القوة المميزة بالسرعة',
    };
    final mapping = {
      'capacity_name': 'القوة المميزة بالسرعة',
      'test_name': 'الوثب العريض',
      'measurement_unit': 'سم',
      'source_title': 'مرجع علمي معتمد',
      'source_page': 'ص 42',
    };

    test('reports latest result and source without claiming goal achievement', () {
      final result = ProgramObjectiveCoverageAnalysis.build(
        objectives: [objective],
        approvedMappings: [mapping],
        recordsByAthlete: {
          7: [
            {'test_name':'الوثب العريض','unit':'سم','result_value':180,'recorded_at':'2026-10-01'},
            {'test_name':'الوثب العريض','unit':'سم','result_value':185,'recorded_at':'2026-11-01'},
          ],
        },
      );
      final item = result.single.measurements.single;
      expect(item.status, 'يوجد قياس مسجل');
      expect(item.latestValue, '185');
      expect(item.recordCount, 2);
      expect(item.sourcePage, 'ص 42');
      expect(item.detail, contains('لا يثبت'));
    });

    test('distinguishes approved mapping without recorded results', () {
      final result = ProgramObjectiveCoverageAnalysis.build(
        objectives: [objective],
        approvedMappings: [mapping],
        recordsByAthlete: const {},
      );
      expect(result.single.measurements.single.status, 'الربط معتمد ولا توجد نتيجة مسجلة');
      expect(result.single.hasApprovedMapping, isTrue);
      expect(result.single.hasRecordedData, isFalse);
    });

    test('does not use unapproved or absent mappings', () {
      final result = ProgramObjectiveCoverageAnalysis.build(
        objectives: [objective],
        approvedMappings: const [],
        recordsByAthlete: {
          7: [
            {'test_name':'الوثب العريض','unit':'سم','result_value':185,'recorded_at':'2026-11-01'},
          ],
        },
      );
      expect(result.single.measurements.single.status, 'لا يوجد ربط علمي معتمد لهذا الهدف');
      expect(result.single.hasRecordedData, isFalse);
    });

    test('requires matching test unit', () {
      final result = ProgramObjectiveCoverageAnalysis.build(
        objectives: [objective],
        approvedMappings: [mapping],
        recordsByAthlete: {
          7: [
            {'test_name':'الوثب العريض','unit':'متر','result_value':1.85,'recorded_at':'2026-11-01'},
          ],
        },
      );
      expect(result.single.measurements.single.status, 'الربط معتمد ولا توجد نتيجة مسجلة');
    });

    test('keeps each athlete objective separate', () {
      final result = ProgramObjectiveCoverageAnalysis.build(
        objectives: [
          objective,
          {'athlete_id':8,'athlete_name':'مصارع آخر','capacity_name':'القوة المميزة بالسرعة'},
        ],
        approvedMappings: [mapping],
        recordsByAthlete: {
          7: [{'test_name':'الوثب العريض','unit':'سم','result_value':185,'recorded_at':'2026-11-01'}],
        },
      );

      expect(result, hasLength(2));
      final athleteSeven = result.singleWhere((item) => item.athleteId == 7);
      final athleteEight = result.singleWhere((item) => item.athleteId == 8);
      expect(athleteSeven.hasRecordedData, isTrue);
      expect(athleteEight.hasRecordedData, isFalse);
    });
  });
}
