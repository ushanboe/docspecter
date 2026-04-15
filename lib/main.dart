// Step 1: Inventory
// This file DEFINES: main(), MyApp widget, AppServices InheritedWidget
// This file USES:
//   - SessionArchiveService.init() from lib/services/session_archive_service.dart
//   - AudioService (singleton) from lib/services/audio_service.dart
//   - AiChatService from lib/services/ai_chat_service.dart
//   - SplashScreen from lib/screens/splash_screen.dart
//   - Hive, HiveFlutter for init
//   - SharedPreferences for load
//   - google_fonts for Cinzel

// Step 2: Connections
// main() → awaits SessionArchiveService.init() → awaits Hive.initFlutter() → runApp(MyApp)
// MyApp wraps the app in AppServices InheritedWidget providing AudioService and AiChatService
// Initial route is SplashScreen

// Step 3: User Journey Trace
// App starts → main() initializes Hive + SessionArchiveService → runApp(MyApp)
// MyApp builds MaterialApp with dark theme, Cinzel font, SplashScreen as home
// AppServices InheritedWidget wraps the MaterialApp child tree providing services

// Step 4: Layout Sanity
// No layout issues — this is just the entry point and theme setup
// AppServices uses InheritedWidget pattern correctly

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:docspecter/services/session_archive_service.dart';
import 'package:docspecter/services/audio_service.dart';
import 'package:docspecter/services/ai_chat_service.dart';
import 'package:docspecter/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  await Hive.initFlutter();
  await SessionArchiveService.instance.init();

  // Pre-load SharedPreferences so services can read settings synchronously
  await SharedPreferences.getInstance();

  runApp(
    AppServices(
      audioService: AudioService.instance,
      aiChatService: AiChatService.instance,
      child: const MyApp(),
    ),
  );
}

class AppServices extends InheritedWidget {
  final AudioService audioService;
  final AiChatService aiChatService;

  const AppServices({
    super.key,
    required this.audioService,
    required this.aiChatService,
    required super.child,
  });

  static AppServices of(BuildContext context) {
    final result = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(result != null, 'No AppServices found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(AppServices oldWidget) =>
      audioService != oldWidget.audioService ||
      aiChatService != oldWidget.aiChatService;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocSpecter',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: const SplashScreen(),
    );
  }

  ThemeData _buildTheme() {
    const primaryColor = Color(0xFF6B21A8);
    const primaryLightColor = Color(0xFF9333EA);
    const surfaceColor = Color(0xFF0F0F1A);
    const onSurfaceColor = Color(0xFFE2E8F0);
    const errorColor = Color(0xFFEF4444);

    final colorScheme = ColorScheme.dark(
      primary: primaryColor,
      secondary: primaryLightColor,
      surface: surfaceColor,
      onSurface: onSurfaceColor,
      error: errorColor,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onError: Colors.white,
    );

    final cinzelHeadingStyle = GoogleFonts.cinzelTextTheme(
      const TextTheme(
        displayLarge: TextStyle(color: onSurfaceColor),
        displayMedium: TextStyle(color: onSurfaceColor),
        displaySmall: TextStyle(color: onSurfaceColor),
        headlineLarge: TextStyle(color: onSurfaceColor),
        headlineMedium: TextStyle(color: onSurfaceColor),
        headlineSmall: TextStyle(color: onSurfaceColor),
        titleLarge: TextStyle(color: onSurfaceColor),
        titleMedium: TextStyle(color: onSurfaceColor),
        titleSmall: TextStyle(color: onSurfaceColor),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF0A0A0F),
      textTheme: cinzelHeadingStyle.copyWith(
        bodyLarge: const TextStyle(
          color: onSurfaceColor,
          fontFamily: 'sans-serif',
          fontSize: 16,
        ),
        bodyMedium: const TextStyle(
          color: Color(0xFF9CA3AF),
          fontFamily: 'sans-serif',
          fontSize: 14,
        ),
        bodySmall: const TextStyle(
          color: Color(0xFF4B5563),
          fontFamily: 'sans-serif',
          fontSize: 12,
        ),
        labelLarge: const TextStyle(
          color: onSurfaceColor,
          fontFamily: 'sans-serif',
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF0A0A0F),
        foregroundColor: onSurfaceColor,
        elevation: 0,
        titleTextStyle: GoogleFonts.cinzel(
          color: onSurfaceColor,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 2.0,
        ),
        iconTheme: const IconThemeData(color: onSurfaceColor),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF1F2937), width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: GoogleFonts.cinzel(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryLightColor,
          side: const BorderSide(color: Color(0xFF6B21A8), width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F0F1A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1F2937)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1F2937)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF6B21A8), width: 1.5),
        ),
        labelStyle: const TextStyle(color: Color(0xFF9CA3AF)),
        hintStyle: const TextStyle(color: Color(0xFF4B5563)),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF1F2937),
        thickness: 1,
      ),
      iconTheme: const IconThemeData(
        color: Color(0xFF9CA3AF),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primaryColor;
          return const Color(0xFF4B5563);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryColor.withValues(alpha: 0.4);
          }
          return const Color(0xFF1F2937);
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primaryColor,
        inactiveTrackColor: const Color(0xFF1F2937),
        thumbColor: primaryLightColor,
        overlayColor: primaryColor.withValues(alpha: 0.2),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF0F0F1A),
        selectedColor: primaryColor.withValues(alpha: 0.3),
        labelStyle: const TextStyle(color: onSurfaceColor, fontSize: 13),
        side: const BorderSide(color: Color(0xFF1F2937)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xFF1F2937),
        contentTextStyle: TextStyle(color: onSurfaceColor),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF1F2937)),
        ),
        titleTextStyle: GoogleFonts.cinzel(
          color: onSurfaceColor,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFF9CA3AF),
          fontSize: 14,
        ),
      ),
    );
  }
}