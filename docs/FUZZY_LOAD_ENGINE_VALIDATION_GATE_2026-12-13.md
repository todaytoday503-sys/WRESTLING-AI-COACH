# Fuzzy Load Engine — Validation Gate (2026-12-13)

## Purpose
This note defines the validation gate for the provisional Sugeno fuzzy controller in `lib/services/fuzzy_training_load_engine.dart`. It is an engineering review, not evidence that the current membership functions or rules are physiologically validated for youth wrestlers.

## Current implementation facts
- Inputs: session RPE, perceived fatigue, perceived recovery/readiness (each normalized to 0–10), plus an independent pain override.
- Inference: product conjunction and weighted-average (zero-order Sugeno) defuzzification. This replaced the earlier max/centroid aggregation after grid probing exposed non-monotonic recommendation reversals.
- Rule base: 3 × 3 × 3 = 27 combinations of low/medium/high memberships.
- Consequents are generated from an ordinal burden formula using the three input categories. A small numerical epsilon is applied at recommendation thresholds to avoid floating-point boundary flips.
- Any reported pain is a conservative hold; missing pre-session readiness blocks an increase suggestion.
- Five-point questionnaire responses are linearly mapped to 0–10 for software compatibility. This is a normalization convention, not a validated clinical or sport-specific scale conversion.

## Important limitation
The current tests establish input validation, deterministic output, bounded weighted-average values, inspectable rule traces, pain overrides, the missing-readiness guard, and ordinal recommendation monotonicity on the tested 0.25 lattice. They do **not** establish:
1. monotonic consistency over the full continuous input domain; current automated checks cover the tested 0.25 lattice, not every possible input value;
2. calibration against expert-labelled wrestler cases;
3. predictive validity for injury, maladaptation, or performance;
4. validity of the membership boundaries or recommendation thresholds for either براعم or ناشئين;
5. that the output should be converted directly into a numerical change in training dose.

Accordingly, the output must remain a provisional decision-support suggestion. It must not autonomously prescribe a percentage, number of sets, repetitions, minutes, or intensity step.


## Longitudinal task-execution trend display (engineering status)
A separate descriptive analyzer now compares records for the same catalog exercise and the same task type. It reports quality score, valid attempt-success rate, valid appropriate-decision rate, and response latency only when at least three valid values exist for that metric. It does not combine these different metrics into one score. The UI shows the sample count per metric and keeps the historical records available for coach inspection.

The current directional thresholds (0.5 quality-score points, 5 percentage points for rates, and a 5% relative change for latency) are provisional software display heuristics only. They are not minimal clinically important differences, validated wrestling-performance thresholds, or evidence of a true adaptation. A "stable" label means only that the observed change did not cross the current display threshold. Differences in task constraints, opponent, partner resistance, recording quality, or measurement conditions can still confound the comparison.

This trend display is intentionally **not wired as an automatic input to the fuzzy load engine**. It cannot change the suggested load category, exercise dose, unit intensity, or training plan. The coach must inspect the raw records and context. Before any future decision-support integration, the metrics and thresholds require expert review and field validation, including inter-rater reliability and sensitivity to task-context differences.

## Required validation before operational reliance
1. Add a dense-grid property test over the complete 0–10 input domain for monotonic consistency, including boundary and overlap regions.
2. If any counterexamples occur, revise the membership functions/rule table and rerun the full grid; do not hide the issue with a post-hoc numeric dose adjustment.
3. Build a reviewed expert-case dataset, stratified by age category (براعم / ناشئين), experience level (مبتدئ / متوسط / متقدم), wrestling style, training phase, and session objective. Experience level is not an age category.
4. Have qualified wrestling and sports-science experts label the appropriate response (reduce / maintain / cautiously increase / hold for review) with reasons and uncertainty.
5. Report agreement, confusion matrix, sensitivity to pain/readiness omissions, and stability across input perturbations. Keep a record of membership/rule versions.
6. Only after prospective field validation should the fuzzy result be considered for integration into the load-generation engine. Coach approval remains mandatory.

## Safety and evidence policy
- Pain remains an independent safety flag and must never be averaged away by the fuzzy score.
- Missing readiness is missing information, not a neutral athlete state.
- A fuzzy output is not a scientific dose protocol. Exercise-specific doses still require a traceable direct protocol or a clearly labelled coach adaptation / experimental proposal.
- Preserve the existing exercise library and existing records; this validation work does not authorize replacement or deletion.

## Status
**Provisional / validation incomplete.** The weighted Sugeno controller now has an automated ordinal monotonicity gate on a 0.25 lattice, but the remaining expert review, calibration, and prospective validation requirements are not satisfied.
