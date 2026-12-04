// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_deck/flutter_deck.dart';

import 'deck_config.dart';
import 'deck_theme.dart';
import 'slides/slides_01_to_05.dart';
import 'slides/slides_06_to_10.dart';
import 'slides/slides_11_to_16.dart';
import 'slides/slides_17_to_18.dart';
import 'widgets/deck_guards.dart';

/// Root 18-slide GDG DevFest Vientiane 2026 interactive `flutter_deck` app.
class DevFestDeckApp extends StatefulWidget {
  const DevFestDeckApp({
    super.key,
    this.initialOffline,
    @visibleForTesting this.gpuOverrideForTest,
  });

  final bool? initialOffline;
  final WidgetBuilder? gpuOverrideForTest;

  @override
  State<DevFestDeckApp> createState() => _DevFestDeckAppState();
}

class _DevFestDeckAppState extends State<DevFestDeckApp> {
  late final List<FlutterDeckSlideWidget> _slides;

  @override
  void initState() {
    super.initState();
    if (widget.initialOffline != null) {
      DeckStageMode.setOffline(widget.initialOffline!);
    }
    _slides = <FlutterDeckSlideWidget>[
      const TitleSlide(),
      const MorningPromptSlide(),
      const WallOfTextSlide(),
      const FoeVsHeroSlide(),
      const JustAddUiQuoteSlide(),
      const IntroducingA2uiSlide(),
      const A2uiCatalogMapSlide(),
      const A2uiSafetySlide(),
      const FirebaseAiLogicSlide(),
      const GeminiModalitiesSlide(),
      const TextAndChartsSlide(),
      const AiImageGenSlide(),
      const PhysicsAndShaderSlide(),
      RealTime3dSlide(gpuChildOverride: widget.gpuOverrideForTest),
      LivingWorld3dSlide(gpuChildOverride: widget.gpuOverrideForTest),
      OneAppChatSlide(
        gpuChildOverride: widget.gpuOverrideForTest,
        offlineOverride: widget.initialOffline,
      ),
      const ImaginationSummarySlide(),
      ClosingIslandQrSlide(gpuChildOverride: widget.gpuOverrideForTest),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return FlutterDeckApp(
      themeMode: ThemeMode.light,
      lightTheme: buildDevFestLightTheme(),
      darkTheme: buildDevFestDarkTheme(),
      speakerInfo: const FlutterDeckSpeakerInfo(
        name: kSpeakerName,
        description: kSpeakerRole,
        socialHandle: 'GDG DevFest $kEventLocation $kEventYear',
        imagePath: 'assets/slides/sample_stage_selfie.png',
      ),
      configuration: const FlutterDeckConfiguration(
        showProgress: true,
        progressIndicator: FlutterDeckProgressIndicator.solid(
          color: DevFestColors.blue,
          backgroundColor: Color(0x221E1E1E),
        ),
        footer: FlutterDeckFooterConfiguration(showFooter: false),
        header: FlutterDeckHeaderConfiguration(showHeader: false),
        transition: FlutterDeckTransition.fade(),
        controls: FlutterDeckControlsConfiguration(
          presenterToolbarVisible: true,
          gestures: FlutterDeckGesturesConfiguration.mobileOnly(),
          shortcuts: FlutterDeckShortcutsConfiguration(
            nextSlide: {
              SingleActivator(LogicalKeyboardKey.arrowRight),
              SingleActivator(LogicalKeyboardKey.space),
              SingleActivator(LogicalKeyboardKey.pageDown),
            },
            previousSlide: {
              SingleActivator(LogicalKeyboardKey.arrowLeft),
              SingleActivator(LogicalKeyboardKey.pageUp),
            },
            toggleMarker: {
              SingleActivator(LogicalKeyboardKey.keyM),
            },
            toggleNavigationDrawer: {
              SingleActivator(LogicalKeyboardKey.period),
            },
          ),
        ),
      ),
      plugins: const <FlutterDeckPlugin>[
        DeckRehearsalNotesPlugin(),
      ],
      slides: _slides,
    );
  }
}
