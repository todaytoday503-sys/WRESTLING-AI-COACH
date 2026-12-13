/// Provisional Mamdani fuzzy controller. Boundaries/rules require expert
/// review and empirical validation before operational coaching use.
enum FuzzyLevel { low, medium, high }
enum LoadRecommendation { reduceGreatly, reduce, maintain, increaseSlightly }
enum PainLevel { none, mild, moderate, severe, reported }

class FuzzyLoadInput {
  const FuzzyLoadInput({required this.rpe, required this.fatigue,
    required this.recovery, this.pain = PainLevel.none});
  final double rpe;       // Session RPE: 0..10
  final double fatigue;   // Perceived fatigue: 0..10
  final double recovery;  // Perceived recovery/readiness: 0..10
  final PainLevel pain;   // Independent safety override
}
class FuzzyRuleTrace {
  const FuzzyRuleTrace({required this.ruleLabel, required this.activation, required this.consequent});
  final String ruleLabel;
  final double activation;
  final String consequent;
}
class FuzzyLoadResult {
  const FuzzyLoadResult({required this.recommendation, required this.outputScore,
    required this.explanation, required this.isSafetyHold, this.ruleTrace = const []});
  final LoadRecommendation recommendation;
  final double outputScore; // Provisional centroid on -2..+1
  final String explanation;
  final bool isSafetyHold;
  final List<FuzzyRuleTrace> ruleTrace;
}
class _Rule {
  const _Rule(this.r, this.f, this.c, this.output);
  final FuzzyLevel r, f, c;
  final double output;
}
enum _Axis { rpe, fatigue, recovery }

/// Sugeno inference: product conjunction and weighted-average defuzzification.
class FuzzyTrainingLoadEngine {
  const FuzzyTrainingLoadEngine();

  FuzzyLoadResult assess(FuzzyLoadInput input) {
    for (final v in [input.rpe, input.fatigue, input.recovery]) {
      if (!v.isFinite || v < 0 || v > 10) {
        throw ArgumentError('RPE, fatigue and recovery must be between 0 and 10.');
      }
    }
    switch (input.pain) {
      case PainLevel.severe:
        return const FuzzyLoadResult(recommendation: LoadRecommendation.reduceGreatly,
          outputScore: -2, explanation: 'إيقاف التوصية الآلية وطلب تقييم مناسب بسبب الألم الشديد.',
          isSafetyHold: true);
      case PainLevel.moderate:
        return const FuzzyLoadResult(recommendation: LoadRecommendation.reduce,
          outputScore: -1, explanation: 'لا تُرفع الشدة؛ يلزم تقييم الألم قبل اعتماد الوحدة التالية.',
          isSafetyHold: true);
      case PainLevel.mild:
        return const FuzzyLoadResult(recommendation: LoadRecommendation.maintain,
          outputScore: 0, explanation: 'تنبيه ألم: لا تُرفع الشدة آليًا وتُراجع الحالة.',
          isSafetyHold: true);
      case PainLevel.reported:
        return const FuzzyLoadResult(recommendation: LoadRecommendation.maintain,
          outputScore: 0, explanation: 'تم تسجيل ألم؛ أُوقفت توصية تغيير الحمل آليًا لحين مراجعة المدرب للحالة.',
          isSafetyHold: true);
      case PainLevel.none: break;
    }

    // Zero-order Sugeno inference: product conjunction and weighted average.
    // Dense-grid checks showed ordinally monotonic recommendations with this
    // formulation; the previous max/centroid aggregation had reversals.
    var weightedOutput = 0.0;
    var totalActivation = 0.0;
    final trace = <FuzzyRuleTrace>[];
    for (final rule in _rules()) {
      final rMembership = _membership(input.rpe, rule.r, _Axis.rpe);
      final fMembership = _membership(input.fatigue, rule.f, _Axis.fatigue);
      final cMembership = _membership(input.recovery, rule.c, _Axis.recovery);
      final strength = rMembership * fMembership * cMembership;
      if (strength == 0) continue;
      weightedOutput += strength * rule.output;
      totalActivation += strength;
      trace.add(FuzzyRuleTrace(
        ruleLabel: 'RPE ' + _levelAr(rule.r) + ' AND التعب ' + _levelAr(rule.f) + ' AND الاستعداد ' + _levelAr(rule.c),
        activation: strength,
        consequent: _consequentAr(rule.output),
      ));
    }
    final score = totalActivation == 0 ? 0.0 : weightedOutput / totalActivation;
    // Avoid floating-point noise reversing a category at exact thresholds.
    const epsilon = 1e-9;
    final rec = score < -1.25 - epsilon ? LoadRecommendation.reduceGreatly
      : score < -.25 - epsilon ? LoadRecommendation.reduce
      : score < .55 - epsilon ? LoadRecommendation.maintain
      : LoadRecommendation.increaseSlightly;
    return FuzzyLoadResult(recommendation: rec, outputScore: score,
      explanation: _explain(rec), isSafetyHold: false,
      ruleTrace: List.unmodifiable(trace..sort((a, b) => b.activation.compareTo(a.activation))));
  }

