# Phase 3 — Existing Library Audit Snapshot
Date: 2026-12-12
Branch: feature/wac-hybrid-next-guided-scientific-engine
Source inspected: lib/data/wrestling_exercise_seed.dart
Catalog version: 3

## Scope and count
The current seed file contains 232 exercise records. This audit did not modify any record.

| Existing category | Records |
|---|---:|
| مهارات فنية | 66 |
| تدريبات تكتيكية | 25 |
| تدريبات وظيفية | 41 |
| قدرات بدنية عامة | 40 |
| قدرات بدنية خاصة | 40 |
| استشفاء ووقاية | 20 |
| **Total** | **232** |

For Phase 3, the first audit set contains 132 records across technical skills, tactical tasks, and functional wrestling tasks. These should not all receive the same dose model.

## Preliminary dose-model routing
- 66 مهارات فنية → primarily `technical_skill`; selected transition and reaction tasks may be `mixed` or `tactical_scenario` after reviewing their execution instructions.
- 25 تدريبات تكتيكية → primarily `tactical_scenario`; tasks explicitly structured as rounds or bouts may be `live_wrestling` or `mixed`.
- 41 تدريبات وظيفية → mixed routing, not one category-wide assignment. The existing focus distribution is:
  - الوقفة والتحرك المصارعي: 4
  - سرعة الاستجابة الحركية: 2
  - الرشاقة: 1
  - إدارة المسافة والتوقيت: 1
  - الهجوم والاختراق: 6
  - السيطرة والعمل الأرضي: 11
  - الدفاع وإحباط الهجوم: 7
  - الانتقال بين الهجوم والدفاع: 2
  - الإسقاط والرميات: 7

## Technical-skill focus distribution (66)
- الوقفة والتحرك المصارعي: 7
- الهجوم والاختراق: 12
- الإسقاط والرميات: 14
- الدفاع وإحباط الهجوم: 7
- السيطرة والعمل الأرضي: 17
- الانتقال بين الهجوم والدفاع: 5
- إدارة المسافة والتوقيت: 3
- سرعة الاستجابة الحركية: 1

## Tactical-task focus distribution (25)
- اتخاذ القرار الخططي: 13
- إدارة المسافة والتوقيت: 5
- الانتقال بين الهجوم والدفاع: 5
- سرعة الاستجابة الحركية: 1
- السيطرة والعمل الأرضي: 1

## Data-quality issue identified
All 25 records in category `تدريبات تكتيكية` currently carry `wrestling_situation = "إعداد بدني/حركي"`. This is inconsistent with their tactical category and tactical focus. Do not silently overwrite the original seed field in this phase. Proposed additive correction:
- preserve the current field as-is until a reviewed migration is approved;
- add a normalized `dose_model = tactical_scenario` where appropriate;
- add a reviewed `wrestling_situation_normalized` or corrected classification field with an audit note;
- retain a migration test that confirms the original exercise name and description remain unchanged.

## Existing taxonomy examples
Tactical tasks include:
- WAC-EX-188 لعبة السيطرة على المسكة
- WAC-EX-191 موقف هجوم واحد ودفاع مفتوح
- WAC-EX-192 موقف دفاع ثم هجوم مضاد
- WAC-EX-194 منازلة من مسكة متعادلة
- WAC-EX-195 موقف من ساق واحدة مع خيارات مفتوحة
- WAC-EX-201 لعبة قراءة إشارة المنافس
- WAC-EX-204 موقف تسجيل من الحافة
- WAC-EX-208 جولة هجومية دفاعية متبادلة
- WAC-EX-212 لعبة اختيار الهجوم حسب رد المنافس

Technical examples include:
- WAC-EX-126 دخول مزدوج إلى الساقين دون إسقاط
- WAC-EX-128 إعادة الدخول بعد صد أول
- WAC-EX-142 دفاع ضد الدخول المزدوج
- WAC-EX-148 الدوران للخروج من السيطرة الأرضية
- WAC-EX-159 انتقال من هجوم إلى سيطرة أرضية
- WAC-EX-160 انتقال من دفاع إلى هجوم مضاد
- WAC-EX-183 التقاط التوقيت عند حركة المنافس

## Implementation safeguards
1. Keep the 232 records and their existing names/descriptions intact.
2. Add optional nullable dose-model fields rather than forcing sets/reps/work/rest onto every skill.
3. Do not add numerical dose to any record solely from its category.
4. Keep technical execution quality, tactical decision quality, and live-bout exposure as distinct measures.
5. Do not assume that every tactical record is a live bout; classify using its actual task instructions and rules.
6. No APK or CI claim is made by this documentation-only audit.
