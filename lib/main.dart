import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/wac_cinematic_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final showIntroduction =
      !(preferences.getBool('wac_introduction_completed') ?? false);
  runApp(WrestlingAiCoachApp(showIntroduction: showIntroduction));
}

class WrestlingAiCoachApp extends StatelessWidget {
  final bool showIntroduction;
  const WrestlingAiCoachApp({super.key, required this.showIntroduction});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0B1730);
    const blue = Color(0xFF087CFF);
    const red = Color(0xFFFF3B30);
    return MaterialApp(
      title: 'WAC - Wrestling AI Coach',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blue,
          brightness: Brightness.light,
        ).copyWith(
          primary: blue,
          secondary: red,
          tertiary: const Color(0xFFFFA51F),
        ),
        scaffoldBackgroundColor: const Color(0xFFF2F5FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1.5,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: WacCinematicSplashScreen(
        destination: showIntroduction ? const OnboardingScreen() : const HomeScreen(),
      ),
    );
  }
}
