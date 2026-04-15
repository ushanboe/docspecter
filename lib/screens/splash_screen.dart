// Step 1: Inventory
// This file DEFINES: SplashScreen (StatefulWidget), _SplashScreenState
// State variables: _pulseController (AnimationController), _pulseAnimation (Animation<double>), _modelReady (bool)
// This file USES:
//   - ModelDownloadService.isModelReady() from lib/services/model_download_service.dart
//   - ModelDownloadScreen from lib/screens/model_download_screen.dart
//   - HomeScreen from lib/screens/home_screen.dart
//   - dart:async for Timer
//   - flutter/material.dart for widgets
//   - AnimationController with SingleTickerProviderStateMixin

// Step 2: Connections
// main.dart sets SplashScreen as home — this is the entry point screen
// SplashScreen → checks ModelDownloadService.isModelReady()
//   - If false → Navigator.pushReplacement(ModelDownloadScreen)
//   - If true → 2.5s delay → Navigator.pushReplacement(HomeScreen)
// No screens navigate TO SplashScreen (it's the initial route)

// Step 3: User Journey Trace
// App launches → SplashScreen renders with black background + pulsing SPECTER logo
// initState fires → _pulseController.repeat(reverse: true) starts the opacity pulse
// isModelReady() is called → sets _modelReady
// After 2500ms → if _modelReady → HomeScreen, else → ModelDownloadScreen
// User sees: atmospheric logo pulsing, "initializing..." text at bottom, then navigates

// Step 4: Layout Sanity
// Scaffold > Stack > [AnimatedBuilder(Center(Column)), Positioned(bottom:40)]
// No scrollable widgets inside non-scrollable parents — simple Stack layout
// AnimationController disposed in dispose() to prevent memory leaks
// mounted check before Navigator calls to prevent setState-after-dispose errors

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:docspecter/services/model_download_service.dart';
import 'package:docspecter/screens/model_download_screen.dart';
import 'package:docspecter/screens/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  bool _modelReady = false;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _pulseAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _pulseController.repeat(reverse: true);

    _initializeAndNavigate();
  }

  Future<void> _initializeAndNavigate() async {
    bool modelReady = false;
    try {
      modelReady = await ModelDownloadService.instance.isModelReady();
    } catch (_) {
      modelReady = false;
    }

    if (mounted) {
      setState(() {
        _modelReady = modelReady;
      });
    }

    await Future.delayed(const Duration(milliseconds: 2500));

    if (!mounted) return;

    if (_modelReady) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ModelDownloadScreen()),
      );
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Stack(
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (ctx, child) {
                return Opacity(
                  opacity: _pulseAnimation.value,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.radar,
                          size: 80,
                          color: const Color(0xFF6B21A8),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'SPECTER',
                          style: TextStyle(
                            fontFamily: 'Cinzel',
                            fontSize: 36,
                            letterSpacing: 12,
                            color: const Color(0xFFE2E8F0),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'paranormal investigation',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 4,
                            color: const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  'initializing...',
                  style: TextStyle(
                    fontSize: 11,
                    color: const Color(0xFF4B5563),
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}