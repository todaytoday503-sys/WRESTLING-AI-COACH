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

  static const Set<String> _warmupHeatKeys = {
    'WAC-WC-001', 'WAC-WC-002', 'WAC-WC-003',
    'WAC-WC-004', 'WAC-WC-005', 'WAC-WC-006',
  };
  static const Set<String> _warmupJointKeys = {
    'WAC-WC-007', 'WAC-WC-008', 'WAC-WC-009', 'WAC-WC-010',
    'WAC-WC-011', 'WAC-WC-012', 'WAC-WC-013', 'WAC-WC-014',
  };
  static const Set<String> _warmupDynamicKeys = {
    'WAC-WC-015', 'WAC-WC-016', 'WAC-WC-017', 'WAC-WC-018',
    'WAC-WC-019', 'WAC-WC-020', 'WAC-WC-021', 'WAC-WC-022',
  };
  static const Set<String> _warmupActivationKeys = {
    'WAC-WC-023', 'WAC-WC-024', 'WAC-WC-025',
  };
  static const Set<String> _warmupSpecificKeys = {
    'WAC-WC-027', 'WAC-WC-028', 'WAC-WC-029', 'WAC-WC-030',
  };
  static const Set<String> _cooldownActiveKeys = {'WAC-WC-031', 'WAC-WC-032'};
  static const Set<String> _cooldownStretchKeys = {
    'WAC-WC-035', 'WAC-WC-036', 'WAC-WC-037', 'WAC-WC-038',
    'WAC-WC-039', 'WAC-WC-040', 'WAC-WC-041', 'WAC-WC-042',
    'WAC-WC-043', 'WAC-WC-044', 'WAC-WC-045', 'WAC-WC-046',
    'WAC-WC-047', 'WAC-WC-050',
  };

  static Map<String, Object?>? _rotating(
    List<Map<String, Object?>> eligibleExercises,
    Set<String> keys,
    int sessionNumber,
  ) {
    final available = _available(eligibleExercises, keys);
    if (available.isEmpty) return null;
    return available[sessionNumber % available.length];
  }

  /// Returns a progressive sequence: heat, joint mobility, dynamic movement,
  /// and low-load muscle activation. The wrestling-specific stage is separate.
  static List<Map<String, Object?>> selectWarmupPreparation(
    List<Map<String, Object?>> eligibleExercises, {
    required int sessionNumber,
  }) {
    final groups = [
      _rotating(eligibleExercises, _warmupHeatKeys, sessionNumber),
      _rotating(eligibleExercises, _warmupJointKeys, sessionNumber),
      _rotating(eligibleExercises, _warmupDynamicKeys, sessionNumber),
      _rotating(eligibleExercises, _warmupActivationKeys, sessionNumber),
    ].whereType<Map<String, Object?>>().toList();
    if (groups.isNotEmpty) return groups;
    return selectWarmupMobility(eligibleExercises, sessionNumber: sessionNumber);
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
    final wrestling = _available(eligibleExercises, _warmupSpecificKeys);
    if (wrestling.isNotEmpty) {
      return [wrestling[sessionNumber % wrestling.length]];
    }
    final legacy = _available(eligibleExercises, _warmupWrestlingKeys);
    if (legacy.isEmpty) return const [];
    return [legacy[sessionNumber % legacy.length]];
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
    int sessionNumber = 0,
  }) {
    final active = _available(eligibleExercises, _cooldownActiveKeys);
    if (active.isNotEmpty) {
      final stretch = _available(eligibleExercises, _cooldownStretchKeys);
      final breathing = _rotating(
        eligibleExercises, const {'WAC-WC-033'}, sessionNumber);
      final relaxation = _rotating(
        eligibleExercises, const {'WAC-WC-049'}, sessionNumber);
      final selected = <Map<String, Object?>>[
        active[sessionNumber % active.length],
        if (stretch.isNotEmpty) stretch[sessionNumber % stretch.length],
        if (breathing != null) breathing,
        if (relaxation != null) relaxation,
      ];
      return selected;
    }
    final byKey = <String, Map<String, Object?>>{
      for (final exercise in eligibleExercises)
        if (exercise['catalog_key'] != null)
          exercise['catalog_key'].toString(): exercise,
    };
    final breathing = byKey[_cooldownBreathingKey];
    final mobility = byKey[_cooldownMobilityKey];
    if (breathing == null && mobility == null) return const [];
    if (breathing == null) return [mobility!];
    if (cooldownSeconds >= 360 && mobility != null) {
      return [breathing, mobility];
    }
    return [breathing];
  }
}
