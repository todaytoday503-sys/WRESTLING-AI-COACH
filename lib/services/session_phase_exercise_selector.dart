/// Selects existing, age/style-eligible library entries for the opening and closing
/// phases of a wrestling unit. These keys identify roles; they do not alter the
/// source exercise records or imply that their doses are directly validated.
class SessionPhaseExerciseSelector {
  static const Set<String> _warmupMobilityKeys = {
    'WAC-EX-227', // dynamic hip and shoulder mobility
    'WAC-EX-232', // scapular and arm mobility
  };

  static const Set<String> _warmupWrestlingKeys = {
    'WAC-EX-081', // forward/back stance movement
    'WAC-EX-082', // lateral stance movement
    'WAC-EX-083', // movement around partner in stance
  };

  static const String _cooldownBreathingKey = 'WAC-EX-230';
  static const String _cooldownMobilityKey = 'WAC-EX-231';

  static List<Map<String, Object?>> _available(
    List<Map<String, Object?>> eligibleExercises,
    Set<String> keys,
  ) {
    final byKey = <String, Map<String, Object?>>{
      for (final exercise in eligibleExercises)
        if (exercise['catalog_key'] != null)
          exercise['catalog_key'].toString(): exercise,
    };
    return keys
        .where(byKey.containsKey)
        .map((key) => byKey[key]!)
        .toList()
      ..sort((a, b) => a['catalog_key'].toString()
          .compareTo(b['catalog_key'].toString()));
  }

  static List<Map<String, Object?>> selectWarmupMobility(
    List<Map<String, Object?>> eligibleExercises, {
    required int sessionNumber,
  }) {
    final mobility = _available(eligibleExercises, _warmupMobilityKeys);
    if (mobility.isEmpty) return const [];
    return [mobility[sessionNumber % mobility.length]];
  }

  static List<Map<String, Object?>> selectWarmupWrestlingMovement(
    List<Map<String, Object?>> eligibleExercises, {
    required int sessionNumber,
  }) {
    final wrestling = _available(eligibleExercises, _warmupWrestlingKeys);
    if (wrestling.isEmpty) return const [];
    return [wrestling[sessionNumber % wrestling.length]];
  }

  static List<Map<String, Object?>> selectWarmup(
    List<Map<String, Object?>> eligibleExercises, {
    required int sessionNumber,
  }) {
    final mobility = selectWarmupMobility(eligibleExercises, sessionNumber: sessionNumber);
    final wrestling = selectWarmupWrestlingMovement(eligibleExercises, sessionNumber: sessionNumber);
    if (mobility.isEmpty || wrestling.isEmpty) return const [];
    return [...mobility, ...wrestling];
  }

  static List<Map<String, Object?>> selectCooldown(
    List<Map<String, Object?>> eligibleExercises, {
    required int cooldownSeconds,
  }) {
    final byKey = <String, Map<String, Object?>>{
      for (final exercise in eligibleExercises)
        if (exercise['catalog_key'] != null)
          exercise['catalog_key'].toString(): exercise,
    };
    final breathing = byKey[_cooldownBreathingKey];
    final mobility = byKey[_cooldownMobilityKey];
    if (breathing == null && mobility == null) return const [];
    if (breathing == null) return [mobility!];
    // For longer closing sections, pair breathing/recovery with gentle mobility.
    if (cooldownSeconds >= 360 && mobility != null) {
      return [breathing, mobility];
    }
    return [breathing];
  }
}
