/// Repeating coach-selected distribution of higher- and lower-intensity units.
/// The ratio is written lower:higher. The higher group comes first.
/// Intensity variation is deterministic and alternates within each band.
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
    bool allowMaximum = true,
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
    final cycleLength = higherCount + lowerCount;
    final cycle = unitIndex ~/ cycleLength;
    final position = unitIndex % cycleLength;

    if (position < higherCount) {
      if (!allowMaximum) return 'عالي';
      final higherOrdinal = cycle * higherCount + position;
      final alternate = higherIntensity == 'أقصى' ? 'عالي' : 'أقصى';
      return higherOrdinal.isEven ? higherIntensity : alternate;
    }

    // The lower band alternates moderate/low only during transition.
    // Outside transition, low is always converted to moderate.
    if (phase != 'المرحلة الانتقالية') return 'متوسط';
    final lowerOrdinal = cycle * lowerCount + (position - higherCount);
    final alternate = lowerIntensity == 'منخفض' ? 'متوسط' : 'منخفض';
    return lowerOrdinal.isEven ? lowerIntensity : alternate;
  }
}
