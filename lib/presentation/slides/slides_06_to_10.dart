// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';

import '../deck_theme.dart';
import '../widgets/devfest_motifs.dart';
import 'slides_01_to_05.dart' show DevFestOutlinedGlyph;

const String _kSlide06Notes =
    'Keep this slide super simple for beginners: A2UI is an open protocol for '
    'AI to "speak UI". Instead of writing raw code or walls of text, Gemini '
    'sends a structured blueprint that maps to your Flutter catalog.';

const String _kSlide07Notes =
    'Show the concrete bridge so beginners get the "aha!" moment: Gemini only '
    'sends 4 lines of JSON naming a component from your catalog. Your Flutter '
    'app matches that name and renders your exact native widget!';

const String _kSlide08Notes =
    'Connect this to real banking & enterprise apps (like KBTG!): security '
    'teams approve A2UI because AI can only instantiate native widgets YOU '
    'reviewed and shipped.';

const String _kSlide09Notes =
    'Now that you know how A2UI works, how do we connect Gemini into our '
    'Flutter app safely? Never hardcode API keys in Dart! Firebase AI Logic + '
    'App Check gives you clean Dart access to Gemini in minutes.';

const String _kSlide10Notes =
    'Gemini supports Text, Image, Audio, and Video out of the box — today '
    'we\'ll highlight Text and Image since those two power our entire demo!';

const String _kFirebaseAiDartSnippet = '''
// 1. Create Gemini model (no API key in client!)
final model = FirebaseAI.googleAI().generativeModel(
  model: 'gemini-4-hydrogen',
);

// 2. Start a multi-turn chat or send a prompt
final chat = model.startChat();
final response = await chat.sendMessage(
  Content.text(
    'How much balance do I have left for dinner?',
  ),
);

print(response.text);''';

const String _kA2uiJsonSnippet = '''
{
  "component": "DailyBalanceWidget",
  "dailyLimit": 500,
  "leftForDinner": 330
}''';

/// Wraps [FlutterDeckCodeHighlight] in a dark `#161B22` bordered DevFest code
/// card with dark [Theme] brightness so `syntax_highlight` always loads its
/// crisp dark-mode syntax palette even when the deck is in Light theme.
class _DevFestCodeCard extends StatelessWidget {
  const _DevFestCodeCard({
    required this.code,
    this.language = 'dart',
    this.fontSize = 15.5,
  });

