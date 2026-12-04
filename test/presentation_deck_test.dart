import 'dart:ui' show PointerDeviceKind;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/presentation/deck_config.dart';
import 'package:gen_ui/presentation/deck_theme.dart';
import 'package:gen_ui/presentation/devfest_deck_app.dart';

Widget _fakeGpuStage(BuildContext _) => const ColoredBox(
      color: Color(0xFF0C1A2A),
      child: Center(
        child: Text(
          'DECK_GPU_TEST_STAGE',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );

void main() {
  tearDown(() {
    DeckStageMode.resetToDefault();
  });

  testWidgets('DevFestDeckApp mounts 18 slides in Light DevFest 2026 theme and toggles N-key rehearsal notes', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      DevFestDeckApp(
        initialOffline: true,
        gpuOverrideForTest: _fakeGpuStage,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final slideCtx = tester.element(find.byType(Scaffold).first);
    final deck = slideCtx.flutterDeck;
    expect(deck.router.slides.length, 18);

    // Light DevFest 2026 Off White theme is the default.
    final deckTheme = FlutterDeckTheme.of(slideCtx);
    expect(deckTheme.slideTheme.backgroundColor, DevFestColors.offWhite);
    expect(deckTheme.slideTheme.color, DevFestColors.black02);

    // Rehearsal notes drawer is hidden by default and toggles via N key.
    expect(find.byKey(const Key('rehearsal_notes_drawer')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.byKey(const Key('rehearsal_notes_drawer')), findsOneWidget);
    expect(find.textContaining('SLIDE 01 / 18'), findsOneWidget);

    // Offline toggle inside rehearsal drawer works cleanly.
    expect(DeckStageMode.offline, isTrue);
    await tester.tap(find.byKey(const Key('rehearsal_offline_toggle')));
    await tester.pump();
    expect(DeckStageMode.offline, isFalse);

    // Press N again to hide rehearsal notes drawer.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.byKey(const Key('rehearsal_notes_drawer')), findsNothing);
  });

  for (final size in const <Size>[Size(1280, 720), Size(1440, 900)]) {
    testWidgets(
      'Review Focus #5: full 18-slide walkthrough at ${size.width.toInt()}x${size.height.toInt()} has zero overflow, non-empty speakerNotes, and minimal chrome',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        try {
          FlutterError.onError = errors.add;

          await tester.pumpWidget(
            DevFestDeckApp(
              initialOffline: true,
              gpuOverrideForTest: _fakeGpuStage,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          final deck = tester.element(find.byType(Scaffold).first).flutterDeck;
          expect(deck.router.slides.length, 18);

          for (var slideNum = 1; slideNum <= 18; slideNum++) {
            if (slideNum > 1) {
              deck.goToSlide(slideNum);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 250));
            }

            if (errors.isNotEmpty) {
              break;
            }

            final config = deck.router.currentSlideConfiguration;
            expect(
              config.speakerNotes.trim(),
              isNotEmpty,
              reason: 'Slide $slideNum missing speakerNotes',
            );
            expect(
              find.textContaining('GDG DevFest Vientiane · Amorn'),
              findsNothing,
              reason: 'Repeated footer found on Slide $slideNum',
            );

            final numLabel = '${slideNum.toString().padLeft(2, '0')} / 18';
            if (slideNum == 1 || slideNum == 18) {
              expect(
                find.text(numLabel),
                findsNothing,
                reason: 'Slide $slideNum should hide slide number pill',
              );
            } else {
              expect(
                find.text(numLabel),
                findsOneWidget,
                reason: 'Slide $slideNum missing minimal slide number pill',
              );
            }
          }
        } finally {
          FlutterError.onError = prevHandler;
        }

        expect(
          errors,
          isEmpty,
          reason: 'Layout/render errors across 18 slides at $size: $errors',
        );
      },
    );
  }

  testWidgets('Deck places A2UI on Slides 6-8, Firebase AI on Slide 9, and ArrowRight still advances after selecting code', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      DevFestDeckApp(
        initialOffline: true,
        gpuOverrideForTest: _fakeGpuStage,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final deck = tester.element(find.byType(Scaffold).first).flutterDeck;
    expect(
      deck.router.slides.sublist(5, 10).map((s) => s.configuration.title).toList(),
      <String>[
        'Beyond Text: What Is A2UI?',
        'How A2UI Maps JSON to Flutter',
        'Why A2UI Is Safe & Native',
        'Connect Gemini Using Firebase AI Logic',
        'Gemini Modalities: Text, Image, Audio & Video',
      ],
    );

    // Jump to Slide 9, mouse-drag select code, then press ArrowRight to advance.
    deck.goToSlide(9);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('09 / 18'), findsOneWidget);

    final codeRect = tester.getRect(find.byType(FlutterDeckCodeHighlight));
    final drag = await tester.startGesture(
      Offset(codeRect.left + 20, codeRect.top + 28),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(Offset(codeRect.right - 20, codeRect.top + 96));
    await drag.up();
    await tester.pump();

    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(FlutterDeckCodeHighlight),
        matching: find.byType(RichText),
      ).first,
    );
    expect(paragraph.selections.any((s) => !s.isCollapsed), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      deck.slideNumber,
      10,
      reason: 'ArrowRight must still advance to Slide 10 after selecting code text',
    );
  });
}
