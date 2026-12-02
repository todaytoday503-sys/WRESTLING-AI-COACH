import 'package:flutter/material.dart';

import '../database/app_database.dart';
import 'demo_training_cycle_screen.dart';

class DemoTrainingModelsScreen extends StatefulWidget {
  const DemoTrainingModelsScreen({super.key});

  @override
  State<DemoTrainingModelsScreen> createState() => _DemoTrainingModelsScreenState();
}

class _DemoTrainingModelsScreenState extends State<DemoTrainingModelsScreen> {
  late Future<List<Map<String, Object?>>> _athletes;

  @override
  void initState() {
    super.initState();
    _athletes = AppDatabase.instance.getDemoAthletes();
  }

  static const _models = <Map<String, Object?>>[
    {
      'title': 'نموذج تأسيسي للمصارعة',
      'age': 'البراعم',
      'style': 'حرة ورومانية',
      'duration': 'مثال توضيحي: 8 أسابيع',
      'objective': 'التعرف على الوقفة والتحرك والاتزان والتحكم في المسافة والمهارات الأساسية.',
      'goals': ['التحكم الحركي والاتزان', 'التوافق وسرعة الاستجابة', 'الوقفة والتحرك والتمركز', 'أساسيات الهجوم والدفاع'],
      'sessions': [
        {
          'title': 'الوحدة الأولى: الحركة والتحكم',
          'focus': 'الوقفة الأساسية، التحرك للأمام والخلف والجانبين، والمحافظة على المسافة.',
          'drills': ['تدريبات التحرك في وضع المصارعة', 'تدريبات تغيير الاتجاه استجابة لإشارة', 'تدريبات الحفاظ على الوقفة والاتزان مع شريك']
        },
        {
          'title': 'الوحدة الثانية: المهارات الأساسية',
          'focus': 'الربط بين تغيير المستوى والدخول الفني والتحكم الآمن.',
          'drills': ['تدريبات تغيير المستوى', 'تدريبات الدخول الفني دون مقاومة ثم بمقاومة متدرجة', 'تدريبات استعادة الوقفة بعد المحاولة']
        },
        {
          'title': 'الوحدة الثالثة: مواقف لعب مبسطة',
          'focus': 'اتخاذ القرار في مواقف لعب قصيرة ومقيدة.',
          'drills': ['تدريبات المحافظة على المسافة', 'تدريبات مسك المنافس والتحكم في الذراعين', 'ألعاب مواقف هجومية ودفاعية بقواعد مبسطة']
        },
      ],
    },
    {
      'title': 'نموذج تطوير الانتقال بين الهجوم والدفاع',
      'age': 'الناشئون',
      'style': 'المصارعة الحرة',
      'duration': 'مثال توضيحي: 6 أسابيع',
      'objective': 'تطوير الربط بين بدء الهجوم والاستجابة للدفاع والتحول إلى موقف مضاد.',
      'goals': ['سرعة الاستجابة الحركية', 'توقيت الهجوم', 'الدفاع ضد الاختراق', 'الانتقال من الدفاع إلى الهجوم المضاد'],
      'sessions': [
        {
          'title': 'الوحدة الأولى: بدء الهجوم',
          'focus': 'قراءة المسافة وتوقيت الدخول إلى الهجوم.',
          'drills': ['تدريبات الخداع وتغيير المستوى', 'تدريبات الدخول للهجوم على الرجلين', 'تدريبات اختيار توقيت الهجوم وفق حركة الشريك']
        },
        {
          'title': 'الوحدة الثانية: الدفاع والهجوم المضاد',
          'focus': 'التعرف على إشارات الاختراق وتنفيذ استجابة دفاعية مناسبة.',
          'drills': ['تدريبات إيقاف الاختراق', 'تدريبات استعادة الاتزان والتحكم', 'تدريبات التحول إلى هجوم مضاد من موقف دفاعي']
        },
        {
          'title': 'الوحدة الثالثة: مواقف انتقالية',
          'focus': 'اتخاذ القرار بين استكمال الهجوم أو الدفاع أو التحول.',
          'drills': ['تدريبات مواقف تبدأ بهجوم غير مكتمل', 'تدريبات انتقال الهجوم والدفاع مع شريك', 'مواقف نزال مقيدة مع تسجيل قرارات اللاعب']
        },
      ],
    },
    {
      'title': 'نموذج التحكم في مسكات الجذع والرميات',
      'age': 'الناشئون',
      'style': 'المصارعة الرومانية',
      'duration': 'مثال توضيحي: 6 أسابيع',
      'objective': 'تحسين التحكم في الجذع والذراعين والتمركز والربط بين المسكة والتحضير للرمي.',
      'goals': ['القوة الخاصة في مواقف المسك', 'التحكم في الجذع والذراعين', 'التمركز وتغيير اتجاه القوة', 'الربط الفني بين المسكة والرمي'],
      'sessions': [
        {
          'title': 'الوحدة الأولى: المسك والتحكم',
          'focus': 'بناء وضع آمن ومستقر للمسك والتحكم في الذراعين والجذع.',
          'drills': ['تدريبات الدخول إلى المسكة', 'تدريبات المحافظة على المسكة مع تحرك الشريك', 'تدريبات تغيير اتجاه السيطرة']
        },
        {
          'title': 'الوحدة الثانية: التحضير للرمي',
          'focus': 'الربط بين التمركز وتحريك المنافس والتحضير الفني.',
          'drills': ['تدريبات التمركز قبل الرمي', 'تدريبات تحريك المنافس من مسكة الجذع', 'تدريبات الربط بين المسكة والتحضير الفني']
        },
        {
          'title': 'الوحدة الثالثة: تطبيق موقفي',
          'focus': 'اختيار الحل الفني وفق مقاومة الشريك وموقف النزال.',
          'drills': ['تدريبات استعادة المسكة عند فقد السيطرة', 'تدريبات مواقف هجومية من أعلى الجذع', 'مواقف مصارعة مقيدة مع تقييم فني وصفي']
        },
      ],
    },
  ];

