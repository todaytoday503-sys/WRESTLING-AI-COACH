/// Repeating coach-selected distribution of higher- and lower-intensity units.
/// The ratio is written lower:higher to match the coach's convention:
/// the left number is lower-intensity units and the right number is higher.
/// This is an organizational pattern, not a validated training prescription.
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
    if (!const ['عالي', 'أقصى'].contains(higherIntensity)) {
      throw ArgumentError.value(higherIntensity, 'higherIntensity');
    }
    if (!const ['متوسط', 'منخفض'].contains(lowerIntensity)) {
      throw ArgumentError.value(lowerIntensity, 'lowerIntensity');
    }
    if (unitIndex < 0) throw ArgumentError.value(unitIndex, 'unitIndex');

    final higherCount = counts['higher']!;
    final lowerCount = counts['lower']!;
    final position = unitIndex % (higherCount + lowerCount);
    if (position < higherCount) return higherIntensity;

    // Low intensity is reserved for the transition phase. If the coach chose
    // low for the lower band, use moderate outside transition rather than
    // allowing low-load units to leak into other phases.
    if (lowerIntensity == 'منخفض' && phase != 'المرحلة الانتقالية') {
      return 'متوسط';
    }
    return lowerIntensity;
  }
}
