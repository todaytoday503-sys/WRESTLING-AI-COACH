import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/demo_cycle_report_pdf.dart';

class DemoCycleReportScreen extends StatelessWidget {
  final Map<String, Object?> report;

  const DemoCycleReportScreen({super.key, required this.report});

  Widget _section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );

  String _value(Object? value) => value == null ? 'غير مسجل' : value.toString();

  @override
  Widget build(BuildContext context) {
    final tests = (report['latest_tests'] as List).cast<Map<String, Object?>>();
    final goals = (report['selected_goals'] as List).cast<String>();
    final drills = (report['example_drills'] as List).cast<String>();
    final comparison = report['comparison'] as Map<String, Object?>?;
    final limitations = (report['limitations'] as List).cast<String>();
    return Scaffold(
      appBar: AppBar(title: const Text('التقرير التحليلي التجريبي')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          FilledButton.icon(
            onPressed: () async {
              try {
                final bytes = await DemoCycleReportPdf.build(report);
                await Printing.layoutPdf(
                  onLayout: (_) async => bytes,
                  name: 'WAC_demo_cycle_report.pdf',
                );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('تعذر إعداد ملف PDF: $error')),
                );
              }
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('تصدير التقرير أو طباعته PDF'),
          ),
          const SizedBox(height: 8),
          Card(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.science_outlined),
                  SizedBox(width: 8),
                  Expanded(child: Text(
                    'بيانات افتراضية — تقرير توضيحي لا يمثل تقييمًا علميًا نهائيًا أو توصية آلية.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  )),
                ],
              ),
            ),
          ),
          _section('1. ملف المصارع', [
            Text('الاسم: ${_value(report['athlete_name'])}'),
            Text('الأسلوب: ${_value(report['wrestling_style'])}'),
            Text('الخبرة التدريبية: ${_value(report['experience_years'])} سنة'),
          ]),
          _section('2. نتائج الاختبارات والقياسات المسجلة', [
            if (tests.isEmpty) const Text('لا توجد نتائج اختبار رقمية متاحة في هذا السيناريو.'),
            ...tests.map((test) => ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(_value(test['test_name'])),
              subtitle: Text('${_value(test['result_value'])} ${_value(test['unit'])} • ${_value(test['recorded_at'])}'),
            )),
            const Text('تُعرض القيم كما سُجلت، دون تصنيف معياري أو استنتاج تشخيصي.'),
          ]),
          _section('3. أهداف التطوير المختارة من المستخدم', [
            if (goals.isEmpty) const Text('لم يتم اختيار أهداف في هذا السيناريو.'),
            ...goals.map((goal) => Text('• $goal')),
          ]),
          _section('4. البرنامج التدريبي والتدريبات النموذجية', [
            Text('النموذج: ${_value(report['training_model'])}'),
            Text('الهدف العام: ${_value(report['model_objective'])}'),
            if (drills.isEmpty) const Text('لا توجد تدريبات نموذجية مسجلة.'),
            ...drills.map((drill) => Text('• $drill')),
            const Text('الربط هنا توضيحي من النموذج المختار، وليس توليدًا آليًا موثقًا أو اعتمادًا للجرعات.'),
          ]),
          _section('5. متابعة الحمل الحسابي', [
            Text('RPE: ${_value(report['rpe'])} / 10'),
            Text('المدة الفعلية المدخلة: ${_value(report['actual_duration_minutes'])} دقيقة'),
            Text('الحمل الوصفي: ${_value(report['session_load_au'])} وحدة اعتباطية (RPE × المدة)'),
            const Text('هذه قيمة وصفية للمثال فقط؛ لا تمثل حدًا آمنًا أو قرارًا بزيادة/خفض الحمل.'),
          ]),
          _section('6. إعادة القياس والمقارنة', [
            if (comparison == null)
              const Text('لم تُدخل مقارنة لاحقة لهذا السيناريو.')
            else ...[
              Text('الاختبار: ${_value(comparison['test_name'])}'),
              Text('القياس السابق: ${_value(comparison['baseline'])}'),
              Text('القياس اللاحق: ${_value(comparison['follow_up'])}'),
              Text('الفرق الرقمي: ${_value(comparison['difference'])} ${_value(comparison['unit'])}'),
              Text('التغير النسبي: ${comparison['percent_change'] == null ? 'غير متاح عندما تكون القيمة الأساسية صفرًا' : '${(comparison['percent_change'] as num).toStringAsFixed(2)}%'}'),
              Text('اتجاه القيمة: ${_value(comparison['numeric_direction'] ?? comparison['direction'])}'),
              Text(_value(comparison['interpretation'])),
            ],
          ]),
          _section('7. منهج التحليل وحدوده', [
            Text(_value(report['analysis_type'])),
            ...limitations.map((item) => Text('• $item')),
          ]),
        ],
      ),
    );
  }
}
