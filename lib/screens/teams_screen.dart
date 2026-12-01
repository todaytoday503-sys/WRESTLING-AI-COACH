import 'package:flutter/material.dart';
import '../database/app_database.dart';

class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key});
  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  late Future<List<Map<String, Object?>>> teams;
  void load() => teams = AppDatabase.instance.getTeams();

  @override
  void initState() { super.initState(); load(); }

  Future<void> add() async {
    final name = TextEditingController();
    final season = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('إضافة فريق'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الفريق')),
        TextField(controller: season, decoration: const InputDecoration(labelText: 'الموسم (اختياري)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ')),
      ],
    ));
    if (ok == true) {
      try { await AppDatabase.instance.addTeam(name.text, season: season.text.trim().isEmpty ? null : season.text.trim()); }
      catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسم الفريق مسجل بالفعل'))); }
      if (mounted) setState(load);
    }
    name.dispose(); season.dispose();
  }

  Future<void> rename(Map<String, Object?> team) async {
    final name = TextEditingController(text: team['name'] as String);
    final season = TextEditingController(text: team['season']?.toString() ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('تعديل الفريق'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الفريق')),
        TextField(controller: season, decoration: const InputDecoration(labelText: 'الموسم')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ')),
      ],
    ));
    if (ok == true) {
      try {
        await AppDatabase.instance.updateTeam(team['id'] as int, name.text.trim(), season: season.text.trim().isEmpty ? null : season.text.trim());
        if (mounted) setState(load);
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر التعديل: قد يكون الاسم مستخدماً بالفعل')));
      }
    }
    name.dispose(); season.dispose();
  }

  Future<void> remove(Map<String, Object?> team) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('حذف الفريق'),
      content: Text('هل تريد حذف فريق «${team['name']}»؟ لا يمكن حذف فريق مرتبط بمصارعين.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
      ],
    ));
    if (confirmed != true) return;
    final deleted = await AppDatabase.instance.deleteTeam(team['id'] as int);
    if (!mounted) return;
    setState(load);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(deleted ? 'تم حذف الفريق' : 'لا يمكن حذف فريق مرتبط بمصارعين')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('إدارة الفرق')),
    floatingActionButton: FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add), label: const Text('إضافة فريق')),
    body: FutureBuilder<List<Map<String, Object?>>>(future: teams, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return Center(child: Text('تعذر تحميل الفرق: ${snapshot.error}'));
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return const Center(child: Text('لا توجد فرق مسجلة'));
      return ListView(children: rows.map((team) => Card(child: ListTile(
        leading: const Icon(Icons.groups),
        title: Text(team['name'] as String),
        subtitle: Text('الموسم: ${team['season'] ?? 'غير محدد'}'),
        trailing: Wrap(spacing: 0, children: [
          IconButton(tooltip: 'تعديل الفريق', icon: const Icon(Icons.edit_outlined), onPressed: () => rename(team)),
          IconButton(tooltip: 'حذف الفريق', icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => remove(team)),
        ]),
      ))).toList());
    }),
  );
}
