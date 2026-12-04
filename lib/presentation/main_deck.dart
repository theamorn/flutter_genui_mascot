import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../catalog.dart';
import '../firebase_options.dart';
import '../main.dart' show resolveAppCheckDebugToken;
import 'deck_config.dart';
import 'devfest_deck_app.dart';
import 'services/deck_gemini_service.dart';

/// Dedicated macOS/desktop stage entrypoint for the 18-slide GDG DevFest
/// Vientiane 2026 presentation. Keeps `lib/main.dart` untouched.
///
/// Stage launch (live AI with offline fallback):
///   flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define-from-file=.env.local.json
///
/// Guaranteed offline stage launch:
///   flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define=DECK_OFFLINE=true
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Route A2UI MascotSlipWidget instances inside Slide 16 through our 60-second
  // timeout & offline-safe wrapper so live image generation completes cleanly.
  activeGeminiService = const DeckGeminiMascotService();

  if (!DeckStageMode.offline) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final debugToken = resolveAppCheckDebugToken();
      await FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(
          debugToken: debugToken,
        ),
        providerApple: AppleDebugProvider(
          debugToken: debugToken,
        ),
      );
    } catch (e) {
      debugPrint('DevFest deck Firebase initialization warning (offline fallback ready): $e');
    }
  }

  runApp(const DevFestDeckApp());
}
