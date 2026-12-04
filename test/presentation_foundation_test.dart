import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/presentation/deck_config.dart';
import 'package:gen_ui/presentation/deck_theme.dart';
import 'package:gen_ui/presentation/services/deck_gemini_service.dart';
import 'package:gen_ui/presentation/widgets/deck_guards.dart';
import 'package:gen_ui/presentation/widgets/devfest_motifs.dart';

final Uint8List _kFakeFallbackPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4,
]);
final Uint8List _kFakeLivePng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 9, 8, 7, 6,
]);

class _SimpleTestSlide extends FlutterDeckSlideWidget {
  const _SimpleTestSlide({
    required this.route,
    required this.child,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(route: '/placeholder'),
        );

  final String route;
  final Widget child;

  @override
  FlutterDeckSlideConfiguration get configuration => FlutterDeckSlideConfiguration(
        route: route,
        title: route,
        speakerNotes: 'Test notes for $route',
      );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(builder: (_) => child);
  }
}

class _LifecycleProbe extends StatefulWidget {
  const _LifecycleProbe({
    required this.id,
    required this.onMount,
    required this.onDispose,
  });

  final int id;
  final void Function(int id) onMount;
  final void Function(int id) onDispose;

  @override
  State<_LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleProbeState extends State<_LifecycleProbe> {
  @override
  void initState() {
    super.initState();
    widget.onMount(widget.id);
  }

  @override
  void dispose() {
    widget.onDispose(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text('GPU Active Slide ${widget.id}');
}

void main() {
  tearDown(() {
    DeckStageMode.resetToDefault();
  });

  group('DevFest 2026 Config & Theme Constants', () {
    test('deck_config matches verbatim DevFest Vientiane identity', () {
      expect(kTalkTitle, 'From Text to Pixels & Widgets');
      expect(kTalkSubtitle, 'Practical Flutter + AI with Gemini');
      expect(kSpeakerName, 'Amorn Apichattanakul');
      expect(kSpeakerRole, 'Flutter GDE @ KBTG');
      expect(kEventLocation, 'Vientiane');
      expect(kEventYear, '2026');
      expect(kTotalSlides, 18);
      expect(kDeckRepoUrl, startsWith('https://github.com/'));
    });

    test('DevFestColors matches official DevFest 2026 hex palette verbatim', () {
      expect(DevFestColors.offWhite, const Color(0xFFF0F0F0));
      expect(DevFestColors.black02, const Color(0xFF1E1E1E));
      expect(DevFestColors.blue, const Color(0xFF4285F4));
      expect(DevFestColors.green, const Color(0xFF34A853));
      expect(DevFestColors.yellow, const Color(0xFFF9AB00));
      expect(DevFestColors.red, const Color(0xFFEA4335));
      expect(DevFestColors.pastelBlue, const Color(0xFFC3ECF6));
      expect(DevFestColors.pastelGreen, const Color(0xFFCCF6C5));
      expect(DevFestColors.pastelYellow, const Color(0xFFFFE7A5));
      expect(DevFestColors.pastelRed, const Color(0xFFF8D8D8));
      expect(DevFestColors.halftoneBlue, const Color(0xFF57CAFF));
      expect(DevFestColors.halftoneGreen, const Color(0xFF5CDB6D));
      expect(DevFestColors.halftoneYellow, const Color(0xFFFFD427));
      expect(DevFestColors.halftonePink, const Color(0xFFFF7DAF));

      final lightTheme = buildDevFestLightTheme();
      final darkTheme = buildDevFestDarkTheme();
      expect(lightTheme.slideTheme.backgroundColor, DevFestColors.offWhite);
      expect(lightTheme.slideTheme.color, DevFestColors.black02);
      expect(darkTheme.slideTheme.backgroundColor, DevFestColors.black02);
      expect(darkTheme.slideTheme.color, DevFestColors.offWhite);
    });
  });

  group('DeckKeyboardGuard (Review Focus #1)', () {
    testWidgets('blocks ArrowRight/ArrowLeft/Space/PageUp/PageDown while editing text, allows when unfocused', (tester) async {
      final controller = TextEditingController(text: 'hi');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FlutterDeckApp(
          themeMode: ThemeMode.light,
          lightTheme: buildDevFestLightTheme(),
          configuration: const FlutterDeckConfiguration(
            showProgress: false,
            controls: FlutterDeckControlsConfiguration(
              presenterToolbarVisible: false,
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
              ),
            ),
          ),
          slides: [
            _SimpleTestSlide(
              route: '/s1',
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Slide One'),
                    DeckKeyboardGuard(
                      child: SizedBox(
                        width: 240,
                        child: TextField(
                          key: const Key('guarded_input'),
                          controller: controller,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const _SimpleTestSlide(
              route: '/s2',
              child: Center(child: Text('Slide Two')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Slide One'), findsOneWidget);

      // Focus the TextField inside DeckKeyboardGuard.
      await tester.tap(find.byKey(const Key('guarded_input')));
      await tester.pumpAndSettle();

      // Send all navigation keys while focused: slide MUST NOT advance!
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.pageDown,
        LogicalKeyboardKey.pageUp,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Slide One'), findsOneWidget, reason: '$key should not navigate while editing');
      }

      // Unfocus the TextField and verify ArrowRight navigates to Slide Two.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Slide Two'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text('Slide One'), findsOneWidget);
    });
  });

  group('ActiveSlideGpuGate (Review Focus #2)', () {
    testWidgets('mounts only the active slide 3D subtree and unmounts immediately on navigation', (tester) async {
      final mountedIds = <int>{};

      await tester.pumpWidget(
        FlutterDeckApp(
          themeMode: ThemeMode.light,
          lightTheme: buildDevFestLightTheme(),
          configuration: const FlutterDeckConfiguration(
            showProgress: false,
            controls: FlutterDeckControlsConfiguration(
              presenterToolbarVisible: false,
            ),
          ),
          slides: [
            _SimpleTestSlide(
              route: '/gpu-1',
              child: ActiveSlideGpuGate(
                slideNumber: 1,
                builder: (_) => _LifecycleProbe(
                  id: 1,
                  onMount: mountedIds.add,
                  onDispose: mountedIds.remove,
                ),
              ),
            ),
            _SimpleTestSlide(
              route: '/gpu-2',
              child: ActiveSlideGpuGate(
                slideNumber: 2,
                builder: (_) => _LifecycleProbe(
                  id: 2,
                  onMount: mountedIds.add,
                  onDispose: mountedIds.remove,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(mountedIds, {1});
      expect(find.text('GPU Active Slide 1'), findsOneWidget);

      // Navigate to slide 2 -> slide 1 GPU child unmounts, only slide 2 is mounted.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      expect(mountedIds, {2});
      expect(find.text('GPU Active Slide 2'), findsOneWidget);
      expect(find.text('GPU Active Slide 1'), findsNothing);
    });
  });

  group('DeckGeminiMascotService (Review Focus #3)', () {
    test('returns bundled fallback immediately when DeckStageMode.isOffline is true', () async {
      var liveCalled = false;
      DeckStageMode.setOffline(true);

      final service = DeckGeminiMascotService(
        timeout: const Duration(milliseconds: 50),
        fallbackLoader: () async => _kFakeFallbackPng,
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          liveCalled = true;
          return _kFakeLivePng;
        },
      );

      final bytes = await service.generateMascotSlipImage(
        category: 'Coffee',
        shopName: 'Sinouk Coffee',
        mascotAssetPath: 'assets/mascots/mascot1.png',
      );

      expect(liveCalled, isFalse);
      expect(bytes, _kFakeFallbackPng);
    });

    test('falls back cleanly when live generator throws or hangs past timeout', () async {
      DeckStageMode.setOffline(false);

      final throwingService = DeckGeminiMascotService(
        timeout: const Duration(milliseconds: 50),
        fallbackLoader: () async => _kFakeFallbackPng,
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          throw StateError('Captive portal SSL error');
        },
      );

      expect(
        await throwingService.generateMascotSlipImage(
          category: 'Coffee',
          shopName: 'Sinouk Coffee',
          mascotAssetPath: 'assets/mascots/mascot1.png',
        ),
        _kFakeFallbackPng,
      );

      final hangingService = DeckGeminiMascotService(
        timeout: const Duration(milliseconds: 40),
        fallbackLoader: () async => _kFakeFallbackPng,
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) {
          // Never completes
          return Completer<Uint8List?>().future;
        },
      );

      expect(
        await hangingService.generateMascotSlipImage(
          category: 'Coffee',
          shopName: 'Sinouk Coffee',
          mascotAssetPath: 'assets/mascots/mascot1.png',
        ),
        _kFakeFallbackPng,
      );
    });

    test('returns live bytes when online and generator succeeds within timeout', () async {
      DeckStageMode.setOffline(false);

      final liveService = DeckGeminiMascotService(
        timeout: const Duration(seconds: 2),
        fallbackLoader: () async => _kFakeFallbackPng,
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async =>
            _kFakeLivePng,
      );

      expect(
        await liveService.generateMascotSlipImage(
          category: 'Coffee',
          shopName: 'Sinouk Coffee',
          mascotAssetPath: 'assets/mascots/mascot1.png',
        ),
        _kFakeLivePng,
      );
    });
  });

  group('DevFest 2026 Vector Motifs & Minimal Chrome', () {
    testWidgets('all DevFest vector motifs render cleanly without overflow and slide pill has no speaker text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: DevFestColors.offWhite,
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        DevFestLocationLockup(),
                        SizedBox(width: 12),
                        DevFestMonolineArrow(),
                        SizedBox(width: 12),
                        DevFestMonolineGlobe(),
                        SizedBox(width: 12),
                        DevFestMonolineStarburst(size: 48),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const GdgLogoLockup(),
                    const SizedBox(height: 12),
                    const DevFestThreeDots(),
                    const SizedBox(height: 12),
                    const DevFestPill(label: 'A2UI v1.0', backgroundColor: DevFestColors.pastelBlue),
                    const SizedBox(height: 12),
                    DevFestButton(label: 'Click Me', onPressed: () {}),
                    const SizedBox(height: 12),
                    const DevFestNotchedCard(
                      showGdgNotch: true,
                      child: SizedBox(height: 120, width: 320),
                    ),
                    const SizedBox(height: 12),
                    const SizedBox(
                      height: 120,
                      width: 400,
                      child: DevFestScallopedFrame(
                        child: Center(child: Text('Quote')),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const SizedBox(
                      height: 160,
                      width: 400,
                      child: DemoStageFrame(
                        tabLabel: 'LIVE WIDGET',
                        child: Center(child: Text('Stage')),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const DevFestSlideNumberPill(slideNumber: 2),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('DevFest'), findsOneWidget);
      expect(find.text('Vientiane'), findsOneWidget);
      expect(find.text('02 / 18'), findsOneWidget);
      expect(find.textContaining('Amorn Apichattanakul'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
