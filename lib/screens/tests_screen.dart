import 'dart:convert';
import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';

class TestsScreen extends StatefulWidget {
  const TestsScreen({super.key});

  @override
  State<TestsScreen> createState() => _TestsScreenState();
}

class _TestsScreenState extends State<TestsScreen> {
  Athlete? _selected;
  List<Athlete> _athletes = [];
  final List<TextEditingController> _attempts =
      List.generate(3, (_) => TextEditingController());
  String _invalidAttempt = 'لا توجد';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAthletes();
  }

  Future<void> _loadAthletes() async {
    final items = await AppDatabase.instance.getAthletes();
    if (!mounted) return;
    setState(() { _athletes = items; _loading = false; });
  }

  Future<void> _save() async {
    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف مصارعاً واختره أولاً')));
      return;
    }
    final values = _attempts.map((c) => c.text.trim()).toList();
    if (values.every((v) => v.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل محاولة واحدة على الأقل')));
      return;
    }
    final valid = <double>[];
    for (var i = 0; i < values.length; i++) {
      final number = double.tryParse(values[i]);
      if (number != null && values[i].isNotEmpty && _invalidAttempt != '${i + 1}') {
        valid.add(number);
      }
    }
    final best = valid.isEmpty ? null : valid.reduce((a, b) => a > b ? a : b);
    await AppDatabase.instance.addTestRecord(
      athleteId: _selected!.id!,
      testName: 'الوثب العريض من الثبات',
      valuesJson: jsonEncode({'attempts': values, 'invalidAttempt': _invalidAttempt}),
      resultValue: best,
      unit: 'سم',
      recordedAt: DateTime.now().toIso8601String(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(best == null ? 'تم حفظ المحاولات' : 'تم الحفظ - أفضل محاولة: $best سم')));
    for (final c in _attempts) { c.clear(); }
    setState(() => _invalidAttempt = 'لا توجد');
  }

  @override
  void dispose() {
    for (final c in _attempts) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الاختبارات البدنية')),
      body: _loading ? const Center(child: CircularProgressIndicator()) :
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('تسجيل الوثب العريض من الثبات',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        DropdownButtonFormField<Athlete>(
          value: _selected,
          decoration: const InputDecoration(labelText: 'اختر المصارع'),
          items: _athletes.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
          onChanged: (value) => setState(() => _selected = value),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < 3; i++) ...[
          TextField(controller: _attempts[i], keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'المحاولة ${i + 1} (سم)')),
          const SizedBox(height: 10),
        ],
        DropdownButtonFormField<String>(
          value: _invalidAttempt,
          decoration: const InputDecoration(labelText: 'المحاولة غير الصحيحة'),
          items: ['لا توجد', '1', '2', '3'].map((v) =>
            DropdownMenuItem(value: v, child: Text(v == 'لا توجد' ? v : 'المحاولة $v'))).toList(),
          onChanged: (v) => setState(() => _invalidAttempt = v ?? 'لا توجد'),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: _save,
          icon: const Icon(Icons.save), label: const Text('حفظ نتيجة الاختبار')),
        const SizedBox(height: 12),
        const Text('يُسجل التطبيق المحاولات الثلاث ويستبعد المحاولة المحددة كغير صحيحة عند حساب أفضل نتيجة.',
          style: TextStyle(color: Colors.blueGrey)),
      ]),
    );
  }
}
