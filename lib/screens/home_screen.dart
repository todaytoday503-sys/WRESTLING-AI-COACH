import 'package:flutter/material.dart';
import 'athletes_screen.dart';
import 'tests_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WRESTLING AI COACH'),
        actions: [IconButton(
          tooltip: 'حول التطبيق',
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'WRESTLING AI COACH',
            applicationVersion: '1.0.0',
            children: const [Text('منصة لإدارة بيانات المصارعين والاختبارات البدنية وتحليل الأداء.')],
          ),
          icon: const Icon(Icons.info_outline),
        )],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF123B5D),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('مرحباً بك في منصة المدرب الذكي',
                  style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text('إدارة علمية لبيانات المصارعين وقياس تطور الأداء',
                  style: TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _MenuCard(
            icon: Icons.groups,
            title: 'إدارة المصارعين',
            subtitle: 'إضافة البيانات الأساسية ومتابعة اللاعبين',
            onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AthletesScreen())),
          ),
          _MenuCard(
            icon: Icons.fitness_center,
            title: 'الاختبارات البدنية',
            subtitle: 'تسجيل نتائج الوثب العريض والاختبارات الأخرى',
            onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const TestsScreen())),
          ),
          const _MenuCard(
            icon: Icons.monitor_weight_outlined,
            title: 'متابعة الوزن',
            subtitle: 'قاعدة البيانات مجهزة بسجل تاريخي لقياسات الوزن',
            enabled: false,
          ),
          const _MenuCard(
            icon: Icons.video_camera_back_outlined,
            title: 'تحليل الفيديو بالذكاء الاصطناعي',
            subtitle: 'سيضاف في المرحلة التالية بعد اختبار النسخة الأساسية',
            enabled: false,
          ),
          const SizedBox(height: 12),
          const Text('الإصدار الأولي 1.0.0',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blueGrey)),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  const _MenuCard({
    required this.icon, required this.title, required this.subtitle,
    this.onTap, this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        enabled: enabled,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE4EDF4),
          child: Icon(icon, color: const Color(0xFF123B5D)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: enabled ? const Icon(Icons.chevron_left) : const Icon(Icons.lock_outline),
        onTap: onTap,
      ),
    );
  }
}
