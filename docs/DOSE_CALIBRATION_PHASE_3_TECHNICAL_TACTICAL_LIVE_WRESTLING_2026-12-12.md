# Phase 3 — Technical, Tactical and Live-Wrestling Dose Calibration
Date: 2026-12-12

## Scope
This is an evidence and data-model specification for the existing WRESTLING AI COACH HYBRID exercise library. It does not authorize a replacement library, deletion, or overwriting of existing exercise records. Changes must be additive. Age groups remain براعم and ناشئون; player experience (including متقدم) remains a separate attribute. Freestyle and Greco-Roman applicability must remain distinct.

## Evidence states
- `direct_protocol`: exact task and dose reported in a relevant source with defensible population/task match.
- `scientifically_inferred`: supported adaptation, but not the exact published protocol for this exercise/population.
- `experimental_proposed`: adjustable candidate, not established as optimal.
- `not_established`: evidence does not support a numeric prescription.

Never convert a whole-session schedule, assessment protocol, or competition outcome count into an exercise-level dose. Missing fields remain unknown/null.

## Dose models

### Technical skill
Capture: target action/phase; planned attempts; completed attempts; correct attempts; action-specific quality rubric; partner resistance (cooperative, guided/limited, progressive, live); task variability (stable, variable start, variable cue/opponent response, open/live); partner changes; feedback details only when observed or reported; time/rest only when established.

Monitoring indicators:
- completion rate = completed / planned attempts
- technical success rate = correct / completed attempts
- quality score from observable criteria
These are monitoring metrics, not universal target thresholds.

### Tactical / perceptual-cognitive scenario
Capture: tactical problem (attack, defense, counter, edge, parterre transition, score/time management); cue source; decision opportunities; appropriate/inappropriate decisions; response latency only when measured; successful execution following a decision; task constraints (start position, permitted actions, scoring rule, space, time, partner role/resistance, information available); task openness (closed → semi-open → open).

Monitoring indicators:
- decision accuracy = appropriate decisions / opportunities
- action conversion = successful executions / appropriate decisions
Do not equate video recognition with live-action transfer.

### Live wrestling / situational bouts
Capture: bout duration; number of bouts; active work and recovery when known; task type (positional, constrained situation, situational bout, full bout); coach-rated competitive pressure when objective measures are unavailable; rules/constraints; partner compatibility (size/weight/experience/style); tactical objective; contact and safety notes.

Do not infer an optimal work:rest ratio from match duration. A benchmark/test bout is not automatically a training prescription.

## Proposed progression (not a universal protocol)
1. Stable cooperative execution.
2. Variable starts/cues with controlled resistance.
3. Opponent response and choice among a small action set.
4. Constrained live situation with a clear tactical objective.
5. More open live situation / transfer task.

Progress only while quality and safety are maintained. Regress by simplifying cues, reducing resistance, narrowing action options, shortening exposure, or returning to stable starts. Individualize by age, maturation when available, training age, experience, skill competence, style, and athlete response. The label متقدم alone must not trigger harder contact or maximal exposure.

## Reviewed evidence and limits
- Melki & Bouzid (2023), DOI 10.15561/26649837.2023.0204: the study describes 12 lessons over 4 weeks, twice weekly, 60 min/lesson, and benchmark 1v1 bouts; however, the full-text extraction reports participants averaged about 18.5–18.6 years, so this is not direct evidence for براعم or younger ناشئون. Bout duration is inconsistent across sections and comparative attack-count findings conflict across the abstract, results and discussion. Treat as older-student game-based teaching context, not a youth drill-dose source.
- Fathi (2016), no DOI; https://www.semanticscholar.org/paper/87fb4c421222e65aba5e5817f2ed8035216d8a08: 80 novices unfamiliar with wrestling techniques, divided into child/teenager and blocked/random-practice groups. Three techniques were taught over three sessions. Blocked practice used 24 repetitions per technique per session; random practice used 8 repetitions per technique per session in randomized order. Retention/transfer were tested after 24 hours; random practice performed better for duck-under and rear throw. Exact ages, sex, style and competitive level were not reported; no partner resistance or live-bout dose was specified. This is a practice-organization comparison, not a universal repetition prescription.
- Ogar & Shevchenko (2021), DOI 10.15391/ed.2021-4.05: 16 boys aged 8–9 in their first year of initial freestyle training. The intervention combined technical elements with games, preparatory/special exercises and coordination-complexity variation; frequency, session duration and repetitions were not reported. Supports age-relevant task-design context, not a numeric dose.
- Ogar & Sereda (2019), DOI 10.15391/ed.2019-4.07: cadet freestyle match actions were classified into low, moderate and high intensity using observable action criteria. The reported time shares are competition observations, not target training distributions.
- Melki et al. (2024), DOI 10.15391/snsv.2024-3.007: mean age about 12.4 years; abstract reports 63 total participants but only two groups of 18, an unresolved sample-accounting inconsistency. It describes three 75-minute sessions over four weeks, without clarity whether three sessions total or weekly; warm-up duration, repetitions, resistance and style were not specified. Treat as preliminary context, not a drill-level dose.
- Isaev et al. (2016), DOI 10.1016/j.sbspro.2016.10.191: junior wrestling anticipation training used video-based simulated wrestling situations and multiple-choice responses; errors and decision time were outcomes. Supports defined decision-accuracy/response-time measures, not live drill sets/reps.
- Hassan (2025), DOI 10.52188/ijpess.v5i4.1473: 32 male novice Greco-Roman wrestlers aged 12–14; 8 weeks, 3 sessions/week, 90 min/session; eye-tracking/perceptual-cognitive tasks integrated into conventional wrestling. Component minutes/repetitions not separately quantified; the 10–15 min coaching recommendation is not the delivered experimental dose.
- Vasilescu et al. (2023), DOI 10.18662/rrem/15.4/796: 18 advanced junior Greco-Roman wrestlers aged 15–17; qualitative practice design includes partner/start-position variation, progressive opposition and video/biomechanical feedback. Six instructional sessions are reported ambiguously; duration, sets, reps and rest are not reported.
- Karavelioğlu et al. (2026), DOI 10.15314/tsed.1743497: 42 boys aged 10–12 new to wrestling; 8 weeks, 3 sessions/week, about 60 min/session; game-based and partner activities. Drill-level sets/reps/rest and detailed progression are not reported.
- Woods et al. (2022), DOI 10.3389/fspor.2022.957086: broader sport-practice review supports manipulating player, task and environmental constraints to create representative problems and appropriately scaled challenge; not a wrestling-specific numeric dose.
- Wrestling Canada Lutte (2015) LTAD manual discusses decision training and game-based practice as practitioner guidance, not a controlled dose trial.

