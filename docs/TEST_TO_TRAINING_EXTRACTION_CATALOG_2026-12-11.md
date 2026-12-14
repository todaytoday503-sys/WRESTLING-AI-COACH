# Test-to-Training Extraction Catalog
Date: 2026-12-11
Branch: feature/wac-hybrid-next-guided-scientific-engine

## Purpose
Convert useful movement patterns from the current WAC youth test battery into candidate training drills while preserving the original tests as measurement protocols. This catalog is an additive curation specification: it does not insert, delete, rename, or overwrite any of the existing 232 exercise-library records.

## Mandatory separation
- A test remains a standardized measurement procedure; it is not automatically a training prescription.
- A derived drill is a separate library item linked to its source test.
- No sets, repetitions, work duration, rest, intensity, or weekly frequency are copied from the test protocol.
- No drill becomes eligible for automatic program generation until its exercise record is reviewed and coach-approved.
- Dose status is independent of exercise approval: a coach-approved drill can still have no established dose.
- Age group is only براعم / ناشئون / براعم وناشئون. Player experience is a separate field and may be متقدم.
- For youth players, apply age-appropriate progressions, technique-first execution, supervision, and stop criteria for pain or loss of form.

## Conversion classes
1. **Movement-pattern conversion**: a controlled training drill can use the same movement family, but with a separate training structure (e.g., a standing broad-jump test may yield submaximal horizontal-jump practice).
2. **Capacity-target conversion**: the test is only a measurement; create a different drill targeting the measured capacity (e.g., grip dynamometry -> partner grip-control tasks).
3. **Specialized wrestling conversion**: retain the wrestling context but alter the task to repeated technical practice with quality criteria (e.g., penetration-step test -> penetration-step entries to a safe target).
4. **Measurement-only**: do not turn the test itself into a drill; derive a different exercise only after a clear training rationale and safety review.

## Candidate conversion matrix (current built-in WAC battery)

