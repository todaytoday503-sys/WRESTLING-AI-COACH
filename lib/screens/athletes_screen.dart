import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';

class AthletesScreen extends StatefulWidget {
  const AthletesScreen({super.key});

  @override
  State<AthletesScreen> createState() => _AthletesScreenState();
}

class _AthletesScreenState extends State<AthletesScreen> {
  late Future<List<Athlete>> _athletes;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() => _athletes = AppDatabase.instance.getAthletes();

  Future<void> _addAthlete() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final birthDate = TextEditingController();
    final height = TextEditingController();
    final maturity = TextEditingController();
    final notes = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة مصارع'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'اسم المصارع *'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'أدخل الاسم' : null),
                const SizedBox(height: 10),
                TextFormField(controller: birthDate, decoration: const InputDecoration(labelText: 'تاريخ الميلاد (YYYY-MM-DD)')),
                const SizedBox(height: 10),
                TextFormField(controller: height, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الطول (سم)')),
                const SizedBox(height: 10),
                TextFormField(controller: maturity,
                  decoration: const InputDecoration(labelText: 'النضج البيولوجي (اختياري)')),
                const SizedBox(height: 10),
                TextFormField(controller: notes, maxLines: 2,
                  decoration: const InputDecoration(labelText: 'ملاحظات')),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            final parsedHeight = double.tryParse(height.text.trim());
            await AppDatabase.instance.addAthlete(Athlete(
              name: name.text.trim(),
              birthDate: birthDate.text.trim().isEmpty ? null : birthDate.text.trim(),
              heightCm: parsedHeight,
              biologicalMaturity: maturity.text.trim().isEmpty ? null : maturity.text.trim(),
              notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
              createdAt: DateTime.now().toIso8601String(),
            ));
            if (dialogContext.mounted) Navigator.pop(dialogContext, true);
          }, child: const Text('حفظ')),
        ],
      ),
    );
    if (saved == true && mounted) setState(_refresh);
    name.dispose(); birthDate.dispose(); height.dispose(); maturity.dispose(); notes.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة المصارعين')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addAthlete,
        icon: const Icon(Icons.person_add),
        label: const Text('إضافة مصارع'),
      ),
      body: FutureBuilder<List<Athlete>>(
        future: _athletes,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return Center(child: Text('حدث خطأ: ${snapshot.error}'));
          final athletes = snapshot.data ?? [];
          if (athletes.isEmpty) {
            return const Center(child: Text('لا توجد أسماء مسجلة حتى الآن\nاضغط «إضافة مصارع» للبدء.',
              textAlign: TextAlign.center));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: athletes.length,
            itemBuilder: (context, index) {
              final athlete = athletes[index];
              return Card(child: ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(athlete.name),
                subtitle: Text([
                  if (athlete.birthDate != null) 'الميلاد: ${athlete.birthDate}',
                  if (athlete.heightCm != null) 'الطول: ${athlete.heightCm} سم',
                  if (athlete.biologicalMaturity != null) 'النضج: ${athlete.biologicalMaturity}',
                ].join(' • ').isEmpty ? 'لا توجد بيانات إضافية' : [
                  if (athlete.birthDate != null) 'الميلاد: ${athlete.birthDate}',
                  if (athlete.heightCm != null) 'الطول: ${athlete.heightCm} سم',
                  if (athlete.biologicalMaturity != null) 'النضج: ${athlete.biologicalMaturity}',
                ].join(' • ')),
              ));
            },
          );
        },
      ),
    );
  }
}
