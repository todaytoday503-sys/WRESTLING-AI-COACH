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
    final nextButton = find.text('الخطوة التالية');
    await tester.ensureVisible(nextButton);
    await tester.pumpAndSettle();
    await tester.tap(nextButton);
    await tester.pumpAndSettle();
    expect(find.text('02'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: HomeModeShell()));
    await tester.pumpAndSettle();

    expect(find.text('02'), findsOneWidget);
    expect(find.text('التقييم والاختبارات وتحديد التطوير'), findsOneWidget);
  });
}
