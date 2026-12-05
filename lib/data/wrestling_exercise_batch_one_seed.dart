import 'dart:convert';
import 'dart:io';

/// User-provided first batch of 100 wrestler strength, power and plyometric drills.
/// The source dosage ranges are retained as provisional suggestions, not validated norms.
const String _batchOneCompressedJson = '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';

const String wrestlingExerciseBatchOneSource =
    'مكتبة تدريبات المصارعين – الدفعة الأولى (1–100)';

String _batchOneSubcategory(int n) {
  if (n <= 20) return 'قوة الطرف السفلي';
  if (n <= 35) return 'قوة السحب والقبضة للجزء العلوي';
  if (n <= 50) return 'قوة الدفع والكتف للجزء العلوي';
  if (n <= 62) return 'الرفعات الأولمبية والتدريبات الباليستية';
  if (n <= 70) return 'القدرة العضلية باستخدام الكرات الطبية';
  if (n <= 86) return 'البليومترك';
  if (n <= 96) return 'قوة وثبات الجذع';
  if (n <= 98) return 'قوة عضلات الرقبة';
  return 'قوة القبضة والساعد';
}

List<Map<String, Object?>> _buildWrestlingExerciseBatchOne() {
  final decoded = jsonDecode(
    utf8.decode(gzip.decode(base64.decode(_batchOneCompressedJson))),
  ) as List<dynamic>;
  const safety =
      'تُختار الجرعة من المدى الوارد وفق عمر اللاعب ووزنه ومستواه ومرحلة الموسم؛ لا توجد جرعة واحدة أفضل للجميع. يوصى بإشراف مدرب في تدريبات الأثقال والبليومترك والرقبة، مع إيقاف الأداء عند الألم أو فقدان التحكم.';
  return decoded.map((raw) {
    final row = raw as List<dynamic>;
    final number = (row[0] as num).toInt();
    final name = row[1].toString();
    final purpose = row[2].toString();
    final steps = row[3].toString();
    final equipment = row[4].toString();
    final dosage = row[5].toString();
    final rest = row[6].toString();
    final subcategory = _batchOneSubcategory(number);
    final mainCapacity =
        number >= 51 && number <= 86 ? 'القدرة العضلية' : 'القوة العضلية';
    return <String, Object?>{
      'name': name,
      'category': 'قدرات بدنية عامة',
      'description': purpose,
      'steps': steps,
      'targets': '$mainCapacity، $subcategory؛ $purpose',
      'situation':
          'إعداد بدني للمصارعة ضمن محور $subcategory؛ الغرض المسجل في المادة: $purpose',
      'focus':
          'تنفيذ خطوات الأداء الواردة في المادة مع ضبط التقنية والتحكم وجودة التكرار؛ لا تتضمن المادة توصيفًا لمهارة مصارعة محددة لهذا التدريب.',
      'errors': null,
      'progression': null,
      'regression': null,
      'contra': null,
      'equipment': equipment,
      'dosage': '$dosage الراحة بين المجموعات: $rest',
      'safety': safety,
      'age': 'براعم وناشئون',
      'source_title': wrestlingExerciseBatchOneSource,
      'source_author': 'ملف مقدم من المستخدم؛ المؤلف غير مذكور',
      'source_year': null,
      'source_page': 'البند رقم $number؛ رقم الصفحة التفصيلي غير مثبت',
      'source_url': null,
      'coach_notes':
          'المصدر: $wrestlingExerciseBatchOneSource، بند $number. الفئة الفرعية: $subcategory. يذكر الملف مستويي مبتدئ ومتقدم ولا يحدد فئة عمرية أو أسلوب مصارعة خاصًا بكل تدريب؛ يلزم قرار المدرب. الجرعة منقولة كما وردت وليست معيارًا مقننًا أو دراسة مستقلة لهذا التدريب.',
    };
  }).toList(growable: false);
}

/// All 100 entries are available to the plan/unit generator as draft proposals.
final List<Map<String, Object?>> wrestlingExerciseBatchOneSeed =
    _buildWrestlingExerciseBatchOne();
