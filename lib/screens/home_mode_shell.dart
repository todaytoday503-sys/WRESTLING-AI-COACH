import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screen.dart';
import 'guided_workflow_home.dart';

/// واجهتان تشغيليتان فوق التطبيق نفسه وقاعدة البيانات نفسها.
/// لا تنشئ هذه الطبقة أي قاعدة بيانات أو سجلات تدريبية موازية.
class HomeModeShell extends StatefulWidget {
  const HomeModeShell({super.key});

  @override
  State<HomeModeShell> createState() => _HomeModeShellState();
}

class _HomeModeShellState extends State<HomeModeShell> {
  static const _modeKey = 'wac_home_mode';
  static const _guided = 'guided';
  static const _advanced = 'advanced';

  String _mode = _guided;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _restoreMode();
  }

  Future<void> _restoreMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_modeKey);
      if (!mounted) return;
      setState(() {
        _mode = saved == _advanced ? _advanced : _guided;
        _ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _setMode(String mode) async {
    setState(() => _mode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_modeKey, mode);
    } catch (_) {
      // يظل التبديل الحالي فعالاً حتى إذا تعذر حفظ التفضيل.
    }
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_mode == _advanced) {
      return Stack(
        children: [
          const HomeScreen(),
          Positioned(
            left: 16,
            bottom: 18,
            child: SafeArea(
              child: FloatingActionButton.extended(
                heroTag: 'switch_to_guided',
                onPressed: () => _setMode(_guided),
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
                icon: const Icon(Icons.route_rounded),
                label: const Text('الوضع الموجه'),
              ),
            ),
          ),
        ],
      );
    }

    return GuidedWorkflowHome(
      onAdvanced: () => _setMode(_advanced),
      onOpen: _open,
    );
  }
}