## Implementation update — 2026-12-13
The task-execution capture path has been extended additively (database schema v48) to record the following only when observed or measured:
- task openness (closed, semi-open, open);
- cue source and measured response latency in milliseconds;
- situational bout type (positional, constrained, situational, full bout);
- partner compatibility notes (weight, experience, style);
- coach-rated competitive pressure on a 1–5 descriptive scale;
- tactical objective for the scenario or bout.

These fields are nullable and do not create a numeric training dose. Response latency is not inferred when it has not been measured. Competitive pressure is a coach observation, not a physiological intensity metric. The existing technical attempts, tactical decision opportunities, and live-bout duration/count/recovery fields remain distinct. Database migration and validation tests were added; CI verification is required before treating the change as build-complete.

## Proposed nullable metadata additions
Add only applicable fields to existing records:
- `dose_model`: technical_skill | tactical_scenario | live_wrestling | mixed
- `attempts_or_opportunities`
- `correct_attempts` / `decision_successes`
- `quality_criteria` / `rubric`
- `partner_resistance`
- `task_variability` / `openness`
- `constraints`
- `bout_duration` / `bout_count` / `recovery_duration`
- `progression_criteria` / `regression_criteria`
- `evidence_status` / `evidence_note`
- source reference, population match, style, age, sex, experience and exact source location.

Do not force irrelevant fields onto every record. Attempt-based tasks should not be assigned artificial durations; bout tasks should not be converted into repetitions without a defensible reason.

## Safety and validation
- Do not continue when technical execution degrades under fatigue.
- Partner resistance/contact must suit athlete and task; use controlled resistance before open opposition.
- Do not use neck bridges, dangerous head/neck loading, or unqualified partner-load tasks as generic progressions.
- Partner matching and coach supervision are required considerations for youth.
- Do not label a dose `direct_protocol` without exact task and population matching.

## Next implementation steps
1. Audit existing skill/tactical/live-wrestling records and map each to a dose model without rewriting descriptions.
2. Add nullable fields and render only relevant dimensions in the coach-guided and advanced paths.
3. Keep technical-quality and tactical-decision indicators separate from the unified RPE/fatigue/pain/recovery monitoring area.
4. Reconcile unit time only for tasks with established time prescriptions; do not impose artificial time on attempt-based tasks.
5. Add evidence-linked tests and prevent claims beyond the evidence state.

## References
Hassan, M. I. (2025). Effects of Eye-Tracking Learning on Ground Pinning and Throw Defense Skills in Novice Greco-Roman Wrestlers. *Indonesian Journal of Physical Education and Sport Science*. https://doi.org/10.52188/ijpess.v5i4.1473

Isaev, A. V., Korshunov, A. V., Leonov, S. V., Sanoyan, T. R., & Veraksa, A. (2016). Quantitative and Qualitative Indicators of Developing Anticipation Skills in Junior Wrestling Athletes. *Procedia - Social and Behavioral Sciences, 233*, 186–191. https://doi.org/10.1016/j.sbspro.2016.10.191

Karavelioğlu, M., Aydın, S., & Hadi, G. (2026). An Investigation of Motor Development in 10–12 Year Old Children New to Wrestling: A Controlled Intervention Study. https://doi.org/10.15314/tsed.1743497

Melki, H., & Bouzid, M. S. (2023). Teaching wrestling at school: proposal of a new pedagogical approach based on games for learning of technical moves. *Physical Education of Students*. https://doi.org/10.15561/26649837.2023.0204

Vasilescu, F., Leonte, N., & Popescu, O. (2023). Optimising the Competitive Performance of Junior Greco-Roman Wrestlers by Consolidating and Improving Their Takedown Techniques. https://doi.org/10.18662/rrem/15.4/796

Woods, C. T., et al. (2022). The Practice Environment—How Coaches May Promote Athlete Learning. *Frontiers in Sports and Active Living*. https://doi.org/10.3389/fspor.2022.957086

Wrestling Canada Lutte. (2015). *Long-Term Athlete Development Manual*.
