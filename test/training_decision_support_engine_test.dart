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
    test('describes assessment changes only when a reviewed mapping exists', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: const [],
        approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name': 'الوثب العريض', 'result_value': 180, 'unit': 'سم', 'recorded_at': '2026-11-01', 'values_json': '{"protocol":"بروتوكول موحد","measurement_conditions":"نفس المكان والوقت والأداة","stage":"ناشئين","wrestling_style":"حرة"}'},
          {'test_name': 'الوثب العريض', 'result_value': 185, 'unit': 'سم', 'recorded_at': '2026-12-01', 'values_json': '{"protocol":"بروتوكول موحد","measurement_conditions":"نفس المكان والوقت والأداة","stage":"ناشئين","wrestling_style":"حرة"}'},
        ],
        approvedMappings: [
          {'test_name': 'الوثب العريض', 'capacity_name': 'القدرة الانفجارية',
           'interpretation_method': 'within_athlete', 'measurement_unit': 'سم', 'age_group':'ناشئين', 'wrestling_style':'حرة'},
        ],
      );
      final assessment = result.singleWhere((item) => item.category == 'assessment');
      expect(assessment.detail, contains('180.00 إلى 185.00'));
      expect(assessment.coachPrompt, contains('لا تُستخدم'));
    });

    test('does not interpret normative scores or unmapped tests as weaknesses', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [],
        latestResponses: const [],
        approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name': 'اختبار معياري', 'result_value': 40, 'unit':'درجة', 'recorded_at': '2026-11-01', 'values_json':'{"protocol":"P"}'},
          {'test_name': 'اختبار معياري', 'result_value': 42, 'unit':'درجة', 'recorded_at': '2026-12-01', 'values_json':'{"protocol":"P"}'},
          {'test_name': 'اختبار غير مربوط', 'result_value': 10, 'unit':'عدد', 'recorded_at': '2026-11-01'},
          {'test_name': 'اختبار غير مربوط', 'result_value': 12, 'unit':'عدد', 'recorded_at': '2026-12-01'},
        ],
        approvedMappings: [
          {'test_name': 'اختبار معياري', 'capacity_name': 'القوة',
           'interpretation_method': 'normative', 'measurement_unit': 'درجة'},
        ],
      );
      final assessment = result.singleWhere((item) => item.category == 'assessment');
      expect(assessment.detail, contains('1 اختبار/اختبارات بلا ربط'));
      expect(assessment.detail, contains('1 اختبار/اختبارات ذات ربط معياري'));
      expect(assessment.detail, isNot(contains('القوة:')));
    });


    test('does not compare assessment records when protocol differs or is missing', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'الوثب','result_value':180,'unit':'سم','recorded_at':'2026-10-01',
           'values_json':'{"protocol":"بروتوكول أ","stage":"ناشئين","wrestling_style":"حرة"}'},
          {'test_name':'الوثب','result_value':185,'unit':'سم','recorded_at':'2026-11-01',
           'values_json':'{"protocol":"بروتوكول ب","stage":"ناشئين","wrestling_style":"حرة"}'},
        ],
        approvedMappings: [
          {'test_name':'الوثب','capacity_name':'القدرة','measurement_unit':'سم',
           'age_group':'ناشئين','wrestling_style':'حرة','interpretation_method':'within_athlete'},
        ],
      );
      final assessment = result.where((item) => item.category == 'assessment').toList();
      expect(assessment.any((item) => item.title.contains('تحتاج استكمال')), isTrue);
      expect(assessment.any((item) => item.detail.contains('180.00 إلى 185.00')), isFalse);
    });

    test('requires one unique approved mapping with matching unit and scope', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'اختبار','result_value':20,'unit':'ثانية','recorded_at':'2026-10-01',
           'values_json':'{"protocol":"P","stage":"ناشئين","wrestling_style":"حرة"}'},
          {'test_name':'اختبار','result_value':19,'unit':'ثانية','recorded_at':'2026-11-01',
           'values_json':'{"protocol":"P","stage":"ناشئين","wrestling_style":"حرة"}'},
        ],
        approvedMappings: [
          {'test_name':'اختبار','capacity_name':'السرعة','measurement_unit':'ثانية',
           'age_group':'ناشئين','wrestling_style':'حرة','interpretation_method':'within_athlete'},
          {'test_name':'اختبار','capacity_name':'الرشاقة','measurement_unit':'ثانية',
           'age_group':'ناشئين','wrestling_style':'حرة','interpretation_method':'within_athlete'},
        ],
      );
      final assessment = result.singleWhere((item) => item.category == 'assessment');
      expect(assessment.detail, contains('أكثر من ربط معتمد'));
      expect(assessment.detail, isNot(contains('20.00 إلى 19.00')));
    });

    test('requires explicit matching measurement conditions and mapped scope', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'اختبار','result_value':20,'unit':'ثانية','recorded_at':'2026-10-01',
           'values_json':'{"protocol":"P","stage":"ناشئين","wrestling_style":"حرة"}'},
          {'test_name':'اختبار','result_value':19,'unit':'ثانية','recorded_at':'2026-11-01',
           'values_json':'{"protocol":"P","stage":"ناشئين","wrestling_style":"حرة"}'},
        ],
        approvedMappings: [
          {'test_name':'اختبار','capacity_name':'السرعة','measurement_unit':'ثانية',
           'age_group':'ناشئين','wrestling_style':'حرة','interpretation_method':'within_athlete'},
        ],
      );
      expect(result.any((item) => item.category == 'assessment' &&
        item.detail.contains('20.00 إلى 19.00')), isFalse);
    });

    test('does not compare a descriptive mapping as a validated within-athlete trend', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'اختبار','result_value':20,'unit':'درجة','recorded_at':'2026-10-01',
           'values_json':'{"protocol":"P"}'},
          {'test_name':'اختبار','result_value':22,'unit':'درجة','recorded_at':'2026-11-01',
           'values_json':'{"protocol":"P"}'},
        ],
        approvedMappings: [
          {'test_name':'اختبار','capacity_name':'قدرة','measurement_unit':'درجة',
           'interpretation_method':'descriptive'},
        ],
      );
      expect(result.any((item) => item.category == 'assessment' &&
        item.detail.contains('20.00 إلى 22.00')), isFalse);
    });

    test('uses the athlete stage and wrestling style over broad test-catalog applicability', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'اختبار خاص','result_value':20,'unit':'ثانية','recorded_at':'2026-10-01',
           'values_json':'{"test_age_group":"براعم وناشئون","test_wrestling_style":"كلاهما","stage":"ناشئين","wrestling_style":"حرة","protocol":"P","measurement_conditions":"بساط موحد"}'},
          {'test_name':'اختبار خاص','result_value':19,'unit':'ثانية','recorded_at':'2026-11-01',
           'values_json':'{"test_age_group":"براعم وناشئون","test_wrestling_style":"كلاهما","stage":"ناشئين","wrestling_style":"حرة","protocol":"P","measurement_conditions":"بساط موحد"}'},
        ],
        approvedMappings: [
          {'test_name':'اختبار خاص','capacity_name':'السرعة','measurement_unit':'ثانية',
           'age_group':'ناشئين','wrestling_style':'حرة','interpretation_method':'within_athlete'},
        ],
      );
      final assessment = result.singleWhere((item) => item.category == 'assessment');
      expect(assessment.detail, contains('20.00 إلى 19.00'));
      expect(assessment.detail, isNot(contains('بلا ربط معتمد مطابق')));
    });

    test('does not compare records across different age groups when legacy age_group metadata is used', () {
      final result = TrainingDecisionSupportEngine.analyze(
        weeks: const [], latestResponses: const [], approvedRules: const [],
        ruleSources: const {},
        assessmentRecords: [
          {'test_name':'اختبار','result_value':20,'unit':'ثانية','recorded_at':'2026-10-01',
           'values_json':'{"protocol":"P","measurement_conditions":"بساط موحد","age_group":"براعم"}'},
          {'test_name':'اختبار','result_value':19,'unit':'ثانية','recorded_at':'2026-11-01',
           'values_json':'{"protocol":"P","measurement_conditions":"بساط موحد","age_group":"ناشئين"}'},
        ],
        approvedMappings: [
          {'test_name':'اختبار','capacity_name':'السرعة','measurement_unit':'ثانية',
           'age_group':'براعم وناشئون','wrestling_style':'كلاهما','interpretation_method':'within_athlete'},
        ],
      );
      expect(result.any((item) => item.category == 'assessment' &&
        item.detail.contains('20.00 إلى 19.00')), isFalse);
      expect(result.any((item) => item.category == 'assessment' &&
        item.detail.contains('تحتاج استكمال التحقق')), isTrue);
    });

  });
}
