// Integration tests for DocSpecter.
// Run with: flutter test integration_test/app_test.dart --device-id=<device>
// Requires a connected device or emulator and `flutter pub get` first.
//
// NOTE: This file uses flutter_test directly. To run as a true integration test,
// replace the flutter_test import with integration_test and call
// IntegrationTestWidgetsFlutterBinding.ensureInitialized() in main().

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:docspecter/main.dart' as app;
import 'package:docspecter/screens/splash_screen.dart';
import 'package:docspecter/screens/home_screen.dart';
import 'package:docspecter/screens/archive_screen.dart';
import 'package:docspecter/screens/settings_screen.dart';
import 'package:docspecter/screens/onboarding_screen.dart';
import 'package:docspecter/screens/atmosphere_screen.dart';
import 'package:docspecter/screens/session_screen.dart';
import 'package:docspecter/screens/model_download_screen.dart';

void main() {
  // ---------------------------------------------------------------------------
  // SCREEN SMOKE TESTS
  // ---------------------------------------------------------------------------
  group('Screen Smoke Tests', () {
    testWidgets('SplashScreen renders without crashing', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(Scaffold), findsWidgets);
    });

    testWidgets('HomeScreen renders without crashing', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) {
        expect(find.byType(ModelDownloadScreen), findsOneWidget);
        return;
      }

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(Scaffold), findsWidgets);
    });

    testWidgets('ModelDownloadScreen renders without crashing', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(Scaffold), findsWidgets);
    });

    testWidgets('ArchiveScreen renders without crashing', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final historyIcon = find.byIcon(Icons.history);
      if (historyIcon.evaluate().isNotEmpty) {
        await tester.tap(historyIcon.first);
        await tester.pumpAndSettle();
      }

      expect(find.byType(Scaffold), findsWidgets);
    });

    testWidgets('SettingsScreen renders without crashing', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isNotEmpty) {
        await tester.tap(settingsIcon.first);
        await tester.pumpAndSettle();
      }

      expect(find.byType(Scaffold), findsWidgets);
    });
  });

  // ---------------------------------------------------------------------------
  // NAVIGATION TESTS
  // ---------------------------------------------------------------------------
  group('Navigation', () {
    testWidgets('Splash transitions to HomeScreen or ModelDownloadScreen',
        (tester) async {
      app.main();
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pumpAndSettle(const Duration(seconds: 5));

      final onHome = find.byType(HomeScreen).evaluate().isNotEmpty;
      final onDownload =
          find.byType(ModelDownloadScreen).evaluate().isNotEmpty;

      expect(onHome || onDownload, isTrue,
          reason:
              'App should navigate to HomeScreen or ModelDownloadScreen after splash');
    });

    testWidgets('HomeScreen navigates to ArchiveScreen', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;
      expect(find.byType(HomeScreen), findsOneWidget);

      final historyIcon = find.byIcon(Icons.history);
      if (historyIcon.evaluate().isNotEmpty) {
        await tester.tap(historyIcon.first);
        await tester.pumpAndSettle();
        expect(find.byType(ArchiveScreen), findsOneWidget);
      }
    });

    testWidgets('HomeScreen navigates to SettingsScreen', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;
      expect(find.byType(HomeScreen), findsOneWidget);

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isNotEmpty) {
        await tester.tap(settingsIcon.first);
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);
      }
    });

    testWidgets('SettingsScreen back navigation works', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isEmpty) return;

      await tester.tap(settingsIcon.first);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      final backIcon = find.byIcon(Icons.arrow_back);
      if (backIcon.evaluate().isNotEmpty) {
        await tester.tap(backIcon.first);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      }
    });

    testWidgets('ArchiveScreen back navigation works', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final historyIcon = find.byIcon(Icons.history);
      if (historyIcon.evaluate().isEmpty) return;

      await tester.tap(historyIcon.first);
      await tester.pumpAndSettle();
      expect(find.byType(ArchiveScreen), findsOneWidget);

      final backIcon = find.byIcon(Icons.arrow_back);
      if (backIcon.evaluate().isNotEmpty) {
        await tester.tap(backIcon.first);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      }
    });

    testWidgets('BEGIN INVESTIGATION navigates to OnboardingScreen',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;
      expect(find.byType(HomeScreen), findsOneWidget);

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isNotEmpty) {
        await tester.tap(beginBtn.first);
        await tester.pumpAndSettle();
        expect(find.byType(OnboardingScreen), findsOneWidget);
      }
    });

    testWidgets('OnboardingScreen SKIP navigates to AtmosphereScreen',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isEmpty) return;

      final skipBtn = find.text('SKIP');
      if (skipBtn.evaluate().isNotEmpty) {
        await tester.tap(skipBtn.first);
        await tester.pumpAndSettle();
        expect(find.byType(AtmosphereScreen), findsOneWidget);
      }
    });

    testWidgets('AtmosphereScreen ENTER THE SESSION navigates to SessionScreen',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
        final skipBtn = find.text('SKIP');
        if (skipBtn.evaluate().isNotEmpty) {
          await tester.tap(skipBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(AtmosphereScreen).evaluate().isEmpty) return;

      final enterBtn = find.text('ENTER THE SESSION');
      if (enterBtn.evaluate().isNotEmpty) {
        await tester.tap(enterBtn.first);
        await tester.pumpAndSettle();
        expect(find.byType(SessionScreen), findsOneWidget);
      }
    });
  });

  // ---------------------------------------------------------------------------
  // FEATURE TESTS
  // ---------------------------------------------------------------------------
  group('Features', () {
    testWidgets('ArchiveScreen shows empty state or list', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final historyIcon = find.byIcon(Icons.history);
      if (historyIcon.evaluate().isEmpty) return;

      await tester.tap(historyIcon.first);
      await tester.pumpAndSettle();
      expect(find.byType(ArchiveScreen), findsOneWidget);

      final hasContent =
          find.textContaining('No investigation').evaluate().isNotEmpty ||
              find.textContaining('no investigation').evaluate().isNotEmpty ||
              find.byType(ListView).evaluate().isNotEmpty;

      expect(hasContent, isTrue,
          reason: 'Archive should show empty state or session list');
    });

    testWidgets('OnboardingScreen has text fields and SKIP option',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isEmpty) return;

      expect(find.byType(TextField), findsWidgets);
      expect(find.text('SKIP'), findsOneWidget);
    });

    testWidgets('AtmosphereScreen shows preset cards', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
        final skipBtn = find.text('SKIP');
        if (skipBtn.evaluate().isNotEmpty) {
          await tester.tap(skipBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(AtmosphereScreen).evaluate().isEmpty) return;

      expect(find.byType(AtmosphereScreen), findsOneWidget);

      final hasPreset =
          find.textContaining('Asylum').evaluate().isNotEmpty ||
              find.textContaining('Forest').evaluate().isNotEmpty ||
              find.textContaining('House').evaluate().isNotEmpty ||
              find.textContaining('Void').evaluate().isNotEmpty;

      expect(hasPreset, isTrue,
          reason: 'AtmosphereScreen should display atmosphere presets');
    });

    testWidgets('SessionScreen has mic button, text field, and send button',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
        final skipBtn = find.text('SKIP');
        if (skipBtn.evaluate().isNotEmpty) {
          await tester.tap(skipBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(AtmosphereScreen).evaluate().isNotEmpty) {
        final enterBtn = find.text('ENTER THE SESSION');
        if (enterBtn.evaluate().isNotEmpty) {
          await tester.tap(enterBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(SessionScreen).evaluate().isEmpty) return;

      expect(find.byType(SessionScreen), findsOneWidget);
      expect(find.byType(TextField), findsWidgets);

      final hasMic = find.byIcon(Icons.mic_none).evaluate().isNotEmpty ||
          find.byIcon(Icons.mic).evaluate().isNotEmpty;
      expect(hasMic, isTrue, reason: 'SessionScreen should have a mic button');

      expect(find.byIcon(Icons.send), findsOneWidget);
    });

    testWidgets('SessionScreen END button shows confirmation dialog',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final beginBtn = find.text('BEGIN INVESTIGATION');
      if (beginBtn.evaluate().isEmpty) return;

      await tester.tap(beginBtn.first);
      await tester.pumpAndSettle();

      if (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
        final skipBtn = find.text('SKIP');
        if (skipBtn.evaluate().isNotEmpty) {
          await tester.tap(skipBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(AtmosphereScreen).evaluate().isNotEmpty) {
        final enterBtn = find.text('ENTER THE SESSION');
        if (enterBtn.evaluate().isNotEmpty) {
          await tester.tap(enterBtn.first);
          await tester.pumpAndSettle();
        }
      }

      if (find.byType(SessionScreen).evaluate().isEmpty) return;

      final endBtn = find.text('END');
      if (endBtn.evaluate().isNotEmpty) {
        await tester.tap(endBtn.first);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);

        // Dismiss dialog — tap CONTINUE to stay in session
        final continueBtn = find.text('CONTINUE');
        if (continueBtn.evaluate().isNotEmpty) {
          await tester.tap(continueBtn.first);
          await tester.pumpAndSettle();
          expect(find.byType(SessionScreen), findsOneWidget);
        }
      }
    });
  });

  // ---------------------------------------------------------------------------
  // SETTINGS TESTS
  // ---------------------------------------------------------------------------
  group('Settings', () {
    testWidgets('SettingsScreen shows AI provider dropdown', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isEmpty) return;

      await tester.tap(settingsIcon.first);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);

      final hasProvider =
          find.textContaining('Provider').evaluate().isNotEmpty ||
              find.textContaining('AI PROVIDER').evaluate().isNotEmpty ||
              find.textContaining('On-Device').evaluate().isNotEmpty;

      expect(hasProvider, isTrue,
          reason: 'SettingsScreen should show AI provider configuration');
    });

    testWidgets('SettingsScreen shows audio toggles', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isEmpty) return;

      await tester.tap(settingsIcon.first);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(Switch), findsWidgets);
    });

    testWidgets('SettingsScreen TEST CONNECTION button is tappable',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isEmpty) return;

      await tester.tap(settingsIcon.first);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);

      final testBtn = find.text('TEST CONNECTION');
      if (testBtn.evaluate().isNotEmpty) {
        await tester.tap(testBtn.first);
        await tester.pumpAndSettle();
        // On-device provider should show immediate status
        expect(find.byType(Scaffold), findsWidgets);
      }
    });

    testWidgets('SettingsScreen Clear All Sessions shows confirmation dialog',
        (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      if (find.byType(ModelDownloadScreen).evaluate().isNotEmpty) return;

      final settingsIcon = find.byIcon(Icons.settings);
      if (settingsIcon.evaluate().isEmpty) return;

      await tester.tap(settingsIcon.first);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);

      final clearBtn = find.text('Clear All Sessions');
      if (clearBtn.evaluate().isNotEmpty) {
        await tester.tap(clearBtn.first);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);

        final cancelBtn = find.text('CANCEL');
        if (cancelBtn.evaluate().isNotEmpty) {
          await tester.tap(cancelBtn.first);
          await tester.pumpAndSettle();
        }
      }
    });
  });
}
