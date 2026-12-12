# Program-level wrestling evidence sources — 2026-12-11

This register lists six program-level sources, including five source-only records newly added to the HYBRID evidence-source table by `ensureRecentProgramLevelEvidenceSources()`. They are intentionally not attached to exercise-library rows because their available protocols do not justify an exact exercise-to-dose mapping or only provide program-level information. The import is idempotent and does not modify coach-entered exercise doses.

| Source | Population | Reported program evidence | Main limitations |
|---|---|---|---|
| Francino et al. (2022), https://doi.org/10.3390/ijerph19159325 | 13 international wrestlers; 7 women; 3 Greco-Roman, 3 freestyle, 7 women's wrestling | Six-week in-season program; reported physical-conditioning doses include 5×2 at 90% 1RM, 4×12 at 60% 1RM, 4×4 at 85% 1RM, short/long HIIT and sprint intervals | Adult mixed sample; abstract weekly hours conflict with tabled weekly minutes; strength exercise names and technical drill doses not fully reported |
| Guo & Mu (2024), https://doi.org/10.52082/jssm.2024.455 | 30 male collegiate national-level freestyle wrestlers; group means around 19.5–19.9 years | 7-week SSIT; 5-s all-out running, 4 sets, 15-s self-paced recovery, 3-min active rest between sets; progressive 6–12 reps/set or fixed 9 reps/set; 3 sessions/week | No eligibility age range, sprint distance, running surface or quantified recovery pace; near-adult collegiate sample, not youth default |
| Atak et al. (2026), https://doi.org/10.1186/s13102-026-01885-5 | 32 randomized, 22 analyzed; female national-level wrestlers, eligible age 16–23 | 4-week neuromuscular balance program; 2 sets of 5 reps or 30–60 s depending on exercise; 3 days/week, ~30 min/session | Style not reported; generic dose not mapped to named exercises; rest, intensity and progression not reported |
| Esmailnezhad et al. (2024), https://doi.org/10.5604/01.3001.0054.6754 | 24 adolescent freestyle wrestlers; mean age 15.8 ± 0.8 | Wrestling+ warm-up, 3 sessions/week for 8 weeks | Abstract-level only in current retrieval; exercise sequence, sets/reps, duration, rest and intensity not available |
| Tosun et al. (2025), https://doi.org/10.3389/fphys.2025.1492446 | 26 recruited, 22 analyzed; male freestyle wrestlers; eligibility 14–16 years; at least 4 years wrestling experience | 12-week inspiratory muscle training using POWERbreathe Classic Blue; 30 repetitions at 50% MIP; 3 sessions/week (Mon/Wed/Fri), alongside wrestling 5 days/week | Small male-only freestyle sample; timing wording (1 h before and 1 h after practice) is ambiguous; no rest/set structure or session duration; no progressive overload; VO₂max estimated from Yo-Yo test; device-specific protocol, not a match to an existing library exercise |
| Turgut et al. (2025), https://doi.org/10.1177/17479541251346725 | 20 female wrestlers; mean age 17.5 ± 2.16 | Progressive core-stabilization program; 30 min/session, 3 days/week, 6 weeks | Style not reported; exact exercise names, exercise-specific sets/holds, rest and detailed progression not verified in accessible full text |

Tosun et al. is classified as a controlled intervention study, not a confirmed randomized controlled trial: although the methods describe simple random allocation, the authors acknowledge that a formal randomization procedure was not implemented.

## Implementation constraints

- Source metadata is stored separately from exercise-level dose evidence.
- No new exercise row is created and no existing exercise is renamed, deleted, or overwritten.
- Do not infer an age category from a group mean age. Preserve eligibility ranges separately from means.
- Do not transfer adult/collegiate protocols to براعم or ناشئين.
- Do not assign program-level doses to individual exercises unless the source explicitly provides the exercise identity and corresponding dose.
- Every missing field remains unknown; coach proposals must remain clearly labelled as proposals and require coach approval.

The detailed full-text extraction and source locators are maintained in the Undermind workspace evidence addendum.
