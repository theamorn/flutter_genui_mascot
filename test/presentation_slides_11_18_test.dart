import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/presentation/deck_config.dart';
import 'package:gen_ui/presentation/deck_theme.dart';
import 'package:gen_ui/presentation/slides/slides_11_to_16.dart';
import 'package:gen_ui/presentation/slides/slides_17_to_18.dart';
import 'package:gen_ui/presentation/widgets/devfest_motifs.dart';
import 'package:gen_ui/services/gemini_service.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';
import 'package:gen_ui/widgets/charts/expense_burn_rate_chart.dart';
import 'package:gen_ui/widgets/charts/stock_portfolio_chart.dart';
import 'package:qr_flutter/qr_flutter.dart';

final Uint8List _kSamplePng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

Widget _fakeGpuStage(BuildContext _) => const ColoredBox(
      color: Color(0xFF0C1A2A),
      child: Center(
        child: Text(
          'GPU_OVERRIDE_ACTIVE',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );

class _StubSlide extends FlutterDeckSlideWidget {
  const _StubSlide(int index)
      : _index = index,
        super(
          configuration: const FlutterDeckSlideConfiguration(route: '/stub'),
        );

  final int _index;

  @override
  FlutterDeckSlideConfiguration get configuration => FlutterDeckSlideConfiguration(
        route: '/stub-$_index',
        speakerNotes: 'stub',
      );

  @override
  Widget build(BuildContext context) =>
      FlutterDeckSlide.custom(builder: (_) => const SizedBox.shrink());
}

/// Mounts [targetSlide] at its actual 1-based [slideNumber] so
/// [ActiveSlideGpuGate] sees the real slide index when navigated to.
Future<void> _pumpSingleSlideAtNumber(
  WidgetTester tester, {
  required int slideNumber,
  required FlutterDeckSlideWidget targetSlide,
  required Size viewportSize,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final slides = <FlutterDeckSlideWidget>[
    for (var i = 1; i < slideNumber; i++) _StubSlide(i),
    targetSlide,
  ];

  await tester.pumpWidget(
    FlutterDeckApp(
      themeMode: ThemeMode.light,
      lightTheme: buildDevFestLightTheme(),
      darkTheme: buildDevFestDarkTheme(),
      configuration: const FlutterDeckConfiguration(
        showProgress: false,
        controls: FlutterDeckControlsConfiguration(
          presenterToolbarVisible: false,
        ),
      ),
      slides: slides,
    ),
  );
  await tester.pump();

  if (slideNumber > 1) {
    final deckCtx = tester.element(find.byType(Scaffold).first);
    deckCtx.flutterDeck.goToSlide(slideNumber);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  } else {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  tearDown(() {
    DeckStageMode.resetToDefault();
    resetSlide12MascotSession();
  });

  List<({int number, FlutterDeckSlideWidget slide})> buildSlides11To18() => [
        (number: 11, slide: const TextAndChartsSlide()),
        (
          number: 12,
          slide: AiImageGenSlide(
            sampleSelfieLoader: () async => _kSamplePng,
          ),
        ),
        (number: 13, slide: const PhysicsAndShaderSlide()),
        (
          number: 14,
          slide: RealTime3dSlide(gpuChildOverride: _fakeGpuStage),
        ),
        (
          number: 15,
          slide: LivingWorld3dSlide(gpuChildOverride: _fakeGpuStage),
        ),
        (
          number: 16,
          slide: const OneAppChatSlide(offlineOverride: true),
        ),
        (number: 17, slide: const ImaginationSummarySlide()),
        (
          number: 18,
          slide: ClosingIslandQrSlide(gpuChildOverride: _fakeGpuStage),
        ),
      ];

  test('Slides 11-18 all define unique routes and non-empty speakerNotes', () {
    final entries = buildSlides11To18();
    final routes = <String>{};
    for (final e in entries) {
      final cfg = e.slide.configuration;
      expect(cfg, isNotNull);
      expect(routes.add(cfg!.route), isTrue);
      expect(cfg.speakerNotes.trim(), isNotEmpty);
    }
    expect(entries.length, 8);
  });

  for (final size in const <Size>[Size(1280, 720), Size(1440, 900)]) {
    testWidgets(
      'Slides 11-18 render at ${size.width.toInt()}x${size.height.toInt()} with zero overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        try {
          FlutterError.onError = errors.add;
          for (final entry in buildSlides11To18()) {
            await _pumpSingleSlideAtNumber(
              tester,
              slideNumber: entry.number,
              targetSlide: entry.slide,
              viewportSize: size,
            );

            if (errors.isNotEmpty) {
              break;
            }
            expect(find.textContaining('ACT '), findsNothing);
            expect(find.textContaining('LEVEL 2'), findsNothing);
          }
        } finally {
          FlutterError.onError = prevHandler;
        }
        expect(
          errors,
          isEmpty,
          reason: 'Layout/render errors at $size: $errors',
        );
      },
    );
  }

  testWidgets('Slide 11 switches across all 4 live chart tabs cleanly', (tester) async {
    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 11,
      targetSlide: const TextAndChartsSlide(),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('Text & Charts'), findsOneWidget);
    expect(find.textContaining('LEVEL 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_11_tab_sankey')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CashflowSankeyChart), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_11_tab_burn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ExpenseBurnRateChart), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_11_tab_donut')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(PortfolioAllocationDonut), findsOneWidget);
    expect(find.byType(StockSparkline), findsWidgets);
  });

  testWidgets('Slide 12 focuses on AI Image Gen without holo_foil.glsl pill and loads sample selfie', (tester) async {
    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 12,
      targetSlide: AiImageGenSlide(
        sampleSelfieLoader: () async => _kSamplePng,
      ),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('AI Image Gen'), findsOneWidget);
    expect(find.text('gemini-nano-banana-2.1'), findsOneWidget);
    expect(find.text('holo_foil.glsl'), findsNothing);

    await tester.tap(find.byKey(const Key('slide_12_sample_selfie_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Retake'), findsOneWidget);
  });

  testWidgets('Slide 13 showcases 2D Physics + Shader with holo_foil.glsl pill and Claim trigger', (tester) async {
    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 13,
      targetSlide: const PhysicsAndShaderSlide(),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('2D Physics + Shader'), findsOneWidget);
    expect(find.text('Flame 2D'), findsOneWidget);
    expect(find.text('holo_foil.glsl'), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_13_flick_btn')));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('slide_13_claim_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('SAVINGS BONUS CLAIMED!'), findsOneWidget);
  });

  testWidgets('Slide 15 toggles fullscreen expand cleanly without dropping GPU stage', (tester) async {
    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 15,
      targetSlide: LivingWorld3dSlide(gpuChildOverride: _fakeGpuStage),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('3D Living World'), findsOneWidget);
    expect(find.text('GPU_OVERRIDE_ACTIVE'), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_15_expand_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('3D Living World'), findsNothing);
    expect(find.text('GPU_OVERRIDE_ACTIVE'), findsOneWidget);
    expect(find.byKey(const Key('slide_15_exit_expand_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_15_exit_expand_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('3D Living World'), findsOneWidget);
  });

  testWidgets('Slide 16 fires stage prompt chips and reset cleanly in offline ChatScreen', (tester) async {
    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 16,
      targetSlide: const OneAppChatSlide(offlineOverride: true),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('One App'), findsOneWidget);
    expect(find.text('One Chat · Every Widget'), findsOneWidget);
    expect(find.byType(ChatScreen), findsOneWidget);

    // ChatScreen fills the DemoStageFrame container instead of a 410px letterbox.
    final stageSize = tester.getSize(find.byType(DemoStageFrame));
    final chatSize = tester.getSize(find.byType(ChatScreen));
    expect(chatSize.width, greaterThan(600));
    expect(chatSize.width, closeTo(stageSize.width - 5, 4));

    await tester.tap(find.text('🌊 Cashflow Sankey'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Show my monthly salary cashflow', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byType(CashflowSankeyChart), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_16_reset_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CashflowSankeyChart), findsNothing);
  });

  testWidgets('Slide 18 renders QrImageView encoding kDeckRepoUrl and fires Encore Fireworks trigger', (tester) async {
    final fireworksTrigger = ValueNotifier<int>(0);
    addTearDown(fireworksTrigger.dispose);

    await _pumpSingleSlideAtNumber(
      tester,
      slideNumber: 18,
      targetSlide: ClosingIslandQrSlide(
        gpuChildOverride: _fakeGpuStage,
        fireworksTriggerForTest: fireworksTrigger,
      ),
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('Thank You & Q&A!'), findsOneWidget);
    expect(find.text('GPU_OVERRIDE_ACTIVE'), findsOneWidget);
    expect(find.text('18 / 18'), findsNothing);

    final qrFinder = find.byType(QrImageView);
    expect(qrFinder, findsOneWidget);
    final qrWidget = tester.widget<QrImageView>(qrFinder);
    expect(qrWidget.semanticsLabel, kDeckRepoUrl);
    expect(qrWidget.size, 216);

    // Toggle button hides and re-shows the 2x QR code cleanly.
    final toggleQrBtn = find.byKey(const Key('slide_18_toggle_qr_btn'));
    expect(toggleQrBtn, findsOneWidget);
    await tester.tap(toggleQrBtn);
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('Show QR'), findsOneWidget);

    await tester.tap(toggleQrBtn);
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.textContaining('Hide QR'), findsOneWidget);

    expect(fireworksTrigger.value, 0);
    await tester.tap(find.byKey(const Key('slide_18_encore_fireworks_btn')));
    await tester.pump();
    expect(fireworksTrigger.value, 1);
  });

  testWidgets(
    'Slide 12 persists in-flight Gemini generation across slides and displays finished slip in Slide 16 bottom-left corner',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final pendingImage = Completer<Uint8List?>();
      final mockService = GeminiMascotService(
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) =>
            pendingImage.future,
      );

      final slides = <FlutterDeckSlideWidget>[
        for (var i = 1; i <= 11; i++) _StubSlide(i),
        AiImageGenSlide(
          geminiService: mockService,
          sampleSelfieLoader: () async => _kSamplePng,
        ),
        const PhysicsAndShaderSlide(),
        const _StubSlide(14),
        const _StubSlide(15),
        const OneAppChatSlide(offlineOverride: true),
      ];

      await tester.pumpWidget(
        FlutterDeckApp(
          themeMode: ThemeMode.light,
          lightTheme: buildDevFestLightTheme(),
          darkTheme: buildDevFestDarkTheme(),
          configuration: const FlutterDeckConfiguration(
            showProgress: false,
            controls: FlutterDeckControlsConfiguration(
              presenterToolbarVisible: false,
            ),
          ),
          slides: slides,
        ),
      );
      await tester.pump();

      final deck = tester.element(find.byType(Scaffold).first).flutterDeck;

      // 1. Go to Slide 12, pick sample selfie, change category to Food, start Gemini gen.
      deck.goToSlide(12);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('slide_12_sample_selfie_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Retake'), findsOneWidget);

      await tester.ensureVisible(find.text('Food'));
      await tester.tap(find.text('Food'));
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const Key('generate_mascot_slip_btn')),
      );
      await tester.tap(find.byKey(const Key('generate_mascot_slip_btn')));
      await tester.pump();
      expect(
        find.text('Gemini is painting your custom e-slip...'),
        findsOneWidget,
      );

      // 2. Leave Slide 12 while Gemini is still working (visit Slide 13, then Slide 16).
      deck.goToSlide(13);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2D Physics + Shader'), findsOneWidget);

      deck.goToSlide(16);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('slide_16_generating_slip_card')), findsOneWidget);

      // 3. Gemini finishes in the background while speaker is on Slide 16!
      pendingImage.complete(_kSamplePng);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final slipCardFinder = find.byKey(const Key('slide_16_generated_slip_card'));
      expect(slipCardFinder, findsOneWidget);
      expect(find.byKey(const Key('slide_16_generated_slip_image')), findsOneWidget);
      expect(find.textContaining('Food'), findsWidgets);

      // Verify card sits in the bottom-left corner of the 1280x720 slide.
      final cardRect = tester.getRect(slipCardFinder);
      expect(cardRect.left, lessThan(200));
      expect(cardRect.bottom, greaterThan(450));

      // Tapping the bottom-left slip opens a larger preview dialog cleanly.
      await tester.tap(slipCardFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.text('CLOSE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(Dialog), findsNothing);

      // 4. Go BACK to Slide 12 and verify finished slip, selfie, and Food category persist!
      deck.goToSlide(12);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('generated_mascot_image')), findsOneWidget);
      expect(find.text('REGENERATE MASCOT'), findsOneWidget);
      expect(find.text('Retake'), findsOneWidget);
      expect(find.text('FOOD'), findsOneWidget);
    },
  );
}
