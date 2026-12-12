import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';
import 'athlete_history_screen.dart';
import 'weight_screen.dart';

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
    final teams = await AppDatabase.instance.getTeams();
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final birth = TextEditingController();
    final height = TextEditingController();
    final trainingAge = TextEditingController();
    final maturity = TextEditingController();
    final notes = TextEditingController();
    int? selectedTeamId;
    String wrestlingStyle = 'حرة';
    String trainingLevel = 'متوسط';
    String? sex;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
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
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    value: selectedTeamId,
                    decoration: const InputDecoration(labelText: 'الفريق'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('بدون فريق'),
                      ),
                      ...teams.map((team) => DropdownMenuItem<int?>(
                            value: team['id'] as int,
                            child: Text(team['name'] as String),
                          )),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => selectedTeamId = value),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: wrestlingStyle,
                    decoration: const InputDecoration(labelText: 'نوع المصارعة'),
                    items: const [
                      DropdownMenuItem(value: 'حرة', child: Text('مصارعة حرة')),
                      DropdownMenuItem(value: 'رومانية', child: Text('مصارعة رومانية')),
                    ],
                    onChanged: (value) => setDialogState(
                      () => wrestlingStyle = value ?? 'حرة',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: sex,
                    decoration: const InputDecoration(labelText: 'جنس اللاعب (اختياري)'),
                    items: const [DropdownMenuItem(value: 'ذكر', child: Text('ذكر')), DropdownMenuItem(value: 'أنثى', child: Text('أنثى'))],
                    onChanged: (value) => setDialogState(() => sex = value),
                  ),
                  DropdownButtonFormField<String>(
                    value: trainingLevel,
                    decoration: const InputDecoration(labelText: 'مستوى اللاعب التدريبي'),
                    items: const [
                      DropdownMenuItem(value: 'مبتدئ', child: Text('مبتدئ')),
                      DropdownMenuItem(value: 'متوسط', child: Text('متوسط')),
                      DropdownMenuItem(value: 'متقدم', child: Text('متقدم')),
                    ],
                    onChanged: (value) => setDialogState(() => trainingLevel = value ?? 'متوسط'),
                  ),
                  TextFormField(
                    controller: birth,
                    decoration: const InputDecoration(
                      labelText: 'تاريخ الميلاد YYYY-MM-DD',
                    ),
                  ),
                  TextFormField(
                    controller: height,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'الطول (سم)'),
                  ),
                  TextFormField(
                    controller: trainingAge,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'العمر التدريبي (سنوات)'),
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
                final heightValue = height.text.trim().isEmpty
                    ? null
                    : double.tryParse(height.text.trim().replaceAll(',', '.'));
                final trainingAgeValue = trainingAge.text.trim().isEmpty
                    ? null
                    : double.tryParse(trainingAge.text.trim().replaceAll(',', '.'));
                if (trainingAge.text.trim().isNotEmpty &&
                    (trainingAgeValue == null || trainingAgeValue < 0)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('أدخل عمراً تدريبياً صحيحاً بالسنوات')),
                  );
                  return;
                }
                if (height.text.trim().isNotEmpty &&
                    (heightValue == null || heightValue <= 0)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('أدخل طولاً صحيحاً بالسنتيمتر')),
                  );
                  return;
                }

                await AppDatabase.instance.addAthlete(
                  Athlete(
                    name: name.text.trim(),
                    birthDate: birth.text.trim().isEmpty ? null : birth.text.trim(),
                    heightCm: heightValue,
                    trainingExperienceYears: trainingAgeValue,
                    biologicalMaturity: maturity.text.trim().isEmpty
                        ? null
                        : maturity.text.trim(),
                    notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
                    createdAt: DateTime.now().toIso8601String(),
                    teamId: selectedTeamId,
                    wrestlingStyle: wrestlingStyle,
                    trainingLevel: trainingLevel,
                    sex: sex,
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
      ),
    );

    name.dispose();
    birth.dispose();
    height.dispose();
    trainingAge.dispose();
    maturity.dispose();
    notes.dispose();

    if (saved == true && mounted) {
      setState(load);
    }
  }

  Future<void> editAthlete(Athlete athlete) async {
    final teams = await AppDatabase.instance.getTeams();
    if (!mounted) return;
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: athlete.name);
    final birth = TextEditingController(text: athlete.birthDate ?? '');
    final height = TextEditingController(text: athlete.heightCm?.toString() ?? '');
    final trainingAge = TextEditingController(text: athlete.trainingExperienceYears?.toString() ?? '');
    final maturity = TextEditingController(text: athlete.biologicalMaturity ?? '');
    final notes = TextEditingController(text: athlete.notes ?? '');
    int? selectedTeamId = athlete.teamId;
    String style = athlete.wrestlingStyle;
    String trainingLevel = athlete.trainingLevel;
    String? sex = athlete.sex;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('تعديل بيانات المصارع'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'اسم المصارع *'), validator: (v) => v == null || v.trim().isEmpty ? 'أدخل الاسم' : null),
              DropdownButtonFormField<int?>(
                value: selectedTeamId,
                decoration: const InputDecoration(labelText: 'الفريق'),
                items: [const DropdownMenuItem<int?>(value: null, child: Text('بدون فريق')), ...teams.map((x) => DropdownMenuItem<int?>(value: x['id'] as int, child: Text(x['name'] as String)))],
                onChanged: (v) => setDialogState(() => selectedTeamId = v),
              ),
              DropdownButtonFormField<String>(
                value: style,
                decoration: const InputDecoration(labelText: 'نوع المصارعة'),
                items: const [DropdownMenuItem(value: 'حرة', child: Text('مصارعة حرة')), DropdownMenuItem(value: 'رومانية', child: Text('مصارعة رومانية'))],
                onChanged: (v) => setDialogState(() => style = v ?? 'حرة'),
              ),
              DropdownButtonFormField<String>(
                value: sex,
                decoration: const InputDecoration(labelText: 'جنس اللاعب (اختياري)'),
                items: const [DropdownMenuItem(value: 'ذكر', child: Text('ذكر')), DropdownMenuItem(value: 'أنثى', child: Text('أنثى'))],
                onChanged: (v) => setDialogState(() => sex = v),
              ),
              DropdownButtonFormField<String>(
                value: trainingLevel,
                decoration: const InputDecoration(labelText: 'مستوى اللاعب التدريبي'),
                items: const [
                  DropdownMenuItem(value: 'مبتدئ', child: Text('مبتدئ')),
                  DropdownMenuItem(value: 'متوسط', child: Text('متوسط')),
                  DropdownMenuItem(value: 'متقدم', child: Text('متقدم')),
                ],
                onChanged: (v) => setDialogState(() => trainingLevel = v ?? 'متوسط'),
              ),
              TextFormField(controller: birth, decoration: const InputDecoration(labelText: 'تاريخ الميلاد YYYY-MM-DD')),
              TextFormField(controller: height, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'الطول (سم)')),
              TextFormField(controller: trainingAge, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'العمر التدريبي (سنوات)')),
              TextFormField(controller: maturity, decoration: const InputDecoration(labelText: 'النضج البيولوجي')),
              TextFormField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظات')),
            ])),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final h = height.text.trim().isEmpty ? null : double.tryParse(height.text.trim().replaceAll(',', '.'));
              final trainingYears = trainingAge.text.trim().isEmpty ? null : double.tryParse(trainingAge.text.trim().replaceAll(',', '.'));
              if (trainingAge.text.trim().isNotEmpty && (trainingYears == null || trainingYears < 0)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل عمراً تدريبياً صحيحاً بالسنوات')));
                return;
              }
              if (height.text.trim().isNotEmpty && (h == null || h <= 0)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل طولاً صحيحاً')));
                return;
              }
              await AppDatabase.instance.updateAthlete(Athlete(
                id: athlete.id, name: name.text.trim(),
                birthDate: birth.text.trim().isEmpty ? null : birth.text.trim(),
                heightCm: h,
                trainingExperienceYears: trainingYears,
                biologicalMaturity: maturity.text.trim().isEmpty ? null : maturity.text.trim(),
                notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
                createdAt: athlete.createdAt, teamId: selectedTeamId, wrestlingStyle: style, trainingLevel: trainingLevel, sex: sex,
              ));
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            }, child: const Text('حفظ التعديلات')),
          ],
        ),
      ),
    );
    name.dispose(); birth.dispose(); height.dispose(); trainingAge.dispose(); maturity.dispose(); notes.dispose();
    if (saved == true && mounted) setState(load);
  }

  Future<void> deleteAthlete(Athlete athlete) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد حذف المصارع'),
        content: Text('سيتم حذف ${athlete.name} وجميع سجلات الوزن والاختبارات وتقييمات المهارات المرتبطة به نهائياً. يُفضّل إنشاء نسخة احتياطية قبل المتابعة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppDatabase.instance.deleteAthlete(athlete.id!);
      if (mounted) {
        setState(load);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف المصارع وسجلاته المرتبطة')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحذف: $error')));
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
                'النوع: ${athlete.wrestlingStyle == 'حرة' ? 'حرة' : 'رومانية'}',
                if (athlete.teamName != null && athlete.teamName!.isNotEmpty)
                  'الفريق: ${athlete.teamName}',
                if (athlete.birthDate != null && athlete.birthDate!.isNotEmpty)
                  'الميلاد: ${athlete.birthDate}',
                if (athlete.heightCm != null) 'الطول: ${athlete.heightCm} سم',
                if (athlete.trainingExperienceYears != null) 'العمر التدريبي: ${athlete.trainingExperienceYears} سنة',
                if (athlete.biologicalMaturity != null &&
                    athlete.biologicalMaturity!.isNotEmpty)
                  'النضج: ${athlete.biologicalMaturity}',
              ];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(athlete.name),
                  subtitle: Text(details.join(' • ')),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WeightScreen(athlete: athlete),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'تعديل بيانات المصارع',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editAthlete(athlete),
                      ),
                      IconButton(
                        tooltip: 'سجل الاختبارات',
                        icon: const Icon(Icons.history),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AthleteHistoryScreen(athlete: athlete),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف المصارع',
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => deleteAthlete(athlete),
                      ),
                    ],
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
