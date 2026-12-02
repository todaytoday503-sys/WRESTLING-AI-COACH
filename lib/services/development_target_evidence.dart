/// Keeps target-to-test evidence visible without converting measurements
/// into an automatic judgement about an athlete's ability.
class DevelopmentTargetEvidence {
  static List<Map<String, Object?>> forCapacity(
    Object? capacityId,
    List<Map<String, Object?>> approvedMappings,
  ) {
    if (capacityId is! int) return <Map<String, Object?>>[];
    return approvedMappings.where((mapping) =>
      mapping['capacity_id'] == capacityId &&
      (mapping['source_title']?.toString().trim().isNotEmpty ?? false) &&
      (mapping['source_page']?.toString().trim().isNotEmpty ?? false)
    ).toList(growable: false);
  }
}
