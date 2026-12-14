# Test-to-Exercise Suggestion Review Workflow

Date: 2026-12-11

## Current source-of-truth audit

The built-in test catalog in `lib/screens/tests_screen.dart` currently contains 24 definitions. The seed routine `ensureTestExerciseSuggestionSeeds()` contains 18 candidate rows. All 18 seeded source-test names match an exact built-in test label; no seeded row points to a nonexistent label.

Six built-in tests currently have no seeded suggestion:
- الجلوس والانحناء أمامًا Sit and Reach
- الجري الترددي 20 مترًا
- قوة القبضة الخاصة - اليد اليمنى
- قوة القبضة الخاصة - اليد اليسرى
- Wrestling Shuttle Test
- اختبار اللياقة الخاصة SWFT

This is a coverage gap, not permission to infer a dose. In particular, Wrestling Shuttle Test and SWFT are composite/specialized measurement protocols and should remain measurement-only unless a distinct, independently justified training task is identified. Test duration, repetitions, distance, or scoring rules must never be copied into a training prescription.

## Required review workflow

1. Display suggestions separately from the approved exercise library.
2. Show source test, candidate drill, conversion class, rationale, age group, wrestling style, and safety controls.
3. Allow the reviewer to:
   - keep as draft;
   - send the test-to-drill relationship for review;
   - approve or reject the relationship.
4. Relationship approval does not approve the exercise itself, its dose, or its scientific evidence.
5. Where an existing exercise-library record is the correct match, link its existing `exercise_id`; do not create a duplicate exercise.
6. A new candidate must not be inserted into the exercise library merely because its test relationship is approved.
7. No suggestion becomes eligible for program generation until the exercise record independently passes scientific review and coach approval under the existing library workflow.
8. Keep dose evidence as `not_established` unless a source reports a matching exercise-specific protocol. Do not convert raw test scores into weaknesses without suitable norms or a within-athlete trend.

## UI acceptance criteria

- A dedicated “اقتراحات التدريبات المرتبطة بالاختبارات” view is reachable from the test/library workflow.
- Filters: age group (براعم / ناشئون / براعم وناشئون), wrestling style, source test, and review status.
- Each suggestion card visibly labels its state as مسودة / قيد المراجعة / معتمد الارتباط / مرفوض.
- The card explicitly states: “اعتماد الارتباط لا يعني اعتماد التدريب أو جرعته.”
- A reviewer name and timestamp are required when changing a suggestion to pending review, approved, or rejected.
- The screen must not expose an “add to program” action for suggestions.
- Existing exercise-library records and their data remain unchanged by this workflow.

## Scope boundary

This workflow is additive. It must not replace the existing exercise library, modify the original WRESTLING AI COACH app, or merge PR #58. The hybrid branch remains independently reviewable until the user explicitly approves any merge.
