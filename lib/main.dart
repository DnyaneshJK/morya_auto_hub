import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/get_started_screen.dart';
import 'screens/dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final bool isFirstLaunch = prefs.getBool('isFirstLaunch') ?? true;
  final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
  final bool showSplashNextTime = prefs.getBool('showSplashNextTime') ?? false;

  Widget initialScreen;

  // 🔁 Logic for startup flow
  if (isLoggedIn && !showSplashNextTime) {
    // Already logged in and not just logged out
    initialScreen = const DashboardScreen();
  } else {
    // Show splash (for first launch or after logout)
    initialScreen = SplashScreen(
      isFirstLaunch: isFirstLaunch,
      isLoggedIn: isLoggedIn,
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
      title: 'Morya Cars',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: initialScreen,
    );
  }
}
