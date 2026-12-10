import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wrestling_ai_coach/screens/home_mode_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('guided mode is the default and can switch to advanced',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeModeShell()),
    );
    await tester.pumpAndSettle();

    expect(find.text('مسار المدرب الموجّه'), findsOneWidget);
    await tester.tap(find.text('متقدم'));
    await tester.pumpAndSettle();

    expect(find.text('الوضع الموجه'), findsOneWidget);
    expect(find.text('منصة المدرب الذكي'), findsOneWidget);
  });

  testWidgets('advanced mode preference is restored after recreation',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'wac_home_mode': 'advanced',
    });

    await tester.pumpWidget(
      const MaterialApp(home: HomeModeShell()),
    );
    await tester.pumpAndSettle();

    expect(find.text('الوضع الموجه'), findsOneWidget);
    expect(find.text('منصة المدرب الذكي'), findsOneWidget);
  });

  testWidgets('guided workflow resumes its last selected step',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeModeShell()),
    );
    await tester.pumpAndSettle();

    expect(find.text('01'), findsOneWidget);
    final secondStep = find.text('2. التقييم');
    await tester.ensureVisible(secondStep);
    await tester.pumpAndSettle();
    await tester.tap(secondStep);
    await tester.pumpAndSettle();

    expect(find.textContaining('02 — التقييم وتحديد عناصر التطوير'), findsOneWidget);
    expect(find.text('القياسات الجسمية والبيانات الأساسية'), findsOneWidget);
    expect(find.text('الاختبارات البدنية'), findsOneWidget);
    expect(find.text('الاختبارات والتقييمات المهارية'), findsOneWidget);
    expect(find.text('مراجعة نتائج التقييم'), findsOneWidget);
    expect(find.text('مراجعة عناصر التطوير المستهدفة'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: HomeModeShell()));
    await tester.pumpAndSettle();

    expect(find.textContaining('02 — التقييم وتحديد عناصر التطوير'), findsOneWidget);
  });

  testWidgets('switching to advanced and back preserves guided navigation',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeModeShell()),
    );
    await tester.pumpAndSettle();

    final assessmentStep = find.text('2. التقييم');
    await tester.ensureVisible(assessmentStep);
    await tester.tap(assessmentStep);
    await tester.pumpAndSettle();

    await tester.tap(find.text('متقدم'));
    await tester.pumpAndSettle();
    expect(find.text('منصة المدرب الذكي'), findsOneWidget);

    await tester.tap(find.text('الوضع الموجه'));
    await tester.pumpAndSettle();
    expect(find.textContaining('02 — التقييم وتحديد عناصر التطوير'), findsOneWidget);
    expect(find.text('مراجعة عناصر التطوير المستهدفة'), findsOneWidget);
  });
}
