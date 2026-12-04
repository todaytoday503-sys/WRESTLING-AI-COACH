# Research extraction and library update — 4 December 2026

## Integration record

This extraction batch was reviewed against the current branch before adding records. The following eight papers were already represented in `wrestling_research_reference_seed.dart`; they were not duplicated in the bibliography:
- Bayati et al. (2025), DOI 10.1186/s13018-025-05911-z
- Bai et al. (2024), DOI 10.1016/j.heliyon.2024.e38146
- Aydin & Baş (2023), DOI 10.32706/tusbid.1301113
- Vasilescu et al. (2025), DOI 10.3390/sports13120428
- Guo & Mu (2024), DOI 10.52082/jssm.2024.455
- Ma et al. (2026), DOI 10.7717/peerj.21438
- Ojeda-Aravena et al. (2023), DOI 10.3390/sports11020033
- Francino et al. (2022), DOI 10.3390/ijerph19159325

The current exercise seeds already contain Wrestling+, neuromotor-development, mace, plyometric and ecological-dynamics records. Therefore this update does not copy those drills a second time. It adds six distinct, structured entries to the unified exercise library: five grip exercises extracted from Aydin & Baş (2023), and one combined back-squat + countermovement-jump protocol from Ma et al. (2026).

## Newly integrated entries

### Aydin & Baş (2023): specialized grip training, male wrestlers aged 13–17

Sample: 40 male wrestlers aged 13–17, experimental and control groups of 20 each. The intervention added specialized grip training on Monday, Wednesday and Friday for eight weeks (24 sessions) to normal training.

Table 1 reports:
| Exercise | Table 1 dose |
|---|---:|
| Crush grip | 4 × 15 |
| Pinch grip | 4 × 30 seconds |
| Support grip | 4 × 30 seconds |
| Wrist roller | 4 × 15 |
| Towel curl | 4 × 15 |

**Important source conflict:** the article prose describes five stations and five sets of 15 repetitions, while Table 1 lists four sets and timed holds for two exercises. The article does not resolve this discrepancy. The five new library cards retain Table 1 values while explicitly flagging the conflict. Load, progression, rest intervals, exact apparatus and detailed exercise instructions are not reported; these fields are not fabricated. Grip strength was assessed with a digital dynamometer, recording the best of three attempts per hand. The experimental group showed greater mean gains than control.

DOI: https://doi.org/10.32706/tusbid.1301113

### Ma et al. (2026): complex training in national-level wrestlers

Sample: 16 highly trained male Chinese-style wrestlers. Eight-week lower-body complex training, twice weekly, with intensity progression from 70% to 85% 1RM. Exercise selection was back squat and countermovement jump (CMJ); total volume was 32 squat repetitions and 32 jumps per session.

- Cluster configuration: two squats, 20-second intra-pair interval, then two CMJs; repeat to complete the session volume.
- Traditional configuration: eight consecutive squats, 20-second transition, then eight CMJs; repeat to complete the volume.
- Rest between complex sets: four minutes.

Both configurations improved back-squat 1RM; no clear between-group superiority was found. The sample is adult/highly trained and the protocol must not be assigned automatically to young wrestlers. The study does not justify inventing a week-by-week percentage schedule beyond its reported 70–85% progression.

DOI: https://doi.org/10.7717/peerj.21438

## Other full-text protocol extractions retained as evidence notes

### Bayati et al. (2025): Wrestling+ injury-prevention warm-up
80 freestyle wrestlers aged 16–17; 20-minute warm-up, three times weekly, over 24 weeks, replacing the usual warm-up. The intervention had three successive eight-week levels. It included partner hand pulls/pushes, balance, trunk/leg activities, controlled wrestling stance and pummeling. The paper reported fewer injuries in the intervention group and a 58% reduction in overall injury incidence density in the per-protocol analysis. This is direct evidence for the sampled age/style only. Partner neck-resistance and bridge tasks are safety-sensitive and must not be assigned automatically.

DOI: https://doi.org/10.1186/s13018-025-05911-z

### Vasilescu et al. (2025): neuromotor program for Greco-Roman wrestlers aged 10–12
28 athletes, 14 per group, intervention lasting 17 months, three sessions weekly. The paper includes plyometric drills, bodyweight strength and wrestling-specific tasks. Extracted session examples include guard-stance jumps (3×10), drop jumps (3×8), lateral jumps followed by penetration steps (3×6 each side), partner squats (3×10), dummy lifts (3×6), belt-grip throws (4×5 in one session and 3×5 in another), low-stance penetration (3×8), medicine-ball vertical throws (3×8), and rotational medicine-ball throws (3×8 per side). These are reported table prescriptions; the article does not provide a complete week-by-week load progression. The existing seed contains related drills; do not duplicate them.

DOI: https://doi.org/10.3390/sports13120428

### Guo & Mu (2024): short sprint interval training
30 young male freestyle wrestlers at collegiate national level; seven weeks, three times weekly, in addition to wrestling practice. Five-second all-out sprints were followed by 15 seconds of self-paced jogging/walking, four sets, with three minutes active recovery between sets. Progressive group increased repetitions per set from six in week one by one per week to 12 in week seven; non-progressive group used nine repetitions per set. The sample's average age was around 19.5–19.9 years; not a default youth prescription.

DOI: https://doi.org/10.52082/jssm.2024.455

### Francino et al. (2022): six-week in-season multi-component program
13 international-level wrestlers, seven female. Reported physical components included 30 minutes moderate running; short HIIT 6×10 seconds with one-minute rest; long HIIT 6×1 minute at 100% maximal aerobic velocity with three-minute rest; SIT 4×6 seconds with three-minute rest; maximal strength 5×2 at 90% 1RM with three-minute rest; strength endurance 4×12 at 60% 1RM with two-minute rest; and weightlifting power 4×4 at 85% 1RM with three-minute rest. The paper's stated 36 weekly hours do not reconcile with its weekly minute totals; the inconsistency must remain visible. It does not list specific exercises for the strength/power blocks.

DOI: https://doi.org/10.3390/ijerph19159325

### Bai et al. (2024): drop-jump heights
40 elite adult female Chinese wrestlers; eight weeks, three sessions weekly. Heights compared: 20, 40, 60 and 80 cm. The paper describes 5 sets with weekly repetition progression across the intervention and 120-second inter-set recovery. This is adult elite evidence and must not be assigned automatically to youth. Existing exercise seed record retained; no duplicate added.

DOI: https://doi.org/10.1016/j.heliyon.2024.e38146

### Ojeda-Aravena et al. (2023): systematic review and meta-analysis
12 combat-sport studies, 292 athletes across wrestling and other combat sports. Plyometric-jump programs were commonly 4–12 weeks and two to three sessions weekly, with small-to-moderate improvements in selected fitness outcomes. Evidence certainty ranged low to moderate; this does not establish one optimal wrestling-specific dose.

DOI: https://doi.org/10.3390/sports11020033

## App integration rules
- New records are source-linked and carry sample age/style, source page, reported dose and safety notes.
- Where the paper does not report load, rest, progression or technique, the app says "not reported" rather than inventing values.
- Conflicting source values remain explicitly flagged.
- Adult elite protocols are not eligible as default youth recommendations.
- Ecological-dynamics tasks remain coach-designed adaptations, not falsely labelled as tested exercise interventions.
- The six new records are included in the unified seed and protected by the exercise-library tests.
