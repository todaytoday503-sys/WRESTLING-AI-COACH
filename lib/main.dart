import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final showIntroduction = !(preferences.getBool('wac_introduction_completed') ?? false);
  runApp(WrestlingAiCoachApp(showIntroduction: showIntroduction));
}

class WrestlingAiCoachApp extends StatelessWidget {
  final bool showIntroduction;
  const WrestlingAiCoachApp({super.key, required this.showIntroduction});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF101D35);
    const blue = Color(0xFF176B87);
    return MaterialApp(
      title: 'WAC - Wrestling AI Coach',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF4F7FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: showIntroduction ? const OnboardingScreen() : const HomeScreen(),
    );
  }
}