  Widget _sectionTitle(String value) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  Widget _modelCard(Map<String, Object?> model) {
    final goals = model['goals'] as List<String>;
    final sessions = model['sessions'] as List<Map<String, Object?>>;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: const Icon(Icons.menu_book_outlined),
        title: Text(model['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${model['age']} • ${model['style']} • ${model['duration']}'),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          Align(alignment: Alignment.centerRight, child: Text('الهدف العام: ${model['objective']}')),
          _sectionTitle('أهداف مقترحة للاختيار'),
          ...goals.map((goal) => ListTile(
            dense: true,
            leading: const Icon(Icons.flag_outlined, size: 18),
            title: Text(goal),
            contentPadding: EdgeInsets.zero,
          )),
          _sectionTitle('نموذج الوحدات والتدريبات'),
          ...sessions.map((session) {
            final drills = session['drills'] as List<String>;
            return Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(session['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(session['focus'] as String),
                  const SizedBox(height: 6),
                  ...drills.map((drill) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  '),
                      Expanded(child: Text(drill)),
                    ]),
                  )),
                  const Text('الجرعات والمجموعات والتكرارات والراحة والشدة: يحددها المدرب بعد مراجعة المصدر وملاءمة المصارعين.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                ]),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _athleteRoster() => FutureBuilder<List<Map<String, Object?>>>(
    future: _athletes,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) return Text('تعذر تحميل اللاعبين التجريبيين: ${snapshot.error}');
      final athletes = snapshot.data ?? [];
      if (athletes.isEmpty) return const Text('لم يتم العثور على مجموعة اللاعبين التجريبية في قاعدة البيانات.');
      return Column(children: athletes.map((athlete) => ListTile(
        dense: true,
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(athlete['name']?.toString() ?? 'لاعب تجريبي'),
        subtitle: Text('${athlete['wrestling_style'] ?? 'غير محدد'} • ${athlete['training_experience_years'] ?? '—'} سنة خبرة تدريبية • بيانات افتراضية'),
      )).toList());
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('النماذج التدريبية التجريبية')),
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Row(children: [
                Icon(Icons.info_outline),
                SizedBox(width: 8),
                Expanded(child: Text('بيئة تجريبية تعليمية', style: TextStyle(fontWeight: FontWeight.bold))),
              ]),
              SizedBox(height: 8),
              Text('جميع أسماء اللاعبين وبياناتهم ونتائجهم وأهدافهم وبرامجهم هنا افتراضية. هذه النماذج لشرح طريقة الاستخدام وليست برامج معتمدة أو وصفات تدريبية جاهزة للتطبيق.'),
              SizedBox(height: 6),
              Text('لا تُحفظ هذه النماذج ضمن برامج المدرب الحقيقية، ولا تُستخدم بياناتها لإصدار أحكام أو توصيات آلية عن مستوى لاعب حقيقي.',
                style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
            ]),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('ابدأ محاكاة دورة تدريبية تجريبية',
              style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('اختيار مصارع، مراجعة قياساته، تحديد أهداف، محاكاة الحمل، ثم مقارنة إعادة قياس افتراضية دون حفظ.'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const DemoTrainingCycleScreen(),
            )),
          ),
        ),
        _sectionTitle('اللاعبون التجريبيون'),
        _athleteRoster(),
        _sectionTitle('نماذج البرامج المقترحة'),
        ..._models.map(_modelCard),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text('ملاحظة علمية: أسماء الأهداف والتدريبات الواردة أمثلة توضيحية. يلزم ربط كل تدريب بمصدر علمي مناسب للفئة العمرية والأسلوب، ومراجعة محتواه وجرعته واعتماده من المدرب قبل إدراجه في برنامج حقيقي.'),
          ),
        ),
      ],
    ),
  );
}
