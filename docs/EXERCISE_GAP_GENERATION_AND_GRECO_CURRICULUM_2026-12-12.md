# Exercise gap generation and Greco-Roman curriculum additions — 2026-12-12

## Scope

This change is additive to the HYBRID development branch. It does not modify the original stable app and does not delete or replace any existing exercise-library entry.

## Missing-selection generation

- Candidate selection no longer falls back to a different exercise category when the coach has selected a specific main-section category.
- When explicit development targets are selected, a same-category exercise that does not match any selected target is not silently substituted.
- A deterministic, category-specific proposal is generated for each uncovered main-section block.
- Proposals are persisted in `generated_exercise_drafts`, not in the approved exercise catalogue.
- Once both the scientific reviewer and coach approve a draft, it is promoted into `exercise_library` with a new stable catalog key; the draft retains its review history and promoted exercise ID.
- A stable fingerprint prevents repeated generation of the same category/target/population/style/task draft.
- If no approved main-part exercise remains, program creation stops with a clear message. The coach reviews the generated draft(s), then regenerates the program after scientific review and coach approval.
- Generated drafts are labelled `experimental_proposed`; dose basis remains `not_established`. The generator does not invent a research dose.

## New Greco-Roman entries

Ten new catalog keys were added: WAC-EX-233 through WAC-EX-242. They are derived/adapted from the supplied USA Wrestling Core Curriculum Level 2 Greco-Roman practice-plan PDF. They are not represented as peer-reviewed intervention protocols.

The PDF extract spans six weeks with three practice plans per week. Some practice segments list durations or short live intervals, but those segment times are not treated as validated single-exercise doses. The available copy does not establish participant age, sex, or publication year.

All ten entries:
- preserve the requested Greco-Roman style;
- include source title and exact PDF page references;
- include execution, safety, regression, progression, and contraindication notes;
- leave sets, repetitions, work/rest, and intensity unspecified;
- carry `coach_adaptation` and `not_established` evidence labels;
- start with `needs_review` catalogue status.

## Mandatory population review gate

A source record is created in `exercise_evidence_sources`. For each new drill, separate pending suitability records are created for Braem and Juniors. They use `evidence_basis = curriculum_pending_review`.

The population adaptation engine blocks automatic generation of these entries until both scientific review and coach approval are recorded. A manual entry with no population suitability record remains excluded from the automatic pool as before.

## Safety boundaries

The new entries are conservative teaching variants. In particular:
- no cervical loading, neck bridges, uncontrolled throws, live lifts, or high-resistance partner work are added as automatic drills;
- Straight Lift and Gut defence entries are recognition/position drills only, with no live lifting or rotation;
- the arm-throw entry stops before lift/throw and uses a dummy;
- 2-on-1 transitions use a cooperative partner and stop before uncontrolled takedown completion.

## Validation

Flutter tests and release APK build are running in GitHub Actions for this branch. Do not treat the branch as device-validated until CI completes and the APK is installed and tested on a physical Android device.
