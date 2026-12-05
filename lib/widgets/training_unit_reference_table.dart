import 'package:flutter/material.dart';

/// Compact, horizontally scrollable training-unit sheet inspired by the
/// coach-provided paper template. Missing source fields remain blank.
class TrainingUnitReferenceTable extends StatelessWidget {
  final Map<String, Object?> session;
  final List<Map<String, Object?>> exercises;
  final int unitNumber;

  const TrainingUnitReferenceTable({
    super.key,
    required this.session,
    required this.exercises,
    required this.unitNumber,
  });

  String _value(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text == 'null' ? '' : text;
  }

  String _minutes(Object? value) {
    final text = _value(value);
    return text.isEmpty ? '' : '$text د';
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(_value(session['session_date']));
    final dateText = date == null ? '' : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final total = _value(session['duration_minutes']);
    final warm = _value(session['warmup_minutes']);
    final main = _value(session['main_minutes']);
    final cool = _value(session['cooldown_minutes']);
    final columns = const [
      DataColumn(label: Text('المرحلة')),
      DataColumn(label: Text('الشرح / التدريب')),
      DataColumn(label: Text('التكرار والمجموعات')),
      DataColumn(label: Text('الراحة')),
      DataColumn(label: Text('زمن الأداء')),
      DataColumn(label: Text('الزمن الكلي')),
      DataColumn(label: Text('الأدوات')),
      DataColumn(label: Text('الأهداف الإجرائية')),
    ];
    DataRow phaseRow(String phase, String description, String minutes) => DataRow(
      color: WidgetStatePropertyAll(Colors.blueGrey.withValues(alpha: 0.08)),
      cells: [
        DataCell(Text(phase, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(SizedBox(width: 220, child: Text(description, maxLines: 4, overflow: TextOverflow.ellipsis))),
        const DataCell(Text('')),
        const DataCell(Text('')),
        const DataCell(Text('')),
        DataCell(Text(minutes)),
        const DataCell(Text('')),
        const DataCell(Text('')),
      ],
    );
    final rows = <DataRow>[
      phaseRow('المرحلة التحضيرية', _value(session['warmup']), _minutes(warm)),
      phaseRow('المرحلة الأساسية', exercises.isEmpty ? _value(session['main_content']) : 'التسلسل التفصيلي للتدريبات موضح في الصفوف التالية', _minutes(main)),
      ...exercises.map((exercise) {
        final sets = _value(exercise['sets']);
        final reps = _value(exercise['reps']);
        final dosage = [if (sets.isNotEmpty) '$sets مجموعات', if (reps.isNotEmpty) '$reps تكرار'].join(' × ');
        return DataRow(cells: [
          DataCell(Text(_value(exercise['category']))),
          DataCell(SizedBox(width: 220, child: Text(_value(exercise['exercise_name']), maxLines: 4, overflow: TextOverflow.ellipsis))),
          DataCell(Text(dosage)),
          DataCell(Text(_value(exercise['rest_seconds']).isEmpty ? '' : '${exercise['rest_seconds']} ث')),
          DataCell(Text(_value(exercise['work_seconds']).isEmpty ? '' : '${exercise['work_seconds']} ث')),
          const DataCell(Text('')),
          DataCell(SizedBox(width: 130, child: Text(_value(exercise['equipment']), maxLines: 3, overflow: TextOverflow.ellipsis))),
          DataCell(SizedBox(width: 180, child: Text(_value(exercise['objective_link']), maxLines: 4, overflow: TextOverflow.ellipsis))),
        ]);
      }),
      phaseRow('المرحلة الختامية', _value(session['cooldown']), _minutes(cool)),
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Text('الوحدة التدريبية رقم $unitNumber', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 8, children: [
            Text('التاريخ: $dateText'),
            Text('المرحلة: ${_value(session['phase'])}'),
            Text('الزمن: ${_minutes(total)}'),
            Text('الشدة: ${_value(session['intensity'])}'),
            Text('الهدف: ${_value(session['objective'])}'),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Chip(label: Text('الإحماء: ${_minutes(warm)}')),
            Chip(label: Text('الرئيسي: ${_minutes(main)}')),
            Chip(label: Text('التهدئة: ${_minutes(cool)}')),
          ]),
          const SizedBox(height: 8),
          if (exercises.isEmpty)
            const Text('لم تُربط تدريبات تفصيلية بهذه الوحدة بعد.'),
          if (exercises.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                headingRowHeight: 48,
                dataRowMinHeight: 54,
                dataRowMaxHeight: 100,
                columns: columns,
                rows: rows,
              ),
            ),
          const Text(
            'تُترك الخانات التي لا تتوافر لها بيانات في سجل التدريب فارغة، ولا تُستنتج جرعات أو أدوات غير مسجلة.',
            style: TextStyle(fontSize: 11, color: Colors.blueGrey),
          ),
        ]),
      ),
    );
  }
}
