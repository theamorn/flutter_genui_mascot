import 'dart:ui' show PointerDeviceKind;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/presentation/deck_config.dart';
import 'package:gen_ui/presentation/deck_theme.dart';
import 'package:gen_ui/presentation/slides/slides_01_to_05.dart';
import 'package:gen_ui/presentation/slides/slides_06_to_10.dart';

Future<void> _pumpSlidesInDeck(
  WidgetTester tester, {
  required List<FlutterDeckSlideWidget> slides,
  required Size viewportSize,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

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
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  final List<FlutterDeckSlideWidget> slides1To10 = <FlutterDeckSlideWidget>[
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
  ];

  test('Slides 1-10 all define unique routes and non-empty speakerNotes', () {
    final routes = <String>{};
    for (final slide in slides1To10) {
      final cfg = slide.configuration;
      expect(cfg, isNotNull);
      expect(routes.add(cfg!.route), isTrue, reason: 'Duplicate route ${cfg.route}');
      expect(cfg.speakerNotes.trim(), isNotEmpty, reason: 'Empty notes on ${cfg.route}');
    }
    expect(slides1To10.length, 10);
  });

  for (final size in const <Size>[Size(1280, 720), Size(1440, 900)]) {
    testWidgets(
      'Slides 1-10 render at ${size.width.toInt()}x${size.height.toInt()} with zero overflow and minimal chrome',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevHandler);

        for (var i = 0; i < slides1To10.length; i++) {
          await _pumpSlidesInDeck(
            tester,
            slides: <FlutterDeckSlideWidget>[slides1To10[i]],
            viewportSize: size,
          );

          expect(
            errors,
            isEmpty,
            reason: 'Layout/render error on Slide ${i + 1} at $size: $errors',
          );
          expect(find.textContaining('ACT 1'), findsNothing);
          expect(find.textContaining('LEVEL 1'), findsNothing);
          expect(
            find.textContaining('GDG DevFest Vientiane · Amorn'),
            findsNothing,
          );
        }
      },
    );
  }

  testWidgets('Slide 1 renders exact official talk title, subtitle and speaker identity', (tester) async {
    await _pumpSlidesInDeck(
      tester,
      slides: const <FlutterDeckSlideWidget>[TitleSlide()],
      viewportSize: const Size(1280, 720),
    );

    expect(find.textContaining('From Text to'), findsOneWidget);
    expect(find.textContaining('Pixels & Widgets'), findsOneWidget);
    expect(find.text(kTalkSubtitle), findsOneWidget);
    expect(find.text(kSpeakerName), findsOneWidget);
    expect(find.text(kSpeakerRole), findsOneWidget);
    expect(find.text('01 / 18'), findsNothing);
  });

  testWidgets('Slide 3 starts with Chat Wall and toggles to live DailyBalanceCard on folder tab tap', (tester) async {
    await _pumpSlidesInDeck(
      tester,
      slides: const <FlutterDeckSlideWidget>[WallOfTextSlide()],
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('TRADITIONAL CHAT WALL'), findsOneWidget);
    expect(find.textContaining('Hello Bank!'), findsOneWidget);
    expect(find.byType(DailyBalanceCard), findsNothing);
    expect(find.text('03 / 18'), findsOneWidget);

    await tester.tap(find.byKey(const Key('slide_03_mode_tab')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('A2UI v1.0 · LIVE FLUTTER WIDGET'), findsOneWidget);
    expect(find.byType(DailyBalanceCard), findsOneWidget);
    expect(find.text('฿330'), findsOneWidget);
  });

  test('Slides 6-8 explain A2UI before Slides 9-10 cover Firebase AI Logic & Gemini Modalities', () {
    expect(const IntroducingA2uiSlide().configuration?.route, '/slide-06');
    expect(const A2uiCatalogMapSlide().configuration?.route, '/slide-07');
    expect(const A2uiSafetySlide().configuration?.route, '/slide-08');
    expect(const FirebaseAiLogicSlide().configuration?.route, '/slide-09');
    expect(const GeminiModalitiesSlide().configuration?.route, '/slide-10');
  });

  testWidgets('Slide 10 renders all 4 Gemini modalities (Text, Image, Audio, Video)', (tester) async {
    await _pumpSlidesInDeck(
      tester,
      slides: const <FlutterDeckSlideWidget>[GeminiModalitiesSlide()],
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Image'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('✨ TODAY’S DEMO'), findsNWidgets(2));
    expect(find.text('ALSO SUPPORTED'), findsNWidgets(2));
    expect(find.text('10 / 18'), findsOneWidget);
  });

  testWidgets('Code blocks on Slide 7 (A2UI JSON + widget call) and Slide 9 (Firebase AI Dart) are mouse-selectable', (tester) async {
    // Slide 7: A2UI JSON snippet + DailyBalanceCard call
    await _pumpSlidesInDeck(
      tester,
      slides: const <FlutterDeckSlideWidget>[A2uiCatalogMapSlide()],
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('07 / 18'), findsOneWidget);
    expect(find.byType(SelectionArea), findsAtLeastNWidgets(2));

    final jsonCodeRect = tester.getRect(find.byType(FlutterDeckCodeHighlight));
    final drag1 = await tester.startGesture(
      Offset(jsonCodeRect.left + 20, jsonCodeRect.top + 28),
      kind: PointerDeviceKind.mouse,
    );
    await drag1.moveTo(Offset(jsonCodeRect.right - 20, jsonCodeRect.top + 84));
    await drag1.up();
    await tester.pump();
    final jsonParagraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(FlutterDeckCodeHighlight),
        matching: find.byType(RichText),
      ).first,
    );
    expect(
      jsonParagraph.selections.any((s) => !s.isCollapsed),
      isTrue,
      reason: 'Dragging across Slide 7 JSON code should highlight selectable text',
    );

    // Slide 9: Firebase AI Logic Dart snippet
    await _pumpSlidesInDeck(
      tester,
      slides: const <FlutterDeckSlideWidget>[FirebaseAiLogicSlide()],
      viewportSize: const Size(1280, 720),
    );

    expect(find.text('09 / 18'), findsOneWidget);
    expect(find.byType(SelectionArea), findsAtLeastNWidgets(1));

    final dartCodeRect = tester.getRect(find.byType(FlutterDeckCodeHighlight));
    final drag2 = await tester.startGesture(
      Offset(dartCodeRect.left + 20, dartCodeRect.top + 28),
      kind: PointerDeviceKind.mouse,
    );
    await drag2.moveTo(Offset(dartCodeRect.right - 20, dartCodeRect.top + 96));
    await drag2.up();
    await tester.pump();
    final dartParagraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(FlutterDeckCodeHighlight),
        matching: find.byType(RichText),
      ).first,
    );
    expect(
      dartParagraph.selections.any((s) => !s.isCollapsed),
      isTrue,
      reason: 'Dragging across Slide 9 Dart code should highlight selectable text',
    );
  });
}
