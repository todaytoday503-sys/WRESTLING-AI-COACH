import 'dart:convert';

/// Evidence-aware comparison rows for athlete PDF reports.
///
/// Historical values remain visible, but a developmental comparison is only
/// allowed when one approved mapping and compatible measurement metadata exist.
class AthleteReportTrend {
  final String testName;
  final String unit;
  final num previousValue;
  final num currentValue;
  final num delta;
  final String status;
  final String note;
  final bool comparisonAllowed;
  final bool isSkill;

  const AthleteReportTrend({
    required this.testName,
    required this.unit,
    required this.previousValue,
    required this.currentValue,
    required this.delta,
    required this.status,
    required this.note,
    required this.comparisonAllowed,
    required this.isSkill,
  });
}

class AthleteReportAnalysis {
  static Map<String, Object?> _metadata(Map<String, Object?> row) {
    try {
      final decoded = jsonDecode(row['values_json']?.toString() ?? '');
      if (decoded is Map) return Map<String, Object?>.from(decoded);
    } catch (_) {}
    return <String, Object?>{};
  }

  static String _age(Map<String, Object?> metadata) =>
      (metadata['stage'] ?? metadata['test_age_group'] ?? metadata['age_group'])
          ?.toString().trim() ?? '';

  static String _style(Map<String, Object?> metadata) =>
      (metadata['wrestling_style'] ?? metadata['test_wrestling_style'])
          ?.toString().trim() ?? '';

  static String _protocol(Map<String, Object?> metadata) =>
      (metadata['protocol'] ?? metadata['assessment_context'])
          ?.toString().trim() ?? '';

  static bool _scopeMatches(
    Map<String, Object?> mapping,
    Map<String, Object?> metadata,
  ) {
    final mappedAge = mapping['age_group']?.toString() ?? 'براعم وناشئون';
    final mappedStyle = mapping['wrestling_style']?.toString() ?? 'كلاهما';
    final age = _age(metadata);
    final style = _style(metadata);
    return (mappedAge == 'براعم وناشئون' || (age.isNotEmpty && mappedAge == age)) &&
        (mappedStyle == 'كلاهما' || (style.isNotEmpty && mappedStyle == style));
  }

  static List<AthleteReportTrend> build({
    required List<Map<String, Object?>> records,
    required List<Map<String, Object?>> approvedMappings,
  }) {
    final groups = <String, List<Map<String, Object?>>>{};
    for (final row in records) {
      if (row['result_value'] is! num) continue;
      final metadata = _metadata(row);
      final isSkill = metadata['record_type'] == 'skill_assessment';
      final name = row['test_name']?.toString() ?? 'اختبار غير معروف';
      final unit = row['unit']?.toString() ?? '';
      final key = '$name|$unit|$isSkill';
      groups.putIfAbsent(key, () => []).add(row);
    }

    final output = <AthleteReportTrend>[];
    for (final group in groups.values) {
      if (group.length < 2) continue;
      group.sort((a, b) => (a['recorded_at']?.toString() ?? '')
          .compareTo(b['recorded_at']?.toString() ?? ''));
      final previous = group[group.length - 2];
      final current = group.last;
      final previousValue = previous['result_value'] as num;
      final currentValue = current['result_value'] as num;
      final previousMeta = _metadata(previous);
      final currentMeta = _metadata(current);
      final isSkill = currentMeta['record_type'] == 'skill_assessment';
      final name = current['test_name']?.toString() ?? 'اختبار غير معروف';
      final unit = current['unit']?.toString() ?? '';
      final delta = currentValue - previousValue;

      if (isSkill) {
        output.add(AthleteReportTrend(
          testName: name,
          unit: unit,
          previousValue: previousValue,
          currentValue: currentValue,
          delta: delta,
          status: 'تغير وصفي في التقييم المسجل',
          note: 'درجات المهارة تقديرات وصفية للمدرب؛ لا تُفسر وحدها كتحسن أو تراجع موضوعي.',
          comparisonAllowed: false,
          isSkill: true,
        ));
        continue;
      }

      final candidates = approvedMappings.where((mapping) =>
        mapping['test_name']?.toString() == name &&
        mapping['measurement_unit']?.toString() == unit &&
        _scopeMatches(mapping, currentMeta)
      ).toList();

      var reason = 'لا يوجد ربط علمي معتمد واحد مطابق للاختبار والوحدة والفئة والأسلوب.';
      var allowed = false;
      if (candidates.length == 1) {
        final mapping = candidates.single;
        final previousAge = _age(previousMeta);
        final currentAge = _age(currentMeta);
        final previousStyle = _style(previousMeta);
        final currentStyle = _style(currentMeta);
        final sameAge = previousAge.isNotEmpty && currentAge.isNotEmpty && previousAge == currentAge;
        final sameStyle = previousStyle.isNotEmpty && currentStyle.isNotEmpty && previousStyle == currentStyle;
        final previousUnit = previous['unit']?.toString() ?? '';
        final previousProtocol = _protocol(previousMeta);
        final currentProtocol = _protocol(currentMeta);
        final previousConditions = previousMeta['measurement_conditions']?.toString().trim() ?? '';
        final currentConditions = currentMeta['measurement_conditions']?.toString().trim() ?? '';
        if (mapping['interpretation_method']?.toString() != 'within_athlete') {
          reason = 'الربط المعتمد وصفي أو معياري ولا يسمح بمقارنة تطورية داخل المصارع.';
        } else if (previousUnit != unit) {
          reason = 'وحدة القياس غير متطابقة بين السجلين.';
        } else if (previousProtocol.isEmpty || currentProtocol.isEmpty ||
            previousProtocol != currentProtocol) {
          reason = 'بروتوكول الاختبار مفقود أو مختلف بين السجلين.';
        } else if (previousConditions.isEmpty || currentConditions.isEmpty ||
            previousConditions != currentConditions) {
          reason = 'ظروف القياس غير مسجلة أو غير متطابقة.';
        } else if (!sameAge || !sameStyle) {
          reason = 'الفئة العمرية أو أسلوب المصارعة مفقود أو غير متطابق بين السجلين.';
        } else {
          allowed = true;
          reason = 'مقارنة حسابية داخل المصارع بعد تطابق الربط والبروتوكول والوحدة والنطاق وظروف القياس؛ لا تثبت وحدها تحسنًا حقيقيًا.';
        }
      } else if (candidates.length > 1) {
        reason = 'يوجد أكثر من ربط علمي معتمد محتمل؛ يلزم حسمه قبل المقارنة.';
      }

      output.add(AthleteReportTrend(
        testName: name,
        unit: unit,
        previousValue: previousValue,
        currentValue: currentValue,
        delta: delta,
        status: allowed ? 'تغير حسابي ضمن شروط متوافقة' : 'سجل تاريخي دون مقارنة تطورية',
        note: reason,
        comparisonAllowed: allowed,
        isSkill: false,
      ));
    }
    output.sort((a, b) => a.testName.compareTo(b.testName));
    return output;
  }
}