| Source test | Candidate drill(s) | Class | Key controls / cautions |
|---|---|---|---|
| الوثب العريض من الثبات | وثبات أفقية تعليمية؛ وثب ثم تثبيت الهبوط | Movement-pattern | Low contact volume initially; stable landing; do not prescribe maximal repeated jumps by default. |
| الوثب العمودي | وثبات عمودية منخفضة الحجم؛ قفزات ارتدادية منخفضة عند الملاءمة | Movement-pattern | Landing mechanics before height; age-appropriate contacts and recovery. |
| رمي الكرة الطبية من الجلوس | رميات كرة طبية أمامية من الجلوس؛ رميات صدرية خفيفة | Movement-pattern | Standardize ball mass; avoid assuming test-ball mass is a training load. |
| قوة القبضة - اليد اليمنى / اليسرى | مسك منشفة؛ شدّ شريك مضبوط؛ منازعة قبضة قصيرة | Capacity-target | No maximal sustained squeezing prescription; balance both sides; protect fingers/wrist. |
| اختبار الضغط | ضغط فني مضبوط؛ ضغط مائل/على الركبتين كبديل | Movement-pattern | Stop before form failure; choose regression by ability, not age label alone. |
| الثبات الأمامي Plank | ثبات جذع أمامي؛ بلانك مع لمس كتف متناوب | Movement-pattern | Neutral spine; stop on pain or loss of alignment. |
| الثبات الجانبي - يمين / يسار | ثبات جانبي؛ ثبات جانبي مع حركة طرف بسيطة | Movement-pattern | Bilateral development; regress leverage before adding duration. |
| عدو 10 / 20 / 30 مترًا | انطلاقات قصيرة؛ تسارع تدريجي؛ عدو سريع لمسافة محددة | Movement-pattern | Preserve full recovery for speed quality; do not use test time as a training dose. |
| الجري الترددي 4 × 10 أمتار | تغيير اتجاه مخطط؛ انطلاق-توقف-عودة | Movement-pattern | Deceleration technique and surface safety; progress complexity gradually. |
| الجلوس والانحناء أمامًا Sit and Reach | حركات حركية نشطة للورك والسلسلة الخلفية | Capacity-target | Do not force passive end range or use pain as a stretch target. |
| الوقوف على قدم واحدة | اتزان أحادي الطرف؛ اتزان مع حركة الذراعين | Movement-pattern | Stable surface first; add perturbation only with supervision. |
| الجري الترددي 20 مترًا | جولات جري متدرج أو فترات هوائية منفصلة | Capacity-target | Test stages are not copied as intervals; select modality and duration for athlete and phase. |
| قوة القبضة الخاصة - اليد اليمنى / اليسرى | تحكم بالقبضة على منشفة/شريك؛ سحب مضبوط من أوضاع مصارعة | Specialized wrestling | Keep task technical and controlled; no painful twisting or finger isolation. |
| سرعة الاختراق | خطوات اختراق دون مقاومة؛ اختراق إلى هدف ثابت؛ دخول فني مع شريك متعاون | Specialized wrestling | Technical correctness is scored separately from speed; increase resistance only after mastery. |
| تكرار الاختراق الصحيح | مجموعات تكرار فني قصيرة مع راحة كافية؛ تكرار مع إشارة بدء | Specialized wrestling | End set when technical quality declines; test time is not a prescribed training interval. |
| التحرك في وضع المصارعة - مسار محدد | تحرك أمامي/خلفي/جانبي في وضع المصارعة؛ تحرك استجابة لإشارة | Specialized wrestling | Maintain stance and posture; progress direction and cue complexity separately. |
| Wrestling Shuttle Test | جولات تحرك مصارعي متعددة الاتجاهات بجرعات تدريبية منفصلة | Measurement-only / specialized | Use original test only for measurement; do not copy distance, scoring, or protocol as dose. |
| رمي الدمية خلال 30 ثانية | تدريبات رمي دمية فنية منخفضة التكرار؛ سلاسل رمي قصيرة مع استشفاء | Specialized wrestling | Current test is juniors-only; do not infer that test duration (30 s) is a suitable work interval. Verify dummy mass and technique. |
| اختبار اللياقة الخاصة SWFT | تدريبات فترات خاصة بالمصارعة تُبنى من مكوناته بعد مراجعة البروتوكول | Measurement-only | Preserve the original SWFT protocol; never translate its composite score directly into a drill dose. |

## Important limits
- The matrix above uses only the built-in test names confirmed in `lib/screens/tests_screen.dart`; it is not a claim that it covers every item in a separately uploaded 50-test document.
- If the 50-test source is to be included, each source test must be matched by its exact title and protocol before adding rows.
- Tests based on timing, distance, repetitions, or duration do not supply training intensity, work-rest ratio, or weekly frequency.
- A lower test score is not automatically a training weakness without an approved norm, measurement error/typical error context, or an athlete's own repeated trend.
- For paired tests (right/left), preserve side-specific records and assess asymmetry only with a defensible method; do not infer injury risk from a single difference.

## Proposed library metadata for derived drills
Additive fields (or a linked table) should capture:
- `origin_type = test_derived`
- `source_test_name` (exact test catalog label)
- `conversion_class` (movement_pattern / capacity_target / specialized_wrestling / measurement_only)
- `conversion_rationale`
- `target_capacity`
- `age_group` (براعم / ناشئون / براعم وناشئون)
- `experience_level` (separate from age group)
- `equipment` and `no_equipment_alternative`
- `safety_controls` and `regression_progression`
- `dose_evidence_class` (direct_protocol / scientifically_inferred / experimental_proposed / not_established)
- `scientific_review_status` and `coach_approval_status`

## Implementation sequence
1. Verify exact source test titles and map each candidate to an existing library item before creating any new item.
2. Reuse an existing exercise record when it is genuinely the same drill; add a test-source link rather than duplicate the exercise.
3. Create a new drill only when the library lacks a suitable equivalent.
4. Leave dose fields blank unless a matching dose source supports the exact drill and cohort.
5. Keep derived drills in draft until scientific review and coach approval are separately completed.
6. Add test-result-driven recommendations only after interpretation rules (norms or within-athlete trends) are approved; never recommend from raw scores alone.
