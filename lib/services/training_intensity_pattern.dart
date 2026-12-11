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

    // Transitional phase prioritizes recovery; no high-load session is forced.
    if (phase == 'المرحلة الانتقالية') {
      if (unitIndex == 0) return 'خفيف';
      return unitIndex == sessionsPerWeek - 1 ? 'راحة إيجابية' : low;
    }

    // A short week cannot safely be forced to contain every load grade.
    if (sessionsPerWeek == 1) return low;
    if (sessionsPerWeek == 2) {
      return unitIndex == 0 ? low : 'راحة إيجابية';
    }

    // Weekly wave: lower -> high -> lower -> optional separated high ->
    // light -> optional lower -> active recovery. No adjacent high sessions.
    final recoveryIndex = sessionsPerWeek - 1;
    if (unitIndex == recoveryIndex) return 'راحة إيجابية';

    final allowsSecondHigh = sessionsPerWeek >= 5 &&
        (phase == 'الإعداد الخاص' || phase == 'ما قبل المنافسات');
    switch (unitIndex) {
      case 0:
        return low;
      case 1:
        return high;
      case 2:
        return low;
      case 3:
        return allowsSecondHigh ? high : low;
      case 4:
        return 'خفيف';
      case 5:
        return low;
      default:
        return low;
    }
  }

  /// Builds a weekly pattern for the coach-selected control mode.
  static List<String> weekPattern({
    required String mode,
    required String higherIntensity,
    required String lowerIntensity,
    required int sessionsPerWeek,
    required String phase,
    String guidedPattern = 'تموج تلقائي',
    int weekNumber = 0,
    Map<String, String> manualIntensities = const <String, String>{},
  }) {
    final automatic = List<String>.generate(
      sessionsPerWeek,
      (index) => intensityFor(
        higherIntensity: higherIntensity,
        lowerIntensity: lowerIntensity,
        unitIndex: index,
        sessionsPerWeek: sessionsPerWeek,
        phase: phase,
      ),
    );
    if (mode == 'تلقائي ذكي') return automatic;
    if (mode == 'موجّه') {
      if (phase == 'المرحلة الانتقالية') return automatic;
      final ratios = <String, List<int>>{
        '1:1': [1, 1],
        '1:2': [1, 2],
        '1:3': [1, 3],
        '2:1': [2, 1],
      };
      final ratio = ratios[guidedPattern];
      if (ratio != null) {
        final lowCount = ratio[0];
        final highCount = ratio[1];
        final cycleLength = lowCount + highCount;
        final low = lowerIntensity == 'منخفض' ? 'خفيف' : lowerIntensity;
        final high = higherIntensity == 'عالي' ? 'أقل من الأقصى' : higherIntensity;
        return List<String>.generate(sessionsPerWeek, (index) {
          final position = index % cycleLength;
          final highBefore = ((position + 1) * highCount ~/ cycleLength);
          final highThrough = ((position + 2) * highCount ~/ cycleLength);
          return highThrough > highBefore ? high : low;
        });
      }
      if (guidedPattern == 'مرتفعان منفصلان' && sessionsPerWeek >= 5) {
        return List<String>.generate(sessionsPerWeek, (index) {
          if (index == sessionsPerWeek - 1) return 'راحة إيجابية';
          if (index == 1 || index == 3) return higherIntensity == 'عالي' ? 'أقل من الأقصى' : higherIntensity;
          if (index == 0 || index == 2) return lowerIntensity == 'منخفض' ? 'خفيف' : lowerIntensity;
          return 'خفيف';
        });
      }
      return automatic;
    }
    if (mode == 'يدوي') {
      return List<String>.generate(
        sessionsPerWeek,
        (index) => manualIntensities['$weekNumber-$index'] ?? automatic[index],
      );
    }
    throw ArgumentError.value(mode, 'mode');
  }

  /// Reports potentially conflicting coach-authored load sequences.
  static List<String> validateWeek(List<String> pattern) {
    final warnings = <String>[];
    for (var i = 1; i < pattern.length; i++) {
      final previousHigh = pattern[i - 1] == 'أقل من الأقصى' || pattern[i - 1] == 'أقصى';
      final currentHigh = pattern[i] == 'أقل من الأقصى' || pattern[i] == 'أقصى';
      if (previousHigh && currentHigh) {
        warnings.add('الوحدتان ${i} و${i + 1} مرتفعتا الحمل ومتتاليتان؛ راجع التوزيع والاستشفاء.');
      }
    }
    if (pattern.isNotEmpty && pattern.last != 'راحة إيجابية' &&
        pattern.last != 'خفيف') {
      warnings.add('الوحدة الأخيرة ليست خفيفة أو استشفاءً إيجابيًا؛ راجع ملاءمة نهاية الأسبوع.');
    }
    return warnings;
  }

}
