/// Descriptive coverage of athlete-specific session-load records.
/// A recorded load is evidence that a coach entered an execution record;
/// it is not proof that the whole planned session was completed as prescribed.
class TrainingExecutionCoverage {
  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double? ratio({
    required Object? plannedUnits,
    required Object? loadRecordedUnits,
  }) {
    final planned = _asInt(plannedUnits);
    if (planned <= 0) return null;
    final recorded = _asInt(loadRecordedUnits).clamp(0, planned);
    return recorded / planned;
  }

  static int missingRecords({
    required Object? plannedUnits,
    required Object? loadRecordedUnits,
  }) {
    final planned = _asInt(plannedUnits);
    if (planned <= 0) return 0;
    return (planned - _asInt(loadRecordedUnits)).clamp(0, planned);
  }
}
