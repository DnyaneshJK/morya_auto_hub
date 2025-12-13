import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/get_started_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  // REAL login logic = Check token
  final String? token = prefs.getString('token');
  final bool isFirstLaunch = prefs.getBool('isFirstLaunch') ?? true;

  Widget initialScreen;

  if (token != null && token.isNotEmpty) {
    // User has token → logged in
    initialScreen = const DashboardScreen();
  } else {
    // New user or logged out → go to Splash
    initialScreen = SplashScreen(
      isFirstLaunch: isFirstLaunch,
      isLoggedIn: false,
    );
  }

  runApp(MyApp(initialScreen: initialScreen));
}

class MyApp extends StatelessWidget {
  final Widget initialScreen;

  const MyApp({super.key, required this.initialScreen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Morya Auto Hub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: initialScreen,
    );
  }
}
