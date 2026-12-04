import 'package:flutter/foundation.dart';

/// Official GDG DevFest Vientiane 2026 talk & deck identity constants.
const String kTalkTitle = 'From Text to Pixels & Widgets';
const String kTalkSubtitle = 'Practical Flutter + AI with Gemini';
const String kSpeakerName = 'Amorn Apichattanakul';
const String kSpeakerRole = 'Flutter GDE @ KBTG';
const String kEventLocation = 'Vientiane';
const String kEventYear = '2026';
const int kTotalSlides = 18;

const String kDeckRepoUrl = 'https://github.com/theamorn/flutter_genui_mascot';

/// Compile-time offline stage mode switch (`--dart-define=DECK_OFFLINE=true`).
const bool kDeckDefaultOffline = bool.fromEnvironment(
  'DECK_OFFLINE',
  defaultValue: false,
);

/// Global stage connectivity controller shared by Slide 12, Slide 16, and the
/// `N`-key rehearsal notes drawer so the speaker can toggle offline-safe mode
/// instantaneously on stage.
class DeckStageMode {
  DeckStageMode._();

  static final ValueNotifier<bool> isOffline = ValueNotifier<bool>(
    kDeckDefaultOffline,
  );

  static bool get offline => isOffline.value;

  static void setOffline(bool value) {
    isOffline.value = value;
  }

  static void toggleOffline() {
    isOffline.value = !isOffline.value;
  }

  static void resetToDefault() {
    isOffline.value = kDeckDefaultOffline;
  }
}