  final String code;
  final String language;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DevFestColors.stageCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: DevFestColors.black02, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Theme(
          data: ThemeData.dark(useMaterial3: true).copyWith(
            textSelectionTheme: TextSelectionThemeData(
              selectionColor:
                  DevFestColors.halftoneBlue.withValues(alpha: 0.45),
              cursorColor: DevFestColors.halftoneYellow,
              selectionHandleColor: DevFestColors.halftoneBlue,
            ),
          ),
          child: SelectionArea(
            child: FlutterDeckCodeHighlightTheme(
              data: FlutterDeckCodeHighlightThemeData(
                backgroundColor: DevFestColors.stageCard,
                textStyle: devFestMonoStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFE6EDF3),
                  height: 1.65,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: FlutterDeckCodeHighlight(
                  code: code,
                  language: language,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slide 9 — Connect Gemini Into Our App Using Firebase AI Logic.
class FirebaseAiLogicSlide extends FlutterDeckSlideWidget {
  const FirebaseAiLogicSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-09',
            title: 'Connect Gemini Using Firebase AI Logic',
            speakerNotes: _kSlide09Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);

        return DevFestSlideCanvas(
          slideNumber: 9,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: DevFestLocationLockup(
                  braceColor: DevFestColors.halftoneGreen,
                  scale: 0.74,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Connect Gemini Into Our App Using Firebase AI Logic',
                style: devFestDisplayStyle(fontSize: 34, color: ink),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      flex: 36,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _KeywordPastelCard(
                            color: DevFestColors.pastelGreen,
                            title: '🛡️ Zero Client API Keys',
                            subtitle: 'Firebase App Check',
                          ),
                          SizedBox(height: 16),
                          _KeywordPastelCard(
                            color: DevFestColors.pastelBlue,
                            title: '🧠 Gemini Models',
                            subtitle: 'Multimodal SDK',
                          ),
                          SizedBox(height: 16),
                          _KeywordPastelCard(
                            color: DevFestColors.pastelYellow,
                            title: '📱 Cross-Platform',
                            subtitle: 'iOS · Android · macOS · Web',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 32),
                    const Expanded(
                      flex: 64,
                      child: _DevFestCodeCard(
                        code: _kFirebaseAiDartSnippet,
                        language: 'dart',
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _KeywordPastelCard extends StatelessWidget {
  const _KeywordPastelCard({
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return DevFestNotchedCard(
      backgroundColor: color,
      borderColor: DevFestColors.black02,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: devFestDisplayStyle(
              fontSize: 20,
              color: DevFestColors.black02,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: devFestMonoStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DevFestColors.black02,
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 10 — Gemini Modalities 2×2 Grid (Text & Image highlighted, Audio &
/// Video muted/dashed).
class GeminiModalitiesSlide extends FlutterDeckSlideWidget {
  const GeminiModalitiesSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-10',
            title: 'Gemini Modalities: Text, Image, Audio & Video',
            speakerNotes: _kSlide10Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);

        return DevFestSlideCanvas(
          slideNumber: 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: DevFestLocationLockup(
                  braceColor: DevFestColors.blue,
                  scale: 0.74,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'What Gemini Can Do',
                style: devFestDisplayStyle(fontSize: 40, color: ink),
              ),
              const SizedBox(height: 20),
              const Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HighlightedModalityCard(
                              backgroundColor: DevFestColors.pastelBlue,
                              glyph: '//',
                              glyphColor: DevFestColors.blue,
                              title: 'Text',
                              subtitle: 'Chat · Reasoning · JSON',
                            ),
                          ),
                          SizedBox(width: 22),
                          Expanded(
                            child: _HighlightedModalityCard(
                              backgroundColor: DevFestColors.pastelYellow,
                              glyph: '[ ]',
                              glyphColor: DevFestColors.yellow,
                              title: 'Image',
                              subtitle: 'Vision OCR · Art Generation',
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 22),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _MutedModalityCard(
                              emoji: '🎙️',
                              title: 'Audio',
                              subtitle: 'Speech · Live Voice',
                            ),
                          ),
                          SizedBox(width: 22),
                          Expanded(
                            child: _MutedModalityCard(
                              emoji: '🎬',
                              title: 'Video',
                              subtitle: 'Video Understanding',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HighlightedModalityCard extends StatelessWidget {
  const _HighlightedModalityCard({
    required this.backgroundColor,
    required this.glyph,
    required this.glyphColor,
    required this.title,
    required this.subtitle,
  });

  final Color backgroundColor;
  final String glyph;
  final Color glyphColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return DevFestNotchedCard(
      backgroundColor: backgroundColor,
      borderColor: DevFestColors.black02,
      borderWidth: 3,
      hardShadow: true,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const DevFestPill(
                label: '✨ TODAY’S DEMO',
                backgroundColor: DevFestColors.pureWhite,
                textColor: DevFestColors.black02,
                borderColor: DevFestColors.black02,
                fontSize: 12.5,
              ),
              DevFestOutlinedGlyph(
                glyph: glyph,
                fillColor: glyphColor,
                fontSize: 34,
                strokeWidth: 2.2,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: devFestDisplayStyle(
                  fontSize: 34,
                  color: DevFestColors.black02,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: devFestMonoStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: DevFestColors.black02,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MutedModalityCard extends StatelessWidget {
  const _MutedModalityCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
  });

  final String emoji;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.68,
      child: DevFestNotchedCard(
        backgroundColor: DevFestColors.mutedSurface,
        borderColor: DevFestColors.mutedBorder,
        borderWidth: 2,
        dashed: true,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ALSO SUPPORTED',
                  style: devFestMonoStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DevFestColors.mutedSubInk,
                  ),
                ),
                Text(emoji, style: const TextStyle(fontSize: 28)),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: devFestDisplayStyle(
                    fontSize: 32,
                    color: DevFestColors.mutedInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: devFestMonoStyle(
                    fontSize: 15,
                    color: DevFestColors.mutedSubInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Slide 6 — Beyond Text: Introducing A2UI (big 3-panel Kawaii Manga flow +
/// 3 minimal aligned captions).
class IntroducingA2uiSlide extends FlutterDeckSlideWidget {
  const IntroducingA2uiSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-06',
            title: 'Beyond Text: What Is A2UI?',
            preloadImages: {'assets/slides/slide_07_a2ui_flow.png'},
            speakerNotes: _kSlide06Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);
        final muted = devFestMutedInkColor(context);
        final border = devFestBorderColor(context);

        return DevFestSlideCanvas(
          slideNumber: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: DevFestLocationLockup(
                  braceColor: DevFestColors.halftoneYellow,
                  scale: 0.74,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Beyond Text: Introducing A2UI',
                      style: devFestDisplayStyle(fontSize: 38, color: ink),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text.rich(
                    TextSpan(
                      style: devFestMonoStyle(fontSize: 15, color: muted),
                      children: [
                        const TextSpan(text: 'AI sends a '),
                        TextSpan(
                          text: 'data blueprint',
                          style: devFestMonoStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        const TextSpan(text: ', never raw code.'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: DevFestColors.offWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: border, width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/slides/slide_07_a2ui_flow.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(
                    child: Center(
                      child: DevFestPill(
                        label: '1. JSON Blueprint',
                        backgroundColor: DevFestColors.pastelYellow,
                        fontSize: 15,
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: DevFestPill(
                        label: '2. Your UI Catalog',
                        backgroundColor: DevFestColors.pastelGreen,
                        fontSize: 15,
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: DevFestPill(
                        label: '3. Native Flutter UI',
                        backgroundColor: DevFestColors.pastelBlue,
                        fontSize: 15,
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slide 7 — How A2UI Maps JSON to Your Flutter Widgets.
class A2uiCatalogMapSlide extends FlutterDeckSlideWidget {
  const A2uiCatalogMapSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-07',
            title: 'How A2UI Maps JSON to Flutter',
            preloadImages: {'assets/slides/slide_08_catalog_map.png'},
            speakerNotes: _kSlide07Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);
        final muted = devFestMutedInkColor(context);
        final border = devFestBorderColor(context);

        return DevFestSlideCanvas(
          slideNumber: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: DevFestLocationLockup(
                  braceColor: DevFestColors.green,
                  scale: 0.74,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'How A2UI Connects AI to Your Widgets',
                style: devFestDisplayStyle(fontSize: 38, color: ink),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 48,
                      child: Container(
                        decoration: BoxDecoration(
                          color: DevFestColors.offWhite,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: border, width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset(
                            'assets/slides/slide_08_catalog_map.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 32),
                    Expanded(
                      flex: 52,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '1. GEMINI RETURNS CLEAN JSON',
                            style: devFestMonoStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const _DevFestCodeCard(
                            code: _kA2uiJsonSnippet,
                            language: 'json',
                            fontSize: 16,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '↓  matches your catalog  ↓',
                            textAlign: TextAlign.center,
                            style: devFestMonoStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: DevFestColors.green,
                            ),
                          ),
                          const SizedBox(height: 16),
                          DevFestNotchedCard(
                            backgroundColor: DevFestColors.pastelGreen,
                            borderColor: DevFestColors.black02,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 18,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '2. FLUTTER RENDERS YOUR NATIVE WIDGET',
                                  style: devFestMonoStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: DevFestColors.black02,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Theme(
                                  data: Theme.of(context).copyWith(
                                    textSelectionTheme: TextSelectionThemeData(
                                      selectionColor: DevFestColors.blue
                                          .withValues(alpha: 0.35),
                                      cursorColor: DevFestColors.black02,
                                      selectionHandleColor: DevFestColors.blue,
                                    ),
                                  ),
                                  child: SelectionArea(
                                    child: Text(
                                      'DailyBalanceCard(limit: 500, left: 330)',
                                      style: devFestMonoStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: DevFestColors.black02,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slide 8 — Why A2UI Is Safe & Native (3 keyword pastel cards).
class A2uiSafetySlide extends FlutterDeckSlideWidget {
  const A2uiSafetySlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-08',
            title: 'Why A2UI Is Safe & Native',
            speakerNotes: _kSlide08Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);

        return DevFestSlideCanvas(
          slideNumber: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: DevFestLocationLockup(
                  braceColor: DevFestColors.blue,
                  scale: 0.74,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Safe by Design',
                style: devFestDisplayStyle(fontSize: 40, color: ink),
              ),
              const SizedBox(height: 24),
              const Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _SafetyCard(
                        backgroundColor: DevFestColors.pastelBlue,
                        glyph: '{ }',
                        glyphColor: DevFestColors.blue,
                        title: 'No Code Execution',
                        subtitle: 'JSON data only',
                      ),
                    ),
                    SizedBox(width: 24),
                    Expanded(
                      child: _SafetyCard(
                        backgroundColor: DevFestColors.pastelGreen,
                        glyph: '[ ]',
                        glyphColor: DevFestColors.green,
                        title: 'No Iframes',
                        subtitle: '100% Native UI',
                      ),
                    ),
                    SizedBox(width: 24),
                    Expanded(
                      child: _SafetyCard(
                        backgroundColor: DevFestColors.pastelYellow,
                        glyph: '<>',
                        glyphColor: DevFestColors.yellow,
                        title: 'Cross-Platform',
                        subtitle: 'Flutter · Web · Mobile',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard({
    required this.backgroundColor,
    required this.glyph,
    required this.glyphColor,
    required this.title,
    required this.subtitle,
  });

  final Color backgroundColor;
  final String glyph;
  final Color glyphColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return DevFestNotchedCard(
      backgroundColor: backgroundColor,
      borderColor: DevFestColors.black02,
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          DevFestOutlinedGlyph(
            glyph: glyph,
            fillColor: glyphColor,
            fontSize: 48,
            strokeWidth: 3.0,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: devFestDisplayStyle(
                  fontSize: 28,
                  color: DevFestColors.black02,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                style: devFestMonoStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: DevFestColors.black02,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
