import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  final bool replay;
  final bool showInstructions;
  const OnboardingScreen({super.key, this.replay = false, this.showInstructions = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late bool _instructions;

  @override
  void initState() {
    super.initState();
    _instructions = widget.showInstructions;
  }

  Future<void> _enterApp() async {
    if (widget.replay) {
      Navigator.of(context).pop();
      return;
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('wac_introduction_completed', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        child: _instructions ? _buildInstructions() : _buildWelcome(),
      ),
    );
  }

  Widget _buildWelcome() {
    return Container(
      key: const ValueKey('welcome'),
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1426), Color(0xFF122D4A), Color(0xFF176B87)],
        ),
      ),
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(top: -85, right: -70, child: _glow(240)),
            Positioned(bottom: 35, left: -95, child: _glow(230)),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .07),
                        borderRadius: BorderRadius.circular(46),
                        border: Border.all(color: Colors.white.withValues(alpha: .25), width: 1.4),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 35, offset: const Offset(0, 16))],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const CustomPaint(size: Size(150, 112), painter: WrestlingWelcomePainter()),
                          Positioned(
                            bottom: 25,
                            child: Text('WAC', style: TextStyle(
                              fontSize: 48, height: 1, fontWeight: FontWeight.w900,
                              letterSpacing: 5, color: Colors.white,
                              shadows: [Shadow(color: const Color(0xFF71D5E8).withValues(alpha: .45), blurRadius: 18)],
                            )),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 34),
                    const Text('WRESTLING AI COACH',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                    const SizedBox(height: 12),
                    const Text('الذكاء الاصطناعي في خدمة تدريب المصارعة',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFD3EAF2), fontSize: 16, height: 1.7)),
                    const SizedBox(height: 48),
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: FilledButton(
                        onPressed: () => setState(() => _instructions = true),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF72D5E6),
                          foregroundColor: const Color(0xFF0B2236),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('ابدأ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            SizedBox(width: 10),
                            Icon(Icons.arrow_forward_rounded),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('منصة متخصصة لإدارة وتطوير أداء المصارعين',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(double size) => Container(
    width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF5BC8E0).withValues(alpha: .09)),
  );

  Widget _buildInstructions() {
    final items = <(IconData, String, String)>[
      (Icons.groups_rounded, 'إدارة المصارعين والفرق', 'أنشئ ملفات المصارعين والفرق، وسجل البيانات الأساسية والعمر التدريبي ونوع المصارعة.'),
      (Icons.fact_check_rounded, 'الاختبارات والتقييم', 'سجل نتائج الاختبارات البدنية والمهارية، واحتفظ بها لمتابعة تطور كل مصارع ومقارنتها بالقياسات السابقة.'),
      (Icons.menu_book_rounded, 'مكتبة التدريبات', 'راجع التدريبات المتخصصة في المصارعة ومواقفها الفنية ومصادرها العلمية قبل اعتمادها.'),
      (Icons.calendar_month_rounded, 'البرامج والوحدات التدريبية', 'أنشئ البرنامج والوحدات وفق زمن التدريب وعدد الوحدات والمدة التي يحددها المدرب، ثم راجع المحتوى والجرعات.'),
      (Icons.verified_user_rounded, 'اعتماد المدرب أولاً', 'لا يُعتمد البرنامج أو يبدأ تنفيذه قبل مراجعة المدرب وموافقته. وأي تعديل مؤثر يستلزم مراجعة واعتماداً جديداً.'),
      (Icons.monitor_heart_rounded, 'متابعة الحمل والتطور', 'سجل الحمل الفعلي ونتائج المتابعة، واستخدم التقارير لمقارنة الأداء وتوجيه المرحلة التالية.'),
      (Icons.backup_rounded, 'حفظ التقارير والبيانات', 'أنشئ تقارير PDF ونسخاً احتياطية بانتظام للحفاظ على بيانات اللاعبين والبرامج.'),
    ];
    return Container(
      key: const ValueKey('instructions'),
      color: const Color(0xFFF4F7FA),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF101D35), Color(0xFF176B87)]),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('WAC', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 3)),
                SizedBox(height: 8),
                Text('تعليمات استخدام البرنامج', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                SizedBox(height: 6),
                Text('خطواتك الأساسية للاستفادة من المنصة', style: TextStyle(color: Color(0xFFD3EAF2), fontSize: 14)),
              ]),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE5ECF2))),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 44, height: 44,
                          decoration: BoxDecoration(color: const Color(0xFFE7F3F7), borderRadius: BorderRadius.circular(13)),
                          child: Icon(item.$1, color: const Color(0xFF176B87), size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.$2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF15263B))),
                          const SizedBox(height: 5),
                          Text(item.$3, style: const TextStyle(fontSize: 13, height: 1.55, color: Color(0xFF5B6878))),
                        ])),
                      ]),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: SizedBox(
                width: double.infinity, height: 55,
                child: FilledButton(
                  onPressed: _enterApp,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF123B5D),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('الدخول إلى البرنامج', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    SizedBox(width: 10),
                    Icon(Icons.login_rounded),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Original WAC artwork: two wrestlers in a low clinch/tie-up position.
class WrestlingWelcomePainter extends CustomPainter {
  const WrestlingWelcomePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()..color = const Color(0xFF71D5E8).withValues(alpha: .12);
    canvas.drawOval(Rect.fromCenter(center: Offset(size.width / 2, size.height * .84), width: size.width * .88, height: 18), glow);
    final line = Paint()
      ..color = const Color(0xFF71D5E8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final leftFill = Paint()..color = const Color(0xFF71D5E8);
    final rightFill = Paint()..color = Colors.white;

    // Left wrestler: low stance, bent knees and forward hand-fighting posture.
    canvas.drawCircle(Offset(size.width * .30, size.height * .22), 11, leftFill);
    final left = Path()
      ..moveTo(size.width * .30, size.height * .34)
      ..lineTo(size.width * .23, size.height * .53)
      ..lineTo(size.width * .12, size.height * .72)
      ..moveTo(size.width * .23, size.height * .53)
      ..lineTo(size.width * .43, size.height * .61)
      ..lineTo(size.width * .50, size.height * .78)
      ..moveTo(size.width * .28, size.height * .39)
      ..lineTo(size.width * .48, size.height * .35)
      ..lineTo(size.width * .62, size.height * .43);
    canvas.drawPath(left, line);

    // Right wrestler: bent forward, engaging the opponent at close range.
    canvas.drawCircle(Offset(size.width * .70, size.height * .24), 11, rightFill);
    final right = Path()
      ..moveTo(size.width * .69, size.height * .36)
      ..lineTo(size.width * .77, size.height * .54)
      ..lineTo(size.width * .88, size.height * .72)
      ..moveTo(size.width * .77, size.height * .54)
      ..lineTo(size.width * .59, size.height * .63)
      ..lineTo(size.width * .55, size.height * .79)
      ..moveTo(size.width * .70, size.height * .40)
      ..lineTo(size.width * .57, size.height * .36)
      ..lineTo(size.width * .48, size.height * .43);
    canvas.drawPath(right, line);

    final contact = Paint()
      ..color = const Color(0xFFB7F0F5)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * .48, size.height * .43), Offset(size.width * .62, size.height * .43), contact);
  }

  @override
  bool shouldRepaint(covariant WrestlingWelcomePainter oldDelegate) => false;
}
