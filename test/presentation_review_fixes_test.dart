import 'dart:async';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart' as fbai;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/presentation/deck_config.dart';
import 'package:gen_ui/presentation/deck_theme.dart';
import 'package:gen_ui/presentation/services/deck_gemini_service.dart';
import 'package:gen_ui/presentation/slides/slides_11_to_16.dart';
import 'package:gen_ui/presentation/slides/slides_17_to_18.dart';
import 'package:gen_ui/presentation/widgets/deck_guards.dart';
import 'package:gen_ui/services/gemini_service.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';

final Uint8List _kTinyPng = Uint8List.fromList(<int>[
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

class _SimpleSlide extends FlutterDeckSlideWidget {
  const _SimpleSlide({required this.route, required this.child})
      : super(
          configuration: const FlutterDeckSlideConfiguration(route: '/p'),
        );

  final String route;
  final Widget child;

  @override
  FlutterDeckSlideConfiguration get configuration => FlutterDeckSlideConfiguration(
        route: route,
        speakerNotes: 'notes',
      );

  @override
  Widget build(BuildContext context) =>
      FlutterDeckSlide.custom(builder: (_) => child);
}

void main() {
  tearDown(() {
    DeckStageMode.resetToDefault();
  });

  group('Critical #1: macOS Sandbox entitlements for network & Finder Photo', () {
    test('Release & DebugProfile entitlements grant network.client & user-selected.read-only without camera', () {
      for (final path in const [
        'macos/Runner/Release.entitlements',
        'macos/Runner/DebugProfile.entitlements',
      ]) {
        final content = File(path).readAsStringSync();
        expect(
          content,
          contains('com.apple.security.network.client'),
          reason: '$path must allow outbound Gemini/Firebase HTTPS requests',
        );
        expect(
          content,
          contains('com.apple.security.files.user-selected.read-only'),
          reason: '$path must allow Finder Photo selection via NSOpenPanel',
        );
        expect(
          content,
          isNot(contains('com.apple.security.device.camera')),
          reason: '$path must NOT declare macOS camera entitlements per spec',
        );
      }
    });
    test('macOS uses limited-use App Check tokens to avoid ad-hoc Keychain -34018 errors', () {
      expect(
        shouldUseLimitedUseAppCheckTokens(
          platform: TargetPlatform.macOS,
          isWeb: false,
        ),
        isTrue,
      );
      expect(
        shouldUseLimitedUseAppCheckTokens(
          platform: TargetPlatform.iOS,
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        shouldUseLimitedUseAppCheckTokens(
          platform: TargetPlatform.android,
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        shouldUseLimitedUseAppCheckTokens(
          platform: TargetPlatform.macOS,
          isWeb: true,
        ),
        isFalse,
      );
    });
  });

  group('Important #1: ChatScreen streaming timeout & Reset Chat race guard', () {
    testWidgets('ChatScreen times out stalled LLM stream and falls back to offline A2UI', (tester) async {
      final promptTrigger = ValueNotifier<String?>(null);
      addTearDown(promptTrigger.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ChatScreen(
            llmTimeout: const Duration(milliseconds: 50),
            externalPromptTrigger: promptTrigger,
            customLlmStream: (_) => StreamController<String>().stream,
          ),
        ),
      );
      await tester.pump();

      promptTrigger.value = 'Show my monthly salary cashflow';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CashflowSankeyChart), findsOneWidget);
    });

    testWidgets('ChatScreen drops stale in-flight response when Reset Chat fires mid-stream', (tester) async {
      final promptTrigger = ValueNotifier<String?>(null);
      final resetTrigger = ValueNotifier<int>(0);
      final streamCtrl = StreamController<String>();
      addTearDown(() async {
        promptTrigger.dispose();
        resetTrigger.dispose();
        if (!streamCtrl.isClosed) {
          await streamCtrl.close();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ChatScreen(
            llmTimeout: const Duration(seconds: 5),
            externalPromptTrigger: promptTrigger,
            externalResetTrigger: resetTrigger,
            customLlmStream: (_) => streamCtrl.stream,
          ),
        ),
      );
      await tester.pump();

      // Start an in-flight request.
      promptTrigger.value = 'Hi there';
      await tester.pump();
      expect(find.text('Hi there'), findsOneWidget);

      // Reset chat mid-flight BEFORE the stream finishes.
      resetTrigger.value++;
      await tester.pump();
      expect(find.text('Hi there'), findsNothing);

      // Now complete the stale stream with a distinctive reply.
      streamCtrl.add('STALE_RESPONSE_SHOULD_BE_DROPPED');
      await streamCtrl.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('STALE_RESPONSE_SHOULD_BE_DROPPED'), findsNothing);
    });
  });

  group('Important #2: DeckKeyboardGuard cursor movement & Slide 16 TextField', () {
    testWidgets('ArrowLeft moves cursor inside focused TextField while blocking slide navigation', (tester) async {
      final controller = TextEditingController(text: 'hello');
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
                },
                previousSlide: {
                  SingleActivator(LogicalKeyboardKey.arrowLeft),
                },
              ),
            ),
          ),
          slides: [
            _SimpleSlide(
              route: '/edit-1',
              child: Center(
                child: DeckKeyboardGuard(
                  child: SizedBox(
                    width: 240,
                    child: TextField(
                      key: const Key('cursor_field'),
                      controller: controller,
                    ),
                  ),
                ),
              ),
            ),
            const _SimpleSlide(
              route: '/edit-2',
              child: Center(child: Text('SECOND_SLIDE')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cursor_field')));
      await tester.pumpAndSettle();
      controller.selection = const TextSelection.collapsed(offset: 5);
      await tester.pump();

      // Pressing ArrowLeft should move the caret left (5 -> 4), NOT flip slides.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(find.text('SECOND_SLIDE'), findsNothing);
      expect(controller.selection.baseOffset, 4);

      // Pressing ArrowRight should move the caret back right (4 -> 5), NOT flip slides.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(find.text('SECOND_SLIDE'), findsNothing);
      expect(controller.selection.baseOffset, 5);
    });

    testWidgets('Slide 16 chat_input_field stays on Slide 16 when pressing ArrowRight/Space', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final slides = <FlutterDeckSlideWidget>[
        for (var i = 1; i <= 15; i++)
          _SimpleSlide(route: '/s-$i', child: const SizedBox.shrink()),
        const OneAppChatSlide(offlineOverride: true),
        const ImaginationSummarySlide(),
      ];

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
          slides: slides,
        ),
      );
      await tester.pump();
      tester.element(find.byType(Scaffold).first).flutterDeck.goToSlide(16);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('chat_input_field')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_input_field')));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      // Still on Slide 16, NOT navigated to Slide 17!
      expect(find.text('One App'), findsOneWidget);
      expect(find.textContaining('You Own the Catalog'), findsNothing);
    });
  });

  group('Important #3: Live Slide 16 at 1440x900 & desktop onCustomSlipPick hook', () {
    testWidgets('ChatScreen invokes onCustomSlipPick instead of pushing SelfieCameraPage', (tester) async {
      var pickCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: ChatScreen(
            offlineMode: true,
            geminiService: GeminiMascotService(
              customReceiptExtractor: (bytes, {userHint}) async =>
                  const ReceiptExtractionResult(
                shopName: 'Sinouk Coffee',
                amount: 85,
                category: 'Coffee',
                summary: 'Iced Oat Latte',
              ),
            ),
            onCustomSlipPick: (context) async {
              pickCalled = true;
              return _kTinyPng;
            },
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('quick_chip_slip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(pickCalled, isTrue);
      expect(
        find.textContaining('Sinouk Coffee', skipOffstage: false),
        findsWidgets,
      );
    });
  });

  group('iOS Camera/Photo Permissions & macOS Gemini Image Generation Regressions', () {
    test('ios/Runner/Info.plist declares camera, photo library, photo add, and microphone usage descriptions', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      for (final key in const [
        'NSCameraUsageDescription',
        'NSPhotoLibraryUsageDescription',
        'NSPhotoLibraryAddUsageDescription',
        'NSMicrophoneUsageDescription',
      ]) {
        expect(
          plist,
          contains('<key>$key</key>'),
          reason: 'ios/Runner/Info.plist must declare $key so iOS camera/gallery does not crash',
        );
      }
    });

    test('pubspec overrides camera_avfoundation to 0.11.0+1 to avoid iOS 90-degree front camera rotation bug (#196204)', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final lockfile = File('pubspec.lock').readAsStringSync();
      expect(pubspec, contains('camera_avfoundation: 0.11.0+1'));
      expect(
        lockfile,
        contains('name: camera_avfoundation\n'),
      );
      final blockStart = lockfile.indexOf('name: camera_avfoundation');
      final blockSnippet = lockfile.substring(blockStart, blockStart + 220);
      expect(blockSnippet, contains('version: "0.11.0+1"'));
    });

    test('DeckGeminiMascotService default image timeout accommodates gemini-nano-banana-2.1 latency', () {
      const service = DeckGeminiMascotService();
      expect(
        service.timeout,
        greaterThanOrEqualTo(const Duration(seconds: 45)),
        reason:
            'gemini-nano-banana-2.1 takes ~25-35s; an 8s timeout causes macOS to always return fallback_sinouk_slip.png',
      );
    });

    test('detectImageMimeType identifies PNG, JPEG, WebP, GIF, and HEIC magic bytes', () {
      expect(detectImageMimeType(_kTinyPng), 'image/png');
      expect(
        detectImageMimeType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])),
        'image/jpeg',
      );
      expect(
        detectImageMimeType(Uint8List.fromList([
          0x52, 0x49, 0x46, 0x46, // RIFF
          0x24, 0x00, 0x00, 0x00,
          0x57, 0x45, 0x42, 0x50, // WEBP
        ])),
        'image/webp',
      );
      expect(
        detectImageMimeType(Uint8List.fromList([
          0x47, 0x49, 0x46, 0x38, 0x39, 0x61, // GIF89a
        ])),
        'image/gif',
      );
      expect(
        detectImageMimeType(Uint8List.fromList([
          0x00, 0x00, 0x00, 0x18,
          0x66, 0x74, 0x79, 0x70, // ftyp
          0x68, 0x65, 0x69, 0x63, // heic
        ])),
        'image/heic',
      );
      expect(
        detectImageMimeType(Uint8List.fromList([0x01, 0x02, 0x03])),
        'image/jpeg',
      );
    });
  });

  group('Google Search Grounding for live up-to-date answers', () {
    test('buildChatGroundingTools includes googleSearch tool when enabled and returns null when disabled', () {
      final enabledTools = buildChatGroundingTools(enableGoogleSearch: true);
      expect(enabledTools, isNotNull);
      expect(enabledTools!.length, 1);
      expect(enabledTools.first.toJson(), containsPair('googleSearch', isA<Map<String, Object?>>()));

      expect(buildChatGroundingTools(enableGoogleSearch: false), isNull);
    });

    test('ChatScreen enables Google Search grounding by default with >= 30s timeout', () {
      const screen = ChatScreen();
      expect(screen.enableGoogleSearchGrounding, isTrue);
      expect(
        screen.llmTimeout,
        greaterThanOrEqualTo(const Duration(seconds: 30)),
      );
    });

    test('extractGroundingSources extracts and deduplicates web grounding chunks', () {
      final chunks = <fbai.GroundingChunk>[
        fbai.GroundingChunk(
          web: fbai.WebGroundingChunk(
            uri: 'https://example.com/rates',
            title: 'XE Currency',
            domain: 'xe.com',
          ),
        ),
        fbai.GroundingChunk(
          web: fbai.WebGroundingChunk(
            uri: 'https://example.com/rates',
            title: 'Duplicate URL',
          ),
        ),
        fbai.GroundingChunk(
          web: fbai.WebGroundingChunk(
            uri: 'https://flutter.dev/docs',
            domain: 'flutter.dev',
          ),
        ),
      ];

      final sources = extractGroundingSources(chunks);
      expect(sources.length, 2);
      expect(sources[0].title, 'XE Currency');
      expect(sources[0].uri, 'https://example.com/rates');
      expect(sources[1].title, 'flutter.dev');
      expect(sources[1].uri, 'https://flutter.dev/docs');
    });

    test('extractSearchSuggestions parses searchEntryPoint HTML chips and falls back to webSearchQueries', () {
      final fromHtml = extractSearchSuggestions(
        renderedContent:
            '<div class="container"><a class="chip" href="https://vertexaisearch.cloud.google.com/r?a=1&amp;b=2">USD to THB rate</a></div>',
        webSearchQueries: const ['fallback query'],
      );
      expect(fromHtml.length, 1);
      expect(fromHtml.first.title, 'USD to THB rate');
      expect(fromHtml.first.uri, 'https://vertexaisearch.cloud.google.com/r?a=1&b=2');

      final fromQueries = extractSearchSuggestions(
        webSearchQueries: const ['Flutter latest release', 'Flutter latest release'],
      );
      expect(fromQueries.length, 1);
      expect(fromQueries.first.title, 'Flutter latest release');
      expect(fromQueries.first.uri, contains('google.com/search'));
    });

    testWidgets('MessageBubble renders Google Search grounding badge, search suggestions, and source chips', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MessageBubble(
              text: '1 USD is approximately 34.03 THB today.',
              isUser: false,
              searchSuggestions: [
                GroundingSource(
                  title: 'USD to THB today',
                  uri: 'https://www.google.com/search?q=USD+to+THB+today',
                ),
              ],
              groundingSources: [
                GroundingSource(
                  title: 'xe.com',
                  uri: 'https://xe.com',
                ),
                GroundingSource(
                  title: 'reuters.com',
                  uri: 'https://reuters.com',
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Grounded with Google Search'), findsOneWidget);
      expect(find.text('USD to THB today'), findsOneWidget);
      expect(find.text('xe.com'), findsOneWidget);
      expect(find.text('reuters.com'), findsOneWidget);
    });
  });
}
