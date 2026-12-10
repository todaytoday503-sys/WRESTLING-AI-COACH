/// Repeating coach-selected distribution of lower- then higher-load units.
/// The ratio is written lower:higher: left = lower units, right = higher units.
/// The cycle starts with the lower-load units, then moves to the higher band.
/// This is an organizational pattern, not a stand-alone training prescription.
class TrainingIntensityPattern {
  static const Map<String, Map<String, int>> patterns = {
    '1:1': {'lower': 1, 'higher': 1},
    '1:2': {'lower': 1, 'higher': 2},
    '1:3': {'lower': 1, 'higher': 3},
    '2:1': {'lower': 2, 'higher': 1},
  };

  static String intensityFor({
    required String pattern,
    required String higherIntensity,
    required String lowerIntensity,
    required int unitIndex,
    required String phase,
  }) {
    final counts = patterns[pattern];
    if (counts == null) throw ArgumentError.value(pattern, 'pattern');
    if (!const ['عالي', 'أقل من الأقصى', 'أقصى'].contains(higherIntensity)) {
      throw ArgumentError.value(higherIntensity, 'higherIntensity');
    }
    if (!const ['متوسط', 'منخفض', 'خفيف', 'راحة إيجابية'].contains(lowerIntensity)) {
      throw ArgumentError.value(lowerIntensity, 'lowerIntensity');
    }
    if (unitIndex < 0) throw ArgumentError.value(unitIndex, 'unitIndex');

    final higherCount = counts['higher']!;
    final lowerCount = counts['lower']!;
    final position = unitIndex % (higherCount + lowerCount);
    if (position < lowerCount) {
      return lowerIntensity == 'منخفض' ? 'خفيف' : lowerIntensity;
    }
    return higherIntensity == 'عالي' ? 'أقل من الأقصى' : higherIntensity;
  }
}
