# Coach-controlled fallback when no safe alternative exists

## Purpose
Prevent an empty training-generation result from being confused with a medical safety stop or missing dose evidence.

## Decision order
1. If a safe, suitable alternative exists for the requested objective and session phase, select that alternative.
2. If the requested exercise has a hard safety stop, exclude it. Manual dose entry cannot override a medical/safety stop.
3. If suitability is conditional and prerequisites are not confirmed, retain the exercise only in a coach-review state; do not mark it ready to execute.
4. If no safe alternative is found and the exercise is not marked as a hard stop, retain it as a coach-controlled fallback. The coach must enter intensity, volume and density (work/rest structure) and approve before execution.
5. If dose evidence is absent, incomplete, or not matched to the athlete/context, do not silently generate an apparently scientific dose. Keep the exercise visible and require manual dose entry.

## Required UI state
- Status: "يحتاج تقنين المدرب".
- Show the reason the automatic alternative/dose was unavailable.
- Require all three fields: intensity, volume, density.
- Require coach approval before execution.
- Preserve the source/evidence classification; manual entry must not upgrade it.
- Keep the requested unit duration constraint visible. The final work and rest structure must fit the section's allocated time.

## Safety boundary
"Unknown" is not equivalent to "safe". A coach-controlled fallback is a review/approval workflow, not automatic clearance. Hard-stop contraindications remain non-overridable. Conditional prerequisites must be confirmed before the exercise can be treated as executable.

## Implementation status
The policy decision service and focused tests are added in this branch. The policy still needs wiring into the program builder, exercise-card editor, and execution gate before this behavior can be described as complete in the APK.
