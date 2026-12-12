# Phase 3 — Existing Library Audit Snapshot
Date: 2026-12-13
Branch: feature/wac-hybrid-next-guided-scientific-engine
Source inspected: lib/data/wrestling_exercise_seed.dart
Catalog version: 4

## Scope and count
The current seed file contains 242 distinct exercise records. This audit did not modify or replace any existing exercise description.

| Existing category | Records |
|---|---:|
| مهارات فنية | 75 |
| تدريبات تكتيكية | 26 |
| تدريبات وظيفية | 41 |
| قدرات بدنية عامة | 40 |
| قدرات بدنية خاصة | 40 |
| استشفاء ووقاية | 20 |
| **Total** | **242** |

The phase-three execution-model audit set contains 142 records across technical skills, tactical tasks, and functional wrestling tasks.

Population and style fields in the seed:
- Age-group labels: 228 records "براعم وناشئون", 14 records "ناشئون"; no "متقدم" age category is used.
- Wrestling style: 153 "كلاهما", 60 freestyle, 29 Greco-Roman.
- All 242 seed records have distinct catalog keys.

## Additive Greco-Roman curriculum entries
Catalog version 4 adds ten records from the supplied USA Wrestling Level 2 Greco-Roman practice-plan extract:
- Nine technical-skill records: WAC-EX-233 through WAC-EX-241.
- One bounded Pummel/Clinch situational task: WAC-EX-242.
These additions are retained as separate records. The source is an official coaching curriculum extract, not a peer-reviewed intervention study; its practice-segment times are not treated as validated single-exercise doses. Population age, sex, and training experience are not reported in the extract. The ten records therefore remain subject to the existing suitability and coach-review gates.

## Preliminary task-model routing
The current classifier and execution-record form route tasks according to their task structure, not by inventing a sets/reps dose:
- 75 technical-skill records → `technical_skill`.
- 26 tactical-category records → 25 `tactical_scenario` and one explicitly bounded situational bout (`WAC-EX-242`) → `live_wrestling`.
- 41 functional records → 24 `technical_skill`, 11 `tactical_scenario`, and six conditioning/movement tasks remain unclassified for execution tracking.

The six deliberately unclassified functional tasks are WAC-EX-086, WAC-EX-094, and WAC-EX-099 through WAC-EX-102. Their current task descriptions do not justify treating them as technical execution, tactical decision, or live-bout records. They remain in the exercise library and can be routed after task-specific review.

## Focus distribution
Technical-skill records (75):
- Existing focus groups: الوقفة والتحرك المصارعي 7; الهجوم والاختراق 12; الإسقاط والرميات 14; الدفاع وإحباط الهجوم 7; السيطرة والعمل الأرضي 17; الانتقال بين الهجوم والدفاع 5; إدارة المسافة والتوقيت 3; سرعة الاستجابة الحركية 1.
- Nine additive Greco records each carry their own specific technical focus: Underhook entry/control, Underhook defense, Double Underhook base recovery, 2-on-1 angle change/Slide-by, 2-on-1 level change/Duck-under, Par Terre base and lock defense, Straight Lift setup recognition, Mid/High Gut direction recognition, and arm-throw entry on a dummy.

Tactical-category records (26):
- اتخاذ القرار الخططي 13
- إدارة المسافة والتوقيت 5
- الانتقال بين الهجوم والدفاع 5
- سرعة الاستجابة الحركية 1
- السيطرة والعمل الأرضي 1
- اختيار الاستجابة من وضع تماس علوي 1

Functional records (41):
- الوقفة والتحرك المصارعي 4
- سرعة الاستجابة الحركية 2
- الرشاقة 1
- إدارة المسافة والتوقيت 1
- الهجوم والاختراق 6
- السيطرة والعمل الأرضي 11
- الدفاع وإحباط الهجوم 7
- الانتقال بين الهجوم والدفاع 2
- الإسقاط والرميات 7

## Data-quality issue and correction boundary
Twenty-five of the 26 tactical-category records still carry `wrestling_situation = "إعداد بدني/حركي"`, which conflicts with their tactical category and focus. WAC-EX-242 has the more specific value "موقف كلينش وPummel في الوقوف". Do not silently overwrite the original field. Keep the original description and situation field intact until a reviewed additive normalization is approved; record any correction with a separate normalized field and audit note.

## Dose and monitoring boundaries
- No numeric sets/reps/work/rest/intensity are assigned by this task-model audit.
- Technical attempts, tactical decision opportunities, and live-bout exposure remain distinct measurement models.
- Execution quality and decision accuracy are recorded only when observed; missing values remain null.
- A situational bout is not automatically a full match prescription, and match duration is not used to infer an optimal work:rest ratio.
- The unified RPE/fatigue/pain/recovery monitoring remains separate from task-specific technical and tactical outcomes.
- All new task classifications remain subject to scientific and coach review; classification alone does not approve an exercise or dose.

## Validation added
The task-classifier test now verifies:
- the ten additive curriculum records are routed by their actual category/task structure;
- WAC-EX-242 is recognized as a bounded situational bout;
- the phase-three seed scope remains 142 records with 75 technical, 26 tactical, and 41 functional records;
- the six functional movement/conditioning tasks remain intentionally unclassified;
- no numeric dose fields are populated by this classification work.

## Implementation safeguards
1. Preserve all 242 current records and their existing names/descriptions.
2. Keep age groups limited to براعم and ناشئين; experience level remains a separate player attribute.
3. Keep freestyle and Greco-Roman applicability distinct.
4. Do not force sets/reps/work/rest onto attempt-based skill or decision tasks.
5. Do not add numeric dose solely from a category, test result, or session duration.
6. Keep technical quality, tactical decision quality, and live-bout exposure as separate measures.
7. Do not label a task `live_wrestling` unless its actual structure supports a constrained or open situational bout.
8. Keep review and coach approval gates independent.

