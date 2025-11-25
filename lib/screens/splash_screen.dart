import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'get_started_screen.dart';
import 'dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool isFirstLaunch;
  final bool isLoggedIn;

  const SplashScreen({
    super.key,
    required this.isFirstLaunch,
    required this.isLoggedIn,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late VideoPlayerController _videoController;
  late AnimationController _logoController;
  late Animation<double> _fadeAnimation;
  bool _showLogo = true;

  @override
  void initState() {
    super.initState();

    // --- Logo fade-in animation ---
    _logoController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2));
    _fadeAnimation =
        CurvedAnimation(parent: _logoController, curve: Curves.easeInOut);
    _logoController.forward();

    // --- After 3s, play video ---
    Future.delayed(const Duration(seconds: 3), () {
      setState(() => _showLogo = false);
      _playSplashVideo();
    });
  }

  void _playSplashVideo() {
    _videoController =
        VideoPlayerController.asset('assets/videos/splash_screen.mp4')
          ..initialize().then((_) {
            setState(() {});
            _videoController.play();
          });

    _videoController.setVolume(1.0);

    // Navigate after video ends
    _videoController.addListener(() async {
      if (_videoController.value.isInitialized &&
          _videoController.value.position >=
              _videoController.value.duration) {
        await _navigateNext();
      }
    });
  }

  Future<void> _navigateNext() async {
    final prefs = await SharedPreferences.getInstance();

    // Default fallback (avoid null errors)
    Widget nextPage = const GetStartedScreen();

    try {
      if (widget.isFirstLaunch) {
        await prefs.setBool('isFirstLaunch', false);
        nextPage = const GetStartedScreen();
      } else if (widget.isLoggedIn) {
        nextPage = const DashboardScreen();
      } else {
        nextPage = const GetStartedScreen();
      }

      // Reset splash flag
      await prefs.setBool('showSplashNextTime', false);
    } catch (e) {
      debugPrint("SplashScreen error deciding next page: $e");
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 800),
      pageBuilder: (context, animation, secondaryAnimation) => FadeTransition(
        opacity: animation,
        child: nextPage,
      ),
    ));
  }

  @override
  void dispose() {
    if (!_showLogo) _videoController.dispose();
    _logoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: _showLogo
            ? FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo + Title (no circular loader)
                    Image.asset('assets/logo.png', height: 120),
                    const SizedBox(height: 25),
                    Text(
                      "MORYA AUTO HUB",
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    // 👇 Removed CircularProgressIndicator completely
                  ],
                ),
              )
            : (_videoController.value.isInitialized
                ? AspectRatio(
                    aspectRatio: _videoController.value.aspectRatio,
                    child: VideoPlayer(_videoController),
                  )
                : const SizedBox()), // 👈 Empty box instead of loader
      ),
    );
  }
}
