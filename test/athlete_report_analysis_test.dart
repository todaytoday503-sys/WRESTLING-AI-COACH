import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/athlete_report_analysis.dart';

void main() {
  group('AthleteReportAnalysis', () {
    Map<String, Object?> row(num value, String date, String metadata, {String unit = 'سم'}) => {
      'test_name': 'الوثب العريض',
      'result_value': value,
      'unit': unit,
      'recorded_at': date,
      'values_json': metadata,
    };

    final mapping = {
      'test_name': 'الوثب العريض',
      'measurement_unit': 'سم',
      'age_group': 'ناشئين',
      'wrestling_style': 'حرة',
      'interpretation_method': 'within_athlete',
    };

    const compatible = '{"protocol":"P1","measurement_conditions":"بساط موحد","stage":"ناشئين","wrestling_style":"حرة"}';

    test('allows only a unique approved within-athlete compatible comparison', () {
      final result = AthleteReportAnalysis.build(
        records: [
          row(180, '2026-10-01', compatible),
          row(185, '2026-11-01', compatible),
        ],
        approvedMappings: [mapping],
      );
      expect(result, hasLength(1));
      expect(result.single.comparisonAllowed, isTrue);
      expect(result.single.delta, 5);
      expect(result.single.note, contains('لا تثبت وحدها تحسنًا حقيقيًا'));
    });

    test('blocks comparison when protocol differs', () {
      final result = AthleteReportAnalysis.build(
        records: [
          row(180, '2026-10-01', compatible),
          row(185, '2026-11-01', '{"protocol":"P2","measurement_conditions":"بساط موحد","stage":"ناشئين","wrestling_style":"حرة"}'),
        ],
        approvedMappings: [mapping],
      );
      expect(result.single.comparisonAllowed, isFalse);
      expect(result.single.note, contains('بروتوكول'));
    });

    test('blocks comparison when measurement conditions are missing', () {
      final result = AthleteReportAnalysis.build(
        records: [
          row(180, '2026-10-01', '{"protocol":"P1","stage":"ناشئين","wrestling_style":"حرة"}'),
          row(185, '2026-11-01', '{"protocol":"P1","stage":"ناشئين","wrestling_style":"حرة"}'),
        ],
        approvedMappings: [mapping],
      );
      expect(result.single.comparisonAllowed, isFalse);
      expect(result.single.note, contains('ظروف القياس'));
    });

    test('blocks ambiguous mappings', () {
      final result = AthleteReportAnalysis.build(
        records: [row(180, '2026-10-01', compatible), row(185, '2026-11-01', compatible)],
        approvedMappings: [mapping, {...mapping, 'capacity_name': 'قدرة أخرى'}],
      );
      expect(result.single.comparisonAllowed, isFalse);
      expect(result.single.note, contains('أكثر من ربط'));
    });

    test('keeps skill ratings descriptive rather than developmental comparisons', () {
      final records = [
        {'test_name':'تقييم مهارة: الاختراق','result_value':3.0,'unit':'متوسط وصفي / 5','recorded_at':'2026-10-01','values_json':'{"record_type":"skill_assessment","skill":"الاختراق"}'},
        {'test_name':'تقييم مهارة: الاختراق','result_value':4.0,'unit':'متوسط وصفي / 5','recorded_at':'2026-11-01','values_json':'{"record_type":"skill_assessment","skill":"الاختراق"}'},
      ];
      final result = AthleteReportAnalysis.build(records: records, approvedMappings: const []);
      expect(result.single.isSkill, isTrue);
      expect(result.single.comparisonAllowed, isFalse);
      expect(result.single.note, contains('تقديرات وصفية'));
    });


    test('requires explicit matching age and wrestling style metadata', () {
      final result = AthleteReportAnalysis.build(
        records: [
          row(180, '2026-10-01', '{"protocol":"P1","measurement_conditions":"بساط موحد"}'),
          row(185, '2026-11-01', '{"protocol":"P1","measurement_conditions":"بساط موحد"}'),
        ],
        approvedMappings: [{
          'test_name':'الوثب العريض',
          'measurement_unit':'سم',
          'age_group':'براعم وناشئون',
          'wrestling_style':'كلاهما',
          'interpretation_method':'within_athlete',
        }],
      );
      expect(result.single.comparisonAllowed, isFalse);
      expect(result.single.note, contains('مفقود'));
    });

    test('does not infer comparisons for unmapped tests', () {
      final result = AthleteReportAnalysis.build(
        records: [row(180, '2026-10-01', compatible), row(185, '2026-11-01', compatible)],
        approvedMappings: const [],
      );
      expect(result.single.comparisonAllowed, isFalse);
    });
  });
}
