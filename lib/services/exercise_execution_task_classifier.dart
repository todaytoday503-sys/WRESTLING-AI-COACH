/// Routes selected functional wrestling tasks into the execution-monitoring
/// model only when their task description supports a technical or tactical record.
///
/// This is an explicit, reviewable catalog-key mapping. It deliberately excludes
/// general movement/conditioning tasks; technical_focus alone is not sufficient.
class ExerciseExecutionTaskClassifier {
  static const Set<String> _functionalTechnical = {
    'WAC-EX-081', // stance movement sequence
    'WAC-EX-082', // lateral stance movement
    'WAC-EX-083', // movement around partner while maintaining stance
    'WAC-EX-088', // penetration step to marker
    'WAC-EX-089', // penetration with angle change
    'WAC-EX-091', // penetration to safe finishing position
    'WAC-EX-092', // penetration and leg follow-up
    'WAC-EX-093', // head/arm position during entry
    'WAC-EX-095', // approach to clinch
    'WAC-EX-103', // head/arm tie release
    'WAC-EX-104', // wrist release and grip recovery
    'WAC-EX-105', // elbow angle in clinch
    'WAC-EX-106', // defensive step against pull
    'WAC-EX-108', // head/arm defense
    'WAC-EX-109', // lateral defense step
    'WAC-EX-110', // arm release and stance recovery
    'WAC-EX-111', // leg defense base
    'WAC-EX-112', // chest/shoulder defensive frame
    'WAC-EX-115', // angled takedown finish
    'WAC-EX-116', // takedown finish from knee position
    'WAC-EX-117', // circle around single leg
    'WAC-EX-118', // technical throw on dummy
    'WAC-EX-119', // belt-grip throw on dummy
    'WAC-EX-120', // trunk/arm coordination in throw path
  };

  static const Set<String> _functionalTactical = {
    'WAC-EX-084', // mirror partner movement
    'WAC-EX-085', // respond to an external cue
    'WAC-EX-087', // enter/exit distance while reading partner
    'WAC-EX-090', // penetration on partner cue
    'WAC-EX-096', // compete for inside/outside grip position
    'WAC-EX-097', // pummeling with changing partner response
    'WAC-EX-098', // hand-fighting and grip release
    'WAC-EX-107', // sprawl response to entry cue
    'WAC-EX-113', // defense-to-attack transition
    'WAC-EX-114', // failed-attack-to-defense transition
    'WAC-EX-121', // adapt throw direction to partner resistance
  };

  // This task is a short, constrained situational bout to a point, not merely
  // a decision drill. Keep the mapping explicit rather than inferring from words.
  static const Set<String> _situationalLiveBouts = {
    'WAC-EX-242',
  };

  static String? classify(Map<String, Object?> exercise) {
    final section = (exercise['section'] ?? '').toString().trim();
    if (section.contains('إحم') || section.contains('تهد')) return null;

    final category = (exercise['category'] ?? '').toString().trim();
    final catalogKey = (exercise['catalog_key'] ?? '').toString().trim();

    if (category == 'مهارات فنية') return 'technical_skill';
    if (category == 'تدريبات وظيفية') {
      if (_functionalTechnical.contains(catalogKey)) return 'technical_skill';
      if (_functionalTactical.contains(catalogKey)) return 'tactical_scenario';
      return null;
    }
    if (category == 'تدريبات تكتيكية') {
      if (_situationalLiveBouts.contains(catalogKey)) return 'live_wrestling';
      final name = (exercise['exercise_name'] ?? '').toString();
      final situation = (exercise['wrestling_situation'] ?? '').toString();
      final liveBout = RegExp(
        r'منازلة\s+(مفتوحة|حرة\s+مفتوحة)|منازلة\s+فعلية\s+مفتوحة|نزال\s+حي|مباراة\s+فعلية|live wrestling',
        caseSensitive: false,
      ).hasMatch('$name $situation');
      return liveBout ? 'live_wrestling' : 'tactical_scenario';
    }
    return null;
  }
}