  static List<_Rule> _rules() {
    final result = <_Rule>[];
    for (final r in FuzzyLevel.values) {
      for (final f in FuzzyLevel.values) {
        for (final c in FuzzyLevel.values) {
          final burden = _rank(r) + _rank(f) + (2 - _rank(c));
          final output = burden >= 6 ? -2.0 : burden >= 4 ? -1.0
            : burden <= 1 ? 1.0 : 0.0;
          result.add(_Rule(r, f, c, output));
        }
      }
    }
    return result; // 3 x 3 x 3 = 27 initial rules
  }
  static String _levelAr(FuzzyLevel x) => switch (x) {
    FuzzyLevel.low => 'منخفض', FuzzyLevel.medium => 'متوسط', FuzzyLevel.high => 'مرتفع' };
  static String _consequentAr(double output) => switch (output) {
    -2.0 => 'خفض كبير للحمل', -1.0 => 'خفض الحمل', 0.0 => 'تثبيت الحمل', _ => 'زيادة طفيفة مقترحة' };
  static int _rank(FuzzyLevel x) => switch (x) {
    FuzzyLevel.low => 0, FuzzyLevel.medium => 1, FuzzyLevel.high => 2 };
  static double _membership(double x, FuzzyLevel level, _Axis axis) {
    final p = switch ((axis, level)) {
      (_Axis.rpe, FuzzyLevel.low) => (0.0,0.0,3.0,5.0),
      (_Axis.rpe, FuzzyLevel.medium) => (3.0,5.0,6.5,8.0),
      (_Axis.rpe, FuzzyLevel.high) => (6.0,8.0,10.0,10.0),
      (_, FuzzyLevel.low) => (0.0,0.0,2.0,4.0),
      (_, FuzzyLevel.medium) => (2.0,4.5,6.0,8.0),
      (_, FuzzyLevel.high) => (6.0,8.0,10.0,10.0),
    };
    final a=p.$1,b=p.$2,c=p.$3,d=p.$4;
    if (x<a || x>d) return 0;
    if (x>=b && x<=c) return 1;
    if (x<b) return b==a ? 1 : (x-a)/(b-a);
    return d==c ? 1 : (d-x)/(d-c);
  }
  static double _outMf(double x, double center) {
    final d=(x-center).abs(); return d>=1 ? 0 : 1-d;
  }
  static double _min(double a,double b)=>a<b?a:b;
  static double _min3(double a,double b,double c)=>_min(_min(a,b),c);
  static String _explain(LoadRecommendation r)=>switch(r) {
    LoadRecommendation.reduceGreatly=>'توصية أولية بخفض كبير للحمل التالي.',
    LoadRecommendation.reduce=>'توصية أولية بخفض الحمل التالي.',
    LoadRecommendation.maintain=>'توصية أولية بالإبقاء على الحمل دون زيادة.',
    LoadRecommendation.increaseSlightly=>'توصية أولية بزيادة طفيفة بعد مراجعة المدرب.',
  };
}
