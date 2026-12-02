class ProgramObjectiveMeasurement {
  final String testName;
  final String unit;
  final String status;
  final String detail;
  final String? latestValue;
  final String? latestDate;
  final int recordCount;
  final String? sourceTitle;
  final String? sourcePage;

  const ProgramObjectiveMeasurement({
    required this.testName,
    required this.unit,
    required this.status,
    required this.detail,
    required this.latestValue,
    required this.latestDate,
    required this.recordCount,
    required this.sourceTitle,
    required this.sourcePage,
  });

  bool get hasRecordedData => recordCount > 0;
}

class ProgramObjectiveCoverage {
  final int athleteId;
  final String athleteName;
  final String objective;
  final List<ProgramObjectiveMeasurement> measurements;

  const ProgramObjectiveCoverage({
    required this.athleteId,
    required this.athleteName,
    required this.objective,
    required this.measurements,
  });

  bool get hasApprovedMapping => measurements.any((item) =>
      item.status != 'لا يوجد ربط علمي معتمد لهذا الهدف');
  bool get hasRecordedData => measurements.any((item) => item.hasRecordedData);
}

class ProgramObjectiveCoverageAnalysis {
  static List<ProgramObjectiveCoverage> build({
    required List<Map<String, Object?>> objectives,
    required List<Map<String, Object?>> approvedMappings,
    required Map<int, List<Map<String, Object?>>> recordsByAthlete,
  }) {
    final grouped = <String, List<Map<String, Object?>>>{};
    for (final row in objectives) {
      final id = row['athlete_id'] as int?;
      final name = row['capacity_name']?.toString().trim() ?? '';
      if (id == null || name.isEmpty) continue;
      grouped.putIfAbsent('$id|$name', () => []).add(row);
    }

    final output = <ProgramObjectiveCoverage>[];
    for (final entry in grouped.values) {
      final first = entry.first;
      final athleteId = first['athlete_id'] as int;
      final objective = first['capacity_name'].toString();
      final athleteName = first['athlete_name']?.toString() ?? 'مصارع غير معروف';
      final mappings = approvedMappings.where((mapping) =>
          mapping['capacity_name']?.toString() == objective).toList();
      final records = recordsByAthlete[athleteId] ?? const <Map<String, Object?>>[];
      final measurements = <ProgramObjectiveMeasurement>[];

      if (mappings.isEmpty) {
        measurements.add(ProgramObjectiveMeasurement(
          testName: 'غير محدد',
          unit: '',
          status: 'لا يوجد ربط علمي معتمد لهذا الهدف',
          detail: 'لا يوجد اختبار مرتبط بهذا الهدف من خلال ربط معتمد بمرجع وصفحة محددين.',
          latestValue: null,
          latestDate: null,
          recordCount: 0,
          sourceTitle: null,
          sourcePage: null,
        ));
      } else {
        for (final mapping in mappings) {
          final testName = mapping['test_name']?.toString() ?? '';
          final unit = mapping['measurement_unit']?.toString() ?? '';
          final matching = records.where((record) =>
              record['test_name']?.toString() == testName &&
              record['unit']?.toString() == unit &&
              record['result_value'] is num).toList()
            ..sort((a, b) => (b['recorded_at']?.toString() ?? '')
                .compareTo(a['recorded_at']?.toString() ?? ''));
          final hasData = matching.isNotEmpty;
          final latest = hasData ? matching.first : null;
          measurements.add(ProgramObjectiveMeasurement(
            testName: testName,
            unit: unit,
            status: hasData ? 'يوجد قياس مسجل' : 'الربط معتمد ولا توجد نتيجة مسجلة',
            detail: hasData
                ? 'توجد نتائج مسجلة لهذا الاختبار؛ وجودها لا يثبت تحقق الهدف أو حدوث تحسن.'
                : 'الاختبار مرتبط بالهدف علميًا، لكن لا توجد نتيجة مسجلة لهذا المصارع.',
            latestValue: latest == null ? null : latest['result_value'].toString(),
            latestDate: latest?['recorded_at']?.toString(),
            recordCount: matching.length,
            sourceTitle: mapping['source_title']?.toString(),
            sourcePage: mapping['source_page']?.toString(),
          ));
        }
      }

      output.add(ProgramObjectiveCoverage(
        athleteId: athleteId,
        athleteName: athleteName,
        objective: objective,
        measurements: measurements,
      ));
    }
    output.sort((a, b) {
      final athlete = a.athleteName.compareTo(b.athleteName);
      return athlete != 0 ? athlete : a.objective.compareTo(b.objective);
    });
    return output;
  }
}
