import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/skill_assessment_analysis.dart';

void main() {
  group('SkillAssessmentAnalysis', () {
    test('uses the latest record for each skill_element and averages criteria', () {
      Map<String, Object?> row(String skill, String date, Map<String, int> ratings) => {
        'recorded_at': date,
        'values_json': jsonEncode({
          'record_type': 'skill_assessment',
          'skill_element': skill,
          'rating_scale': 'من 0 إلى 10 لكل معيار',
          'ratings': ratings,
        }),
      };

      final profile = SkillAssessmentAnalysis.latestCriterionProfile([
        row('المبادرة الهجومية', '2026-01-01', {
          'الدقة': 4,
          'التوقيت': 6,
        }),
        row('المبادرة الهجومية', '2026-02-01', {
          'الدقة': 8,
          'التوقيت': 8,
        }),
        row('الدفاع والهجوم المضاد', '2026-01-15', {
          'الدقة': 6,
          'الثبات': 4,
        }),
      ]);

      expect(profile['الدقة'], 7);
      expect(profile['التوقيت'], 8);
      expect(profile['الثبات'], 4);
    });

    test('returns a latest mean score for each skill, not for each rating criterion', () {
      Map<String, Object?> row(String skill, String date, Map<String, int> ratings) => {
        'recorded_at': date,
        'values_json': jsonEncode({
          'record_type': 'skill_assessment',
          'skill_element': skill,
          'rating_scale': 'من 0 إلى 10 لكل معيار',
          'ratings': ratings,
        }),
      };

      final scores = SkillAssessmentAnalysis.latestSkillScores([
        row('المبادرة الهجومية', '2026-01-01', {
          'الصحة الفنية': 4,
          'التوقيت': 6,
        }),
        row('المبادرة الهجومية', '2026-02-01', {
          'الصحة الفنية': 8,
          'التوقيت': 6,
        }),
        row('الدفاع والهجوم المضاد', '2026-01-15', {
          'الصحة الفنية': 4,
          'التوقيت': 4,
        }),
      ]);

      expect(scores.keys, containsAll(['المبادرة الهجومية', 'الدفاع والهجوم المضاد']));
      expect(scores['المبادرة الهجومية'], 7);
      expect(scores['الدفاع والهجوم المضاد'], 4);
      expect(scores.keys, isNot(contains('الصحة الفنية')));
    });

    test('normalizes legacy five-point demo ratings to the ten-point scale', () {
      final profile = SkillAssessmentAnalysis.latestCriterionProfile([
        {
          'recorded_at': '2026-01-01',
          'values_json': jsonEncode({
            'record_type': 'skill_assessment',
            'skill': 'مهارة تجريبية قديمة',
            'rating_scale': '1 إلى 5؛ بيانات تجريبية',
            'ratings': {'الصحة الفنية': 4},
          }),
        },
        {
          'recorded_at': '2026-01-02',
          'values_json': jsonEncode({
            'record_type': 'skill_assessment',
            'skill_element': 'مهارة حديثة',
            'rating_scale': 'من 0 إلى 10 لكل معيار',
            'ratings': {'الصحة الفنية': 8},
          }),
        },
      ]);

      expect(profile['الصحة الفنية'], 8);
    });

    test('ignores physical records, undocumented scales and nonnumeric ratings', () {
      final profile = SkillAssessmentAnalysis.latestCriterionProfile([
        {'recorded_at': '2026-01-01', 'values_json': '{"category":"قوة"}'},
        {
          'recorded_at': '2026-01-02',
          'values_json': jsonEncode({
            'record_type': 'skill_assessment',
            'skill_element': 'مهارة',
            'rating_scale': 'مقياس غير محدد',
            'ratings': {'صحة الأداء': 'غير متاح', 'التوقيت': 7},
          }),
        },
      ]);

      expect(profile, isEmpty);
      expect(SkillAssessmentAnalysis.latestSkillScores([
        {
          'recorded_at': '2026-01-02',
          'values_json': jsonEncode({
            'record_type': 'skill_assessment',
            'skill_element': 'مهارة',
            'rating_scale': 'مقياس غير محدد',
            'ratings': {'صحة الأداء': 'غير متاح', 'التوقيت': 7},
          }),
        },
      ]), isEmpty);
    });
  });
}
