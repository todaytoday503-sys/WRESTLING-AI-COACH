import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../database/app_database.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _exportBackup() async {
    setState(() => _busy = true);
    try {
      final json = await AppDatabase.instance.exportBackupJson();
      final bytes = Uint8List.fromList(utf8.encode(json));
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ النسخة الاحتياطية',
        fileName: 'wrestling_ai_coach_backup.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );
      if (path != null) _message('تم حفظ ملف النسخة الاحتياطية');
    } catch (error) {
      _message('تعذر إنشاء النسخة الاحتياطية: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: const Text(
          'سيؤدي الاستيراد إلى استبدال بيانات التطبيق الحالية بالبيانات الموجودة في ملف النسخة الاحتياطية. يُفضّل تصدير نسخة حالية أولاً. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختيار ملف النسخة الاحتياطية',
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.single.bytes;
      if (bytes == null) throw const FormatException('تعذر قراءة الملف المحدد');
      final source = utf8.decode(bytes);
      await AppDatabase.instance.importBackupJson(source);
      _message('تمت استعادة البيانات بنجاح');
    } catch (error) {
      _message('تعذرت استعادة النسخة: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('النسخ الاحتياطي والاستعادة')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.backup_outlined, size: 58, color: Color(0xFF123B5D)),
          const SizedBox(height: 14),
          const Text(
            'حماية بيانات المصارعين',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'احفظ نسخة من الفرق والمصارعين وسجلات الاختبارات والأحمال واستجابات المصارعين في ملف JSON، ويمكنك استعادتها لاحقاً على هذا التطبيق.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _exportBackup,
            icon: const Icon(Icons.download),
            label: const Text('تصدير نسخة احتياطية'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _importBackup,
            icon: const Icon(Icons.restore),
            label: const Text('استعادة نسخة احتياطية'),
          ),
          if (_busy) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: 20),
          const Text(
            'تنبيه: الاستعادة تستبدل البيانات الموجودة حالياً. احتفظ بنسخة احتياطية قبل الاستعادة.',
            style: TextStyle(color: Colors.redAccent),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
