import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import 'weight_screen.dart';
import 'athlete_history_screen.dart';

class AthletesScreen extends StatefulWidget {
  const AthletesScreen({super.key});

  @override
  State<AthletesScreen> createState() => _AthletesScreenState();
}

class _AthletesScreenState extends State<AthletesScreen> {
  late Future<List<Athlete>> athletes;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    athletes = AppDatabase.instance.getAthletes();
  }

  Future<void> add() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final birth = TextEditingController();
    final height = TextEditingController();
    final maturity = TextEditingController();
    final notes = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة مصارع'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'اسم المصارع *'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'أدخل الاسم'
                      : null,
                ),
                TextFormField(
                  controller: birth,
                  decoration: const InputDecoration(
                    labelText: 'تاريخ الميلاد YYYY-MM-DD',
                  ),
                ),
                TextFormField(
                  controller: height,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الطول (سم)'),
                ),
                TextFormField(
                  controller: maturity,
                  decoration: const InputDecoration(
                    labelText: 'النضج البيولوجي (اختياري)',
                  ),
                ),
                TextFormField(
                  controller: notes,
                  decoration: const InputDecoration(labelText: 'ملاحظات'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await AppDatabase.instance.addAthlete(
                Athlete(
                  name: name.text.trim(),
                  birthDate: birth.text.trim().isEmpty ? null : birth.text.trim(),
                  heightCm: double.tryParse(height.text.trim()),
                  biologicalMaturity:
                      maturity.text.trim().isEmpty ? null : maturity.text.trim(),
                  notes: notes.text.trim(),
                  createdAt: DateTime.now().toIso8601String(),
                ),
              );
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    name.dispose();
    birth.dispose();
    height.dispose();
    maturity.dispose();
    notes.dispose();

    if (saved == true && mounted) {
      setState(load);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة المصارعين')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: add,
        icon: const Icon(Icons.person_add),
        label: const Text('إضافة مصارع'),
      ),
      body: FutureBuilder<List<Athlete>>(
        future: athletes,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('خطأ: ${snapshot.error}'));
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('لا توجد أسماء مسجلة حتى الآن'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final athlete = items[index];
              final details = <String>[
                if (athlete.birthDate != null && athlete.birthDate!.isNotEmpty)
                  'الميلاد: ${athlete.birthDate}',
                if (athlete.heightCm != null)
                  'الطول: ${athlete.heightCm} سم',
                if (athlete.biologicalMaturity != null &&
                    athlete.biologicalMaturity!.isNotEmpty)
                  'النضج: ${athlete.biologicalMaturity}',
              ];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(athlete.name),
                  subtitle: Text(
                    details.isEmpty ? 'لا توجد بيانات إضافية' : details.join(' • '),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WeightScreen(athlete: athlete),
                      ),
                    );
                  },
                  trailing: IconButton(
                    tooltip: 'سجل الاختبارات',
                    icon: const Icon(Icons.history),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AthleteHistoryScreen(athlete: athlete),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
