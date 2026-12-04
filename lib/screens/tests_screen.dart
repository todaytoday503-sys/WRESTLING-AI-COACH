import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';
import '../models/physical_capacity_taxonomy.dart';
import 'test_catalog_screen.dart';

class _SubcategoryOption {
  final String scope;
  final String name;

  const _SubcategoryOption(this.scope, this.name);

  String get label => scope.isEmpty ? name : '$name — $scope';
}

class _TestDefinition {
  final String name;
  final String category;
  final String unit;
  final bool lowerIsBetter;
  final int attempts;
  final String protocol;
  final String suitability;
  final bool juniorsOnly;
  final bool custom;
  final int? customId;
  final String ageGroup;
  final String wrestlingStyle;

  const _TestDefinition({
    required this.name,
    required this.category,
    required this.unit,
    required this.lowerIsBetter,
    this.attempts = 3,
    required this.protocol,
    this.suitability = 'البراعم والناشئون وفق ملاءمة الاختبار',
    this.juniorsOnly = false,
    this.custom = false,
    this.customId,
    this.ageGroup = 'براعم وناشئون',
    this.wrestlingStyle = 'كلاهما',
  });
}

const List<_TestDefinition> _testCatalog = [
  // القوة القصوى: 3 اختبارات وفق البطارية المعتمدة.
  _TestDefinition(name: 'قوة قبضة اليد باستخدام الديناموميتر', category: 'القوة العضلية العامة', unit: 'كجم', lowerIsBetter: false, attempts: 2, protocol: 'يستخدم ديناموميتر قبضة معاير. يجلس المختبر أو يقف وفق وضع موحد، والذراع بجانب الجسم دون ملامسة الجذع. تؤدى محاولتان لكل يد مع راحة كافية، وتسجل أفضل قراءة لكل يد على حدة. توثق اليد المسيطرة وموديل الجهاز.'),
  _TestDefinition(name: 'أقصى تكرار واحد لضغط الصدر (Bench Press 1RM)', category: 'القوة العضلية العامة', unit: 'كجم', lowerIsBetter: false, attempts: 3, protocol: 'يحدد أقصى حمل يمكن رفعه بتكرار واحد صحيح وفق مدى حركة ومعايير فنية موحدة، مع زيادة الحمل تدريجيًا وفترات راحة كافية. يطبق فقط تحت إشراف متخصص وبعد التأكد من الإعداد والتهيئة والقدرة الفنية. لا يطبق مباشرة على الناشئين غير المهيئين؛ يمكن استخدام بديل تقديري دون أقصى حمل عند الحاجة.'),
  _TestDefinition(name: 'أقصى تكرار واحد للقرفصاء (Squat 1RM)', category: 'القوة العضلية العامة', unit: 'كجم', lowerIsBetter: false, attempts: 3, protocol: 'يحدد أقصى حمل يمكن أداء تكرار واحد به مع عمق ومدى حركة ووضع جذع وركبتين موحدين. تزداد الأحمال تدريجيًا مع راحة كافية ومراقبة فنية مباشرة. لا يطبق على الناشئين غير المهيئين أو دون إشراف متخصص وتجهيز آمن.'),
  // القوة المميزة بالسرعة (القدرة العضلية): 4 اختبارات.
  _TestDefinition(name: 'الوثب العمودي من الثبات (Vertical Jump)', category: 'القدرة العضلية العامة', unit: 'سم', lowerIsBetter: false, protocol: 'من وضع ثبات، ينفذ المختبر وثبة عمودية قصوى. تسجل مسافة الارتفاع وفق أداة وبروتوكول موحدين، مع تثبيت استخدام الذراعين أو منعه في جميع القياسات.'),
  _TestDefinition(name: 'الوثب العريض من الثبات (Standing Broad Jump)', category: 'القدرة العضلية العامة', unit: 'سم', lowerIsBetter: false, protocol: 'من خلف خط البداية والقدمان متوازيتان، ينفذ المختبر وثبة أفقية بالقدمين معًا. تقاس المسافة من خط البداية إلى أقرب أثر هبوط خلفي، وتلغى المحاولة المصحوبة بسقوط للخلف.'),
  _TestDefinition(name: 'دفع الكرة الطبية من الصدر (Medicine Ball Chest Pass)', category: 'القدرة العضلية العامة', unit: 'م', lowerIsBetter: false, protocol: 'من وضع ثابت، تدفع الكرة الطبية بكلتا اليدين من أمام الصدر إلى أقصى مسافة. يثبت وزن الكرة ووضع البداية وطريقة القياس، وتسجل المسافة من خط الأداء إلى أول نقطة سقوط.'),
  _TestDefinition(name: 'رمي الكرة الطبية من الجلوس (Seated Medicine Ball Throw)', category: 'القدرة العضلية العامة', unit: 'م', lowerIsBetter: false, protocol: 'يجلس المختبر مع تثبيت الجذع والظهر وفق البروتوكول، ثم يرمي الكرة الطبية من أمام الصدر إلى أقصى مسافة. يثبت وزن الكرة ووضع الجلوس وطريقة الرمي، وتسجل المسافة إلى أول نقطة سقوط.'),
  // تحمل القوة: 3 اختبارات.
  _TestDefinition(name: 'اختبار الضغط خلال 60 ثانية (60-Second Push-up Test)', category: 'تحمل القوة العامة', unit: 'تكرار صحيح', lowerIsBetter: false, attempts: 1, protocol: 'يؤدي المختبر أكبر عدد من تكرارات الضغط الصحيحة خلال 60 ثانية وفق وضع بداية ومدى حركة ومعايير فنية محددة مسبقًا. لا يحتسب التكرار غير المكتمل أو المخالف للمعايير.'),
  _TestDefinition(name: 'اختبار ثني الجذع خلال 60 ثانية (60-Second Curl-up Test)', category: 'تحمل القوة العامة', unit: 'تكرار صحيح', lowerIsBetter: false, attempts: 1, protocol: 'يؤدي المختبر أكبر عدد من تكرارات ثني الجذع الصحيحة خلال 60 ثانية وفق وضع الركبتين والذراعين ومدى الحركة المحدد في البروتوكول. لا يحتسب التكرار غير الصحيح.'),
  _TestDefinition(name: 'اختبار العقلة لأقصى عدد (Pull-up Repetition Test)', category: 'تحمل القوة العامة', unit: 'تكرار صحيح', lowerIsBetter: false, attempts: 1, protocol: 'يؤدي المختبر أكبر عدد من تكرارات العقلة الصحيحة دون تأرجح أو مساعدة، وفق قبضة ومدى حركة محددين مسبقًا. ينتهي الاختبار عند العجز عن إتمام تكرار صحيح.'),
  _TestDefinition(name: 'اختبار كوبر (الجري 12 دقيقة)', category: 'التحمل العام', unit: 'متر', lowerIsBetter: false, attempts: 1, protocol: 'يقطع المختبر أكبر مسافة ممكنة خلال 12 دقيقة على مضمار معلوم القياس. تسجل المسافة الكلية بالمتر مع توحيد الظروف.'),
  _TestDefinition(name: 'اختبار الجري 1000 متر', category: 'التحمل العام', unit: 'دقيقة وثانية', lowerIsBetter: true, attempts: 1, protocol: 'يقطع المختبر 1000 متر بأسرع زمن ممكن على مسار معلوم القياس. يسجل الزمن بالدقائق والثواني.'),
  _TestDefinition(name: 'اختبار الجري 2400 متر', category: 'التحمل العام', unit: 'دقيقة وثانية', lowerIsBetter: true, attempts: 1, protocol: 'يقطع المختبر 2400 متر بأسرع زمن ممكن على مسار معلوم القياس. توحد طريقة التوقيت والظروف.'),
  _TestDefinition(name: 'اختبار الجري المتعرج ذهابًا وإيابًا (Beep Test)', category: 'التحمل العام', unit: 'المستوى وعدد المراحل', lowerIsBetter: false, attempts: 1, protocol: 'يجري المختبر بين خطين تفصل بينهما 20 مترًا وفق تسجيل صوتي متدرج. تسجل آخر مرحلة ومستوى الإيقاع، مع توثيق إصدار التسجيل.'),
  _TestDefinition(name: 'اختبار المشي/الجري 6 دقائق', category: 'التحمل العام', unit: 'متر', lowerIsBetter: false, attempts: 1, protocol: 'يقطع المختبر أكبر مسافة ممكنة خلال 6 دقائق على مسار معلوم القياس. تسجل المسافة الكلية وفق بروتوكول موحد.'),
  _TestDefinition(name: 'اختبار اللياقة الخاص بالمصارعة (Wrestling Specific Fitness Test)', category: 'التحمل الخاص بالمصارعة', unit: 'عدد الرميات ومؤشر الاختبار', lowerIsBetter: false, attempts: 1, protocol: 'يطبق وفق البروتوكول الأصلي المنشور فقط، مع تسجيل عدد الرميات ومكونات حساب المؤشر. لا تعدل فترات أو معادلة البروتوكول.', suitability: 'اختبار متخصص؛ تحقق من المصدر والملاءمة العمرية'),
  _TestDefinition(name: 'اختبار تكرار رميات الشريك خلال 30 ثانية', category: 'التحمل الخاص بالمصارعة', unit: 'عدد الرميات الصحيحة', lowerIsBetter: false, attempts: 1, protocol: 'اختبار مقترح: تثبت نوع الرمية ووزن/حجم الشريك ومعايير نجاح الرمية. تسجل الرميات الصحيحة خلال 30 ثانية فقط. يلزم تقنينه والتحقق من الصدق والثبات.', suitability: 'مقترح غير مقنن؛ يلزم التحقق قبل البحث'),
  _TestDefinition(name: 'اختبار أداء الكوبري المتكرر', category: 'التحمل الخاص بالمصارعة', unit: 'عدد التكرارات', lowerIsBetter: false, attempts: 1, protocol: 'اختبار مقترح: تكرار الكوبري وفق مدى ومعيار فني محددين، مع الإيقاف عند الألم أو فقدان الوضع الآمن. يتطلب تقييم سلامة الرقبة وإشرافًا مباشرًا.', suitability: 'مقترح يتطلب تقييم سلامة الرقبة وإشرافًا متخصصًا'),
  _TestDefinition(name: 'اختبار التحرك في وضع المصارعة لمدة 60 ثانية', category: 'التحمل الخاص بالمصارعة', unit: 'عدد الدورات أو المسافة', lowerIsBetter: false, attempts: 1, protocol: 'اختبار مقترح: التحرك في وضع الاستعداد داخل مسار محدد 60 ثانية. تحدد أبعاد المسار وتعريف الدورة الصحيحة قبل القياس.', suitability: 'مقترح غير مقنن؛ يلزم توحيد المسار والتحقق'),
  _TestDefinition(name: 'اختبار تكرار الهجوم والدفاع لمدة 60 ثانية', category: 'التحمل الخاص بالمصارعة', unit: 'عدد التكرارات الصحيحة', lowerIsBetter: false, attempts: 1, protocol: 'اختبار مقترح: تكرار تسلسل هجومي دفاعي محدد مع شريك أو إشارة معيارية. تعرف بداية ونهاية التسلسل ومعايير صحته.', suitability: 'مقترح غير مقنن؛ يلزم توحيد التسلسل والتحقق'),
  _TestDefinition(name: 'اختبار رد الفعل البصري باستخدام المسطرة', category: 'سرعة رد الفعل', unit: 'سم سقوط المسطرة أو زمن الاستجابة', lowerIsBetter: true, attempts: 3, protocol: 'تسقط المسطرة دون إنذار مسبق ويلتقطها المختبر. تسجل مسافة السقوط أو يحول القياس إلى زمن بمعادلة موثقة؛ لا تخلط الوحدتين.'),
  _TestDefinition(name: 'اختبار الاستجابة للإشارة الضوئية', category: 'سرعة رد الفعل', unit: 'ثانية', lowerIsBetter: true, attempts: 5, protocol: 'يستجيب المختبر لمثير ضوئي عشوائي بأسرع حركة محددة. يسجل الزمن بجهاز موحد وتوثق الاستجابة.'),
  _TestDefinition(name: 'اختبار الاستجابة للإشارة الصوتية', category: 'سرعة رد الفعل', unit: 'ثانية', lowerIsBetter: true, attempts: 5, protocol: 'يستجيب المختبر لمثير صوتي عشوائي بأسرع حركة محددة. توحد شدة الصوت والمسافة والجهاز.'),
  _TestDefinition(name: 'اختبار الاستجابة لمثير حركي من المنافس', category: 'سرعة رد الفعل', unit: 'ثانية', lowerIsBetter: true, attempts: 5, protocol: 'اختبار مقترح: يستجيب اللاعب لحركة معيارية من شريك. توحد طبيعة المثير والمسافة وتعريف بداية ونهاية الاستجابة.', suitability: 'خاص مقترح؛ يلزم التوحيد والتحقق'),
  _TestDefinition(name: 'النقر باليد على الأقراص (Plate Tapping)', category: 'السرعة الحركية', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'ينفذ المختبر النقر التبادلي بين قرصين وفق أبعاد الجهاز القياسي. يسجل زمن إكمال العدد المحدد في بروتوكول الجهاز.'),
  _TestDefinition(name: 'النقر بالقدم على هدف ثابت', category: 'السرعة الحركية', unit: 'عدد التكرارات أو ثانية', lowerIsBetter: false, attempts: 2, protocol: 'ينقر المختبر بالقدم على هدف ثابت. يحدد مسبقًا إما عدد النقرات في زمن ثابت أو زمن عدد ثابت؛ لا تخلط الوحدتين.'),
  _TestDefinition(name: 'ثني ومد الذراعين بسرعة خلال 10 ثوانٍ', category: 'السرعة الحركية', unit: 'عدد التكرارات', lowerIsBetter: false, attempts: 2, protocol: 'ينفذ المختبر ثنيًا ومدًا متكررًا للذراعين خلال 10 ثوانٍ وفق مدى حركة ومعيار تكرار صحيح.'),
  _TestDefinition(name: 'ثني ومد الرجلين بالتبادل خلال 10 ثوانٍ', category: 'السرعة الحركية', unit: 'عدد التكرارات', lowerIsBetter: false, attempts: 2, protocol: 'ينفذ المختبر ثنيًا ومدًا تبادليًا للرجلين خلال 10 ثوانٍ وفق وضع بداية ومدى حركة موحد.'),
  _TestDefinition(name: 'العدو لمسافة 20 مترًا', category: 'السرعة الانتقالية', unit: 'ثانية', lowerIsBetter: true, attempts: 3, protocol: 'يعدو المختبر 20 مترًا بأقصى سرعة من وضع بداية موحد. يفضل التوقيت الإلكتروني وتوثيق طريقة التوقيت.'),
  _TestDefinition(name: 'العدو لمسافة 30 مترًا', category: 'السرعة الانتقالية', unit: 'ثانية', lowerIsBetter: true, attempts: 3, protocol: 'يعدو المختبر 30 مترًا بأقصى سرعة. توحد الأرضية والإحماء والراحة وطريقة التوقيت.'),
  _TestDefinition(name: 'اختبار إلينوي للرشاقة', category: 'الرشاقة العامة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'ينفذ المختبر مسار إلينوي القياسي بالأبعاد وترتيب الأقماع الأصليين. يسجل الزمن والأخطاء.'),
  _TestDefinition(name: 'اختبار الجري المتعرج بين الأقماع', category: 'الرشاقة العامة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'يجري المختبر بين أقماع بمسار محدد. توثق المسافات وعدد الأقماع والتسلسل ويسجل زمن المسار الصحيح.'),
  _TestDefinition(name: 'اختبار T للرشاقة', category: 'الرشاقة العامة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'ينفذ المختبر مسار T القياسي أمامًا وجانبيًا وخلفًا. تثبت المسافات وطريقة لمس العلامات.'),
  _TestDefinition(name: 'اختبار الجري المكوكي 4×10 متر', category: 'الرشاقة العامة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'يجري المختبر أربع مراحل ذهابًا وإيابًا بين خطين تفصل بينهما 10 أمتار وفق بروتوكول موحد.'),
  _TestDefinition(name: 'اختبار الجري المكوكي 5×5 متر', category: 'الرشاقة العامة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'يجري المختبر خمس مراحل مكوكية بين خطين تفصل بينهما 5 أمتار. توحد نقطة البداية والدوران والتوقيت.'),
  _TestDefinition(name: 'التحرك في وضع المصارعة في أربعة اتجاهات', category: 'الرشاقة الخاصة بالمصارعة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'اختبار مقترح: يتحرك اللاعب أمامًا وخلفًا ويمينًا ويسارًا في وضع المصارعة على مسار معلوم. تراقب صحة الوضع.', suitability: 'خاص مقترح غير مقنن؛ يلزم التحقق'),
  _TestDefinition(name: 'اختبار تغيير الاتجاه استجابةً لحركة المنافس', category: 'الرشاقة الخاصة بالمصارعة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'اختبار مقترح: يغير اللاعب اتجاهه استجابة لحركة معيارية عشوائية من المنافس. توحد المسافة والمثير والتوقيت.', suitability: 'خاص مقترح غير مقنن؛ يلزم التحقق'),
  _TestDefinition(name: 'اختبار الانتقال من الوقوف إلى الهجوم ثم العودة لوضع الاستعداد', category: 'الرشاقة الخاصة بالمصارعة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'اختبار مقترح: ينفذ اللاعب هجومًا محددًا من الوقوف ثم يعود لوضع الاستعداد. يسجل الزمن وجودة الأداء منفصلين.', suitability: 'خاص مقترح غير مقنن؛ يلزم تحديد المهارة'),
  _TestDefinition(name: 'اختبار التحرك الدائري حول المنافس', category: 'الرشاقة الخاصة بالمصارعة', unit: 'ثانية', lowerIsBetter: true, attempts: 2, protocol: 'اختبار مقترح: يتحرك اللاعب حول شريك وفق دائرة محددة. توحد دائرة الحركة وسلوك الشريك والمسافة.', suitability: 'خاص مقترح غير مقنن؛ يلزم توحيد أداء الشريك'),
  _TestDefinition(name: 'اختبار الربط بين الهجوم والدفاع وتغيير الاتجاه', category: 'الرشاقة الخاصة بالمصارعة', unit: 'عدد الأداءات الصحيحة أو ثانية', lowerIsBetter: false, attempts: 2, protocol: 'اختبار مقترح: ينفذ تسلسلًا يجمع الهجوم والدفاع وتغيير الاتجاه. يختار مسبقًا عدد الأداءات في زمن ثابت أو زمن تسلسل ثابت.', suitability: 'خاص مقترح غير مقنن؛ يلزم توحيد التسلسل'),
  _TestDefinition(name: 'رفع الرجل أمامًا من الوقوف دون مساعدة', category: 'المرونة الخاصة الإيجابية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يرفع اللاعب الرجل أمامًا إراديًا دون مساعدة مع تثبيت الجذع والحوض. تقاس زاوية مفصل الفخذ بأداة معايرة.'),
  _TestDefinition(name: 'رفع الرجل جانبًا من الوقوف', category: 'المرونة الخاصة الإيجابية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يرفع اللاعب الرجل جانبًا إراديًا دون مساعدة مع تجنب ميل الجذع التعويضي. تقاس الزاوية بأداة معايرة.'),
  _TestDefinition(name: 'رفع الذراعين عاليًا من الوقوف', category: 'المرونة الخاصة الإيجابية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يرفع اللاعب الذراعين فوق الرأس إراديًا مع ضبط وضع الجذع. تقاس زاوية حركة الكتف وفق نقاط تشريحية موحدة.'),
  _TestDefinition(name: 'ثني الجذع أمامًا من الوقوف', category: 'المرونة الخاصة الإيجابية', unit: 'سم', lowerIsBetter: false, attempts: 2, protocol: 'من الوقوف والركبتين ممدودتين، ينحني اللاعب أمامًا بإرادته دون ارتداد. تسجل المسافة بأداة موحدة.'),
  _TestDefinition(name: 'اختبار دوران الجذع من الجلوس', category: 'المرونة الخاصة الإيجابية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'من جلوس ووضع حوض موحد، يدير اللاعب الجذع إراديًا يمينًا ويسارًا دون مساعدة. تقاس زاوية الدوران.'),
  _TestDefinition(name: 'رفع الرجل أمامًا بمساعدة الزميل', category: 'المرونة الخاصة السلبية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يرفع الزميل الرجل ببطء حتى نهاية المدى المريح دون ألم أو ضغط قسري. تقاس زاوية مفصل الفخذ مع تثبيت الحوض.'),
  _TestDefinition(name: 'رفع الرجل جانبًا بمساعدة الزميل', category: 'المرونة الخاصة السلبية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يساعد الزميل على إبعاد الرجل تدريجيًا حتى نهاية المدى المريح دون ارتداد أو ضغط مؤلم. تقاس الزاوية.'),
  _TestDefinition(name: 'فتح الرجلين جانبًا (الاسبلت الجانبي)', category: 'المرونة الخاصة السلبية', unit: 'سم أو درجة', lowerIsBetter: false, attempts: 2, protocol: 'يفتح اللاعب الرجلين تدريجيًا دون دفع قسري. يحدد قبل القياس إما المسافة بالسنتيمتر أو الزاوية بالدرجة ولا تخلط الوحدتان.'),
  _TestDefinition(name: 'ثني الجذع أمامًا بمساعدة خارجية', category: 'المرونة الخاصة السلبية', unit: 'سم', lowerIsBetter: false, attempts: 2, protocol: 'يساعد المختص على ثني الجذع تدريجيًا حتى نهاية المدى المريح دون ألم. توحد وضعية الركبتين والحوض وأداة القياس.'),
  _TestDefinition(name: 'دوران الجذع بمساعدة خارجية', category: 'المرونة الخاصة السلبية', unit: 'درجة', lowerIsBetter: false, attempts: 2, protocol: 'يساعد المختص على دوران الجذع تدريجيًا مع تثبيت الحوض ودون ألم. تقاس الزاوية بأداة معايرة.'),
];

class TestsScreen extends StatefulWidget {
  const TestsScreen({super.key});

  @override
  State<TestsScreen> createState() => _TestsScreenState();
}

class _TestsScreenState extends State<TestsScreen> {
  Athlete? _selected;
  List<Athlete> _athletes = [];
  List<Map<String, Object?>> _customTests = [];
  final List<TextEditingController> _attempts =
      List.generate(5, (_) => TextEditingController());
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _conditions = TextEditingController();
  String _stage = 'براعم';
  String _capacity = 'القوة العضلية';
  String _scope = '';
  String _category = 'القوة المميزة بالسرعة (القدرة العضلية)';
  String _invalidAttempt = 'لا توجد';
  _TestDefinition? _test;
  bool _loading = true;
  bool _saving = false;

  List<_TestDefinition> get _stageTests {
    final style = _selected?.wrestlingStyle;
    final custom = _customTests.where((row) {
      final age = row['age_group']?.toString() ?? 'براعم وناشئون';
      final testStyle = row['wrestling_style']?.toString() ?? 'كلاهما';
      return (age == 'براعم وناشئون' || age == _stage) &&
          (style == null || testStyle == 'كلاهما' || testStyle == style);
    }).map((row) => _TestDefinition(
      name: row['name'].toString(),
      category: row['category'].toString(),
      unit: row['unit'].toString(),
      lowerIsBetter: (row['lower_is_better'] as num?)?.toInt() == 1,
      attempts: (row['attempts'] as num?)?.toInt() ?? 1,
      protocol: row['protocol'].toString(),
      suitability: row['suitability']?.toString() ?? '',
      custom: true,
      customId: row['id'] as int?,
      ageGroup: row['age_group']?.toString() ?? 'براعم وناشئون',
      wrestlingStyle: row['wrestling_style']?.toString() ?? 'كلاهما',
    )).toList();
    return [
      ..._testCatalog.where((test) => _stage != 'براعم' || !test.juniorsOnly),
      ...custom,
    ];
  }

  // Show all five approved capacities even when a category has no test yet.
  List<String> get _capacities => PhysicalCapacityTaxonomy.capacities;

  List<_SubcategoryOption> get _subcategoryOptions {
    final branches = PhysicalCapacityTaxonomy.subcategories[_capacity] ??
        const <String, List<String>>{};
    return [
      for (final entry in branches.entries)
        for (final name in entry.value) _SubcategoryOption(entry.key, name),
    ];
  }

  String get _selectedSubcategoryLabel => _SubcategoryOption(_scope, _category).label;

  List<_TestDefinition> get _visibleTests => _stageTests.where((e) {
    final branch = PhysicalCapacityTaxonomy.classify(e.category);
    return branch.capacity == _capacity &&
        branch.subcategory == _category;
  }).toList();

  @override
  void initState() {
    super.initState();
    _loadAthletes();
    _test = _visibleTests.isEmpty ? null : _visibleTests.first;
  }

  Future<void> _loadAthletes() async {
    final items = await AppDatabase.instance.getAthletes();
    final custom = await AppDatabase.instance.getCustomTests();
    if (!mounted) return;
    setState(() {
      _athletes = items;
      _customTests = custom;
      _loading = false;
    });
  }

  void _clearInputs() {
    for (final controller in _attempts) {
      controller.clear();
    }
    _notes.clear();
    _conditions.clear();
    _invalidAttempt = 'لا توجد';
  }

  Future<void> _save() async {
    if (_selected == null || _test == null) {
      _message('اختر المصارع والاختبار أولاً');
      return;
    }
    if (_stage == 'براعم' && _test!.juniorsOnly) {
      _message('هذا الاختبار غير متاح لمرحلة البراعم في البطارية الحالية');
      return;
    }
    final selectedBranch = PhysicalCapacityTaxonomy.classify(_test!.category);
    if (selectedBranch.capacity != _capacity ||
        selectedBranch.subcategory != _category) {
      _message('الاختبار لا يتبع التصنيف المحدد؛ أعد اختيار النوع والاختبار');
      return;
    }

    final values = _attempts
        .take(_test!.attempts)
        .map((controller) => controller.text.trim())
        .toList();
    if (values.every((value) => value.isEmpty)) {
      _message('أدخل نتيجة واحدة على الأقل');
      return;
    }

    final parsed = <double>[];
    for (var i = 0; i < values.length; i++) {
      if (values[i].isEmpty || _invalidAttempt == '${i + 1}') continue;
      final number = double.tryParse(values[i].replaceAll(',', '.'));
      if (number == null || number < 0) {
        _message('راجع القيم المدخلة؛ يجب أن تكون أرقامًا صحيحة');
        return;
      }
      parsed.add(number);
    }

    if (parsed.isEmpty) {
      _message('لا توجد محاولة صحيحة لحساب النتيجة');
      return;
    }

    final result = _test!.lowerIsBetter
        ? parsed.reduce((a, b) => a < b ? a : b)
        : parsed.reduce((a, b) => a > b ? a : b);

    setState(() => _saving = true);
    try {
      await AppDatabase.instance.addTestRecord(
        athleteId: _selected!.id!,
        testName: _test!.name,
        valuesJson: jsonEncode({
          'category': _test!.category,
          ...PhysicalCapacityTaxonomy.classify(_test!.category).toMap(),
          'custom_test': _test!.custom,
          'custom_test_id': _test!.customId,
          'test_age_group': _test!.ageGroup,
          'test_wrestling_style': _test!.wrestlingStyle,
          'stage': _stage,
          'wrestling_style': _selected!.wrestlingStyle,
          'attempts': values,
          'invalidAttempt': _invalidAttempt,
          'attempt_count': _test!.attempts,
          'lower_is_better': _test!.lowerIsBetter,
          'protocol': _test!.protocol,
          'suitability': _test!.suitability,
          'measurement_conditions': _conditions.text.trim(),
          'notes': _notes.text.trim(),
        }),
        resultValue: result,
        unit: _test!.unit,
        recordedAt: DateTime.now().toIso8601String(),
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      _message('تم حفظ نتيجة ${_test!.name}: $result ${_test!.unit}');
      setState(_clearInputs);
    } catch (error) {
      if (mounted) _message('تعذر حفظ النتيجة: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    for (final controller in _attempts) {
      controller.dispose();
    }
    _notes.dispose();
    _conditions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final test = _test;
    final subcategoryOptions = _subcategoryOptions;
    final visibleTests = _visibleTests;
    return Scaffold(
      appBar: AppBar(title: const Text('البطارية البدنية'), actions: [
        IconButton(
          tooltip: 'إدارة الاختبارات المخصصة',
          icon: const Icon(Icons.tune),
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const TestCatalogScreen()));
            await _loadAthletes();
            if (mounted) setState(() {
              _test = _visibleTests.isEmpty
                  ? null
                  : (_visibleTests.contains(_test) ? _test : _visibleTests.first);
            });
          },
        ),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _athletes.isEmpty
              ? const Center(child: Text('أضف مصارعًا أولاً من شاشة إدارة المصارعين'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'بطارية اختبارات البراعم والناشئين',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'اختر المرحلة والاختبار، ثم سجل المحاولات. تحفظ النتائج بتاريخ القياس داخل سجل المصارع.',
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'تنبيه مسؤولية: اختيار الاختبار وطريقة تطبيقه وملاءمته لعمر اللاعب وحالته وخبرته، وتجهيز أدواته والإشراف على تنفيذه وتفسير نتائجه، مسؤولية المدرب. وجود الاختبار في التطبيق لا يعني تقنينه أو ملاءمته تلقائيًا لكل لاعب.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Athlete>(
                      value: _selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'اختر المصارع',
                        border: OutlineInputBorder(),
                      ),
                      items: _athletes
                          .map((athlete) => DropdownMenuItem(
                                value: athlete,
                                child: Text(athlete.name),
                              ))
                          .toList(),
                      onChanged: (value) => setState(() {
                        _selected = value;
                        _test = _visibleTests.isEmpty
                            ? null
                            : (_visibleTests.contains(_test) ? _test : _visibleTests.first);
                        _clearInputs();
                      }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _stage,
                      decoration: const InputDecoration(
                        labelText: 'المرحلة السنية المعتمدة للتسجيل',
                        border: OutlineInputBorder(),
                      ),
                      items: const ['براعم', 'ناشئين']
                          .map((stage) => DropdownMenuItem(
                                value: stage,
                                child: Text(stage),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _stage = value;
                          if (!_capacities.contains(_capacity) && _capacities.isNotEmpty) {
                            _capacity = _capacities.first;
                          }
                          final options = _subcategoryOptions;
                          if (!options.any((option) => option.name == _category)) {
                            _scope = options.isEmpty ? '' : options.first.scope;
                            _category = options.isEmpty ? '' : options.first.name;
                          }
                          _test = _visibleTests.isEmpty ? null : _visibleTests.first;
                          _clearInputs();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _capacities.contains(_capacity) ? _capacity : (_capacities.isEmpty ? null : _capacities.first),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'القدرة البدنية الرئيسية',
                        border: OutlineInputBorder(),
                      ),
                      items: _capacities.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _capacity = value;
                          final options = _subcategoryOptions;
                          _scope = options.isEmpty ? '' : options.first.scope;
                          _category = options.isEmpty ? '' : options.first.name;
                          _test = _visibleTests.isEmpty ? null : _visibleTests.first;
                          _clearInputs();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: subcategoryOptions.any((option) => option.label == _selectedSubcategoryLabel)
                          ? _selectedSubcategoryLabel
                          : (subcategoryOptions.isEmpty ? null : subcategoryOptions.first.label),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'العنصر الفرعي',
                        helperText: 'اختر عنصرًا فرعيًا من القائمة المعتمدة لهذا العنصر البدني.',
                        border: OutlineInputBorder(),
                      ),
                      items: subcategoryOptions
                          .map((option) => DropdownMenuItem(
                                value: option.label,
                                child: Text(option.label),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        final selected = subcategoryOptions.firstWhere((option) => option.label == value);
                        setState(() {
                          _scope = selected.scope;
                          _category = selected.name;
                          _test = _visibleTests.isEmpty ? null : _visibleTests.first;
                          _clearInputs();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (visibleTests.isNotEmpty)
                      DropdownButtonFormField<_TestDefinition>(
                        value: visibleTests.contains(test) ? test : visibleTests.first,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'الاختبار المتاح لهذا النوع',
                          border: OutlineInputBorder(),
                        ),
                        items: visibleTests
                            .map((item) => DropdownMenuItem(
                                  value: item,
                                  child: Text(item.name),
                                ))
                            .toList(),
                        onChanged: (value) => setState(() {
                          _test = value;
                          _clearInputs();
                        }),
                      )
                    else
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('لا يوجد اختبار مضاف لهذا النوع حتى الآن. يمكنك إضافته من إدارة الاختبارات المخصصة، وسيظهر هنا بعد ربطه بالتصنيف الصحيح.'),
                        ),
                      ),
                    if (test != null) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (test.custom) const Chip(label: Text('اختبار مخصص')),
                              Text('وحدة القياس المعتمدة لهذا الاختبار: ${test.unit}',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              const Text('لا يمكن تغيير الوحدة من شاشة التسجيل؛ كل اختبار يحفظ نتيجته بوحدته المحددة في بطاقة الاختبار.',
                                  style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                              const SizedBox(height: 6),
                              Text('عدد المحاولات: ${test.attempts}'),
                              const SizedBox(height: 6),
                              Text('طريقة حساب الأفضل: ${test.lowerIsBetter ? 'أقل زمن' : 'أعلى نتيجة'}'),
                              const SizedBox(height: 6),
                              Text('الملاءمة: ${test.suitability}'),
                              const Divider(),
                              Text(test.protocol),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < test.attempts; i++) ...[
                        TextField(
                          controller: _attempts[i],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'المحاولة ${i + 1} — ${test.unit}',
                            helperText: 'أدخل قيمة رقمية بوحدة هذا الاختبار فقط: ${test.unit}',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (test.attempts > 1)
                        DropdownButtonFormField<String>(
                          value: _invalidAttempt,
                          decoration: const InputDecoration(
                            labelText: 'المحاولة غير الصحيحة',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem(value: 'لا توجد', child: Text('لا توجد')),
                            ...List.generate(test.attempts, (index) {
                              final value = '${index + 1}';
                              return DropdownMenuItem(
                                value: value,
                                child: Text('المحاولة $value'),
                              );
                            }),
                          ],
                          onChanged: (value) => setState(
                              () => _invalidAttempt = value ?? 'لا توجد'),
                        ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _conditions,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'ظروف القياس (الأداة، الأرضية، طريقة التوقيت، وزن الأداة...)',
                          helperText: 'سجل الظروف التي يجب تكرارها عند إعادة الاختبار للمقارنة.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notes,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات المدرب (اختياري)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save),
                        label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ نتيجة الاختبار'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'تنبيه: هذه قائمة تشغيل أولية. الاختبارات المتخصصة أو المعدلة لا تصبح محكًا معياريًا إلا بعد التحقق من الصدق والثبات والملاءمة العمرية. يجب إيقاف الاختبار عند الألم أو ظهور أعراض غير طبيعية.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                  ],
                ),
    );
  }
}
