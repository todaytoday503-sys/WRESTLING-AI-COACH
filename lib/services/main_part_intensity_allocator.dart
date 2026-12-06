/// Balances individual main-part drill intensity labels against the
/// target unit band using the drills' allocated work time as weights.
/// This is a transparent planning heuristic, not a physiological prescription.
class MainPartIntensityAllocator {
  static const Map<String, double> _scores = {
    'منخفض': 1,
    'متوسط': 2,
    'عالي': 3,
    'أقصى': 4,
  };

  static Map<int, String> assign(
    List<Map<String, Object?>> exercises,
    String unitIntensity,
  ) {
    final target = _scores[unitIntensity];
    if (target == null || exercises.length < 2 ||
        (unitIntensity != 'متوسط' && unitIntensity != 'عالي')) {
      return {for (final e in exercises) e['id'] as int: unitIntensity};
    }
    final lowerLabel = unitIntensity == 'عالي' ? 'متوسط' : 'منخفض';
    final upperLabel = unitIntensity == 'عالي' ? 'أقصى' : 'عالي';
    final lowerScore = _scores[lowerLabel]!;
    final upperScore = _scores[upperLabel]!;
    final weights = exercises
        .map((e) => (e['allocated_seconds'] as int?) ?? 0).toList();
    final total = weights.fold<int>(0, (a, b) => a + b);
    if (total <= 0 || exercises.length > 18) {
      return {for (final e in exercises) e['id'] as int: unitIntensity};
    }

    Map<int, String>? best;
    var bestDistance = double.infinity;
    var bestBalance = double.infinity;
    final combinations = 1 << exercises.length;
    for (var mask = 1; mask < combinations - 1; mask++) {
      var weighted = 0.0;
      var lowerTime = 0;
      for (var i = 0; i < exercises.length; i++) {
        final upper = (mask & (1 << i)) != 0;
        final weight = weights[i];
        weighted += (upper ? upperScore : lowerScore) * weight;
        if (!upper) lowerTime += weight;
      }
      final average = weighted / total;
      final matchesBand = unitIntensity == 'عالي'
          ? average >= 2.5 && average < 3.5
          : average >= 1.5 && average < 2.5;
      if (!matchesBand) continue;
      final distance = (average - target).abs();
      final balance = (lowerTime - (total - lowerTime)).abs().toDouble();
      if (distance < bestDistance ||
          (distance == bestDistance && balance < bestBalance)) {
        bestDistance = distance;
        bestBalance = balance;
        best = {
          for (var i = 0; i < exercises.length; i++)
            exercises[i]['id'] as int:
                ((mask & (1 << i)) != 0 ? upperLabel : lowerLabel),
        };
      }
    }
    return best ?? {
      for (final e in exercises) e['id'] as int: unitIntensity,
    };
  }
}
