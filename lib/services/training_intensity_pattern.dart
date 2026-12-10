/// Weekly undulating-load organizer informed by the uploaded training textbook.
/// The wave is a planning scaffold, not an automatic prescription of wrestling dose.
/// It avoids placing two high-load sessions consecutively and reserves the final
/// weekly session for active recovery when the weekly schedule allows it.
class TrainingIntensityPattern {
  static String intensityFor({
    required String higherIntensity,
    required String lowerIntensity,
    required int unitIndex,
    required int sessionsPerWeek,
    required String phase,
  }) {
    if (!const ['عالي', 'أقل من الأقصى', 'أقصى'].contains(higherIntensity)) {
      throw ArgumentError.value(higherIntensity, 'higherIntensity');
    }
    if (!const ['متوسط', 'منخفض', 'خفيف', 'راحة إيجابية'].contains(lowerIntensity)) {
      throw ArgumentError.value(lowerIntensity, 'lowerIntensity');
    }
    if (unitIndex < 0 || sessionsPerWeek < 1 || sessionsPerWeek > 7 ||
        unitIndex >= sessionsPerWeek) {
      throw ArgumentError('unitIndex must identify a session in a 1–7 session week.');
    }

    final low = lowerIntensity == 'منخفض' ? 'خفيف' : lowerIntensity;
    final high = higherIntensity == 'عالي' ? 'أقل من الأقصى' : higherIntensity;

    // A short week cannot safely be forced to contain every load grade.
    // With 1–2 sessions, use conservative loading rather than force a high dose.
    if (sessionsPerWeek == 1) return low;
    if (sessionsPerWeek == 2) {
      return unitIndex == 0 ? low : 'راحة إيجابية';
    }

    // Weekly wave: medium/lower -> high -> lower -> (optional high) ->
    // light -> (optional lower) -> active recovery. No adjacent high sessions.
    final recoveryIndex = sessionsPerWeek - 1;
    if (unitIndex == recoveryIndex) return 'راحة إيجابية';

    switch (unitIndex) {
      case 0:
        return low;
      case 1:
        return high;
      case 2:
        return low;
      case 3:
        return sessionsPerWeek >= 5 ? high : low;
      case 4:
        return 'خفيف';
      case 5:
        return low;
      default:
        return low;
    }
  }
}
