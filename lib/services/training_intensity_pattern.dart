import 'dart:math';

/// Assigns the coach-selected lower:higher intensity ratio across the complete
/// program. Unit order is deterministically shuffled; the final counts remain
/// as close as mathematically possible to the selected ratio.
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
    required int totalUnits,
    required int seed,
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
    if (totalUnits < 1 || unitIndex < 0 || unitIndex >= totalUnits) {
      throw RangeError('unitIndex must be within totalUnits');
    }

    final lowerRatio = counts['lower']!;
    final higherRatio = counts['higher']!;
    final ratioTotal = lowerRatio + higherRatio;
    // For totals that cannot be divided exactly by the selected ratio, round
    // the lower-band count to the nearest possible whole unit.
    final lowerUnits = (totalUnits * lowerRatio / ratioTotal).round();
    final higherUnits = totalUnits - lowerUnits;
    final bands = <String>[
      ...List<String>.filled(lowerUnits, 'lower'),
      ...List<String>.filled(higherUnits, 'higher'),
    ];
    // Stable per-program variation: the same plan remains reproducible while
    // different program IDs can produce different, non-cyclic unit sequences.
    bands.shuffle(Random(seed + totalUnits * 31 + pattern.length * 17));

    final selectedBand = bands[unitIndex];
    final ordinal = bands.take(unitIndex).where((band) => band == selectedBand).length;

    if (selectedBand == 'higher') {
      if (!allowMaximum) return 'عالي';
      final alternate = higherIntensity == 'أقصى' ? 'عالي' : 'أقصى';
      return ordinal.isEven ? higherIntensity : alternate;
    }

    // Low intensity is only permitted during the transition phase.
    if (phase != 'المرحلة الانتقالية') return 'متوسط';
    final alternate = lowerIntensity == 'منخفض' ? 'متوسط' : 'منخفض';
    return ordinal.isEven ? lowerIntensity : alternate;
  }
}
