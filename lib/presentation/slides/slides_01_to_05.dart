// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';

import '../../catalog.dart';
import '../deck_config.dart';
import '../deck_theme.dart';
import '../widgets/devfest_motifs.dart';

const String _kSlide01Notes =
    'Welcome GDG DevFest Vientiane! Quick show of hands: who uses Gemini or '
    'ChatGPT every day? Today we start from basic text prompts — and go all '
    'the way to pixels, widgets, shaders, 2D physics, and a real-time 3D '
    'tropical island in Flutter!';

const String _kSlide02Notes =
    'Meet our story for today: A Day in Bank\'s Financial Life. Everyone '
    'already knows how to prompt Gemini or ChatGPT. Let\'s see what happens '
    'when we ask about our real daily finances.';

const String _kSlide03Notes =
    'Show them FIRST what a "Chat Wall of Text" feels like on a phone! Let '
    'them squint at the dense 260-word reply, then tap the folder tab to '
    'preview the live A2UI DailyBalanceCard and tap "-" on the radial gauge.';

const String _kSlide04Notes =
    'Pause on this visual contrast! Left is The Foe: passive UX, high '
    'cognitive load, hard to take action. Right is The Hero: active UX, '
    'dynamic native widgets, instant comprehension. Now let\'s see how we '
    'connect Gemini into our app first, and then build this!';

const String _kSlide05Notes =
    'Dramatic conversational pause! Ask the room: "Okay, easy — so we just '
    'add UI into the chat, right? ...How?" Then advance to Step 1: connecting '
    'Gemini safely with Firebase AI Logic.';

/// Slide 1 — Official DevFest 2026 Title Template.
class TitleSlide extends FlutterDeckSlideWidget {
  const TitleSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-01',
            title: kTalkTitle,
            initial: true,
            preloadImages: {'assets/slides/slide_01_hero.png'},
            speakerNotes: _kSlide01Notes,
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 50,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          DevFestLocationLockup(
                            braceColor: DevFestColors.halftoneYellow,
                          ),
                          DevFestMonolineArrow(),
                          DevFestMonolineGlobe(),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const DevFestPill(
                            label: kEventYear,
                            backgroundColor: DevFestColors.pastelBlue,
                            fontSize: 16,
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'From Text to\nPixels & Widgets',
                            style: devFestDisplayStyle(
                              fontSize: 48,
                              color: ink,
                              height: 1.07,
                              letterSpacing: -1.3,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            kTalkSubtitle,
                            style: devFestMonoStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.only(top: 16),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: border, width: 2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    kSpeakerName,
                                    style: devFestDisplayStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    kSpeakerRole,
                                    style: devFestMonoStyle(
                                      fontSize: 14,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const DevFestThreeDots(
                              colors: <Color>[
                                DevFestColors.blue,
                                DevFestColors.red,
                                DevFestColors.yellow,
                                DevFestColors.green,
                              ],
                              dotSize: 18,
                              spacing: 8,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 36),
              Expanded(
                flex: 50,
                child: DevFestNotchedCard(
                  backgroundColor: DevFestColors.pureWhite,
                  borderColor: DevFestColors.black02,
                  showGdgNotch: true,
                  child: Image.asset(
                    'assets/slides/slide_01_hero.png',
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slide 2 — Clean centered editorial prompt slide (no image, no bottom pills).
class MorningPromptSlide extends FlutterDeckSlideWidget {
  const MorningPromptSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-02',
            title: 'Everything Starts with a Prompt',
            speakerNotes: _kSlide02Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);
        final muted = devFestMutedInkColor(context);

        return DevFestSlideCanvas(
          slideNumber: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DevFestLocationLockup(
                braceColor: DevFestColors.halftoneBlue,
                scale: 0.74,
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const DevFestThreeDots(
                          dotSize: 20,
                          spacing: 18,
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'Everything Starts with a Prompt',
                          textAlign: TextAlign.center,
                          style: devFestDisplayStyle(
                            fontSize: 54,
                            color: ink,
                            height: 1.08,
                            letterSpacing: -1.4,
                          ),
                        ),
                        const SizedBox(height: 28),
                        DevFestNotchedCard(
                          borderWidth: 2.5,
                          borderRadius: 28,
                          hardShadow: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 28,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'USER → GEMINI',
                                    style: devFestMonoStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: muted,
                                    ),
                                  ),
                                  const DevFestPill(
                                    label: 'PLAIN TEXT PROMPT',
                                    backgroundColor: DevFestColors.pastelBlue,
                                    fontSize: 11,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '“How much daily balance do I have left for dinner?”',
                                style: devFestDisplayStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: DevFestColors.blue,
                                  height: 1.24,
                                  letterSpacing: -0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Slide 3 — The "Wall of Text" problem with clickable folder-tab toggle to
/// live [DailyBalanceCard].
class WallOfTextSlide extends FlutterDeckSlideWidget {
  const WallOfTextSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-03',
            title: 'The Chat Wall of Text Problem',
            speakerNotes: _kSlide03Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => const _WallOfTextBody(),
    );
  }
}

class _WallOfTextBody extends StatefulWidget {
  const _WallOfTextBody();

  @override
  State<_WallOfTextBody> createState() => _WallOfTextBodyState();
}

class _WallOfTextBodyState extends State<_WallOfTextBody> {
  bool _showA2ui = false;

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    return DevFestSlideCanvas(
      slideNumber: 3,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 37,
            child: Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'The “Wall of Text”',
                    style: devFestDisplayStyle(fontSize: 40, color: ink),
                  ),
                  const SizedBox(height: 28),
                  const DevFestBulletList(
                    fontSize: 23,
                    spacing: 20,
                    items: <({String text, Color dotColor})>[
                      (text: 'Text fatigue', dotColor: DevFestColors.red),
                      (text: 'Hard to scan', dotColor: DevFestColors.yellow),
                      (text: 'Zero actions', dotColor: DevFestColors.blue),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 32),
          Expanded(
            flex: 63,
            child: DemoStageFrame(
              tabKey: const Key('slide_03_mode_tab'),
              tabLabel: _showA2ui
                  ? 'A2UI v1.0 · LIVE FLUTTER WIDGET'
                  : 'TRADITIONAL CHAT WALL',
              tabColor: _showA2ui
                  ? DevFestColors.pastelGreen
                  : DevFestColors.pastelRed,
              onTabTap: () => setState(() => _showA2ui = !_showA2ui),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: const BoxDecoration(
                        color: DevFestColors.blue,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(4),
                        ),
                      ),
                      child: Text(
                        'How much daily balance do I have left for dinner?',
                        style: devFestDisplayStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: _showA2ui
                        ? Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const SingleChildScrollView(
                              padding: EdgeInsets.all(16),
                              child: DailyBalanceCard(
                                initialLimit: 500,
                                leftForDinner: 330,
                                expenses: <Map<String, Object?>>[
                                  {'name': '☕ Sinouk Coffee', 'amount': 85},
                                  {'name': '🍛 Lunch Street Food', 'amount': 85},
                                ],
                              ),
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1C2128),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: DevFestColors.stageBorder,
                              ),
                            ),
                            child: SingleChildScrollView(
                              child: Text(
                                'Hello Bank! Based on your personal finance tracking ledger for today, you currently have a configured daily discretionary spending threshold of 500.00 THB. Let me walk you through every transaction recorded since 07:30 AM this morning so you can manually evaluate your remaining dining allowance:\n\n'
                                '• First, at 08:15 AM you spent 85.00 THB at Sinouk Coffee for an Iced Oat Latte categorized under Coffee & Beverages, bringing your cumulative running total to 85.00 THB (17.0% of your daily quota).\n\n'
                                '• Second, at 12:20 PM you purchased Pad Kra Pao & Iced Tea at Street Food Court for 85.00 THB categorized under Lunch, bringing your total expenditure to 170.00 THB, which equals exactly 34.0% of your 500.00 THB daily ceiling.\n\n'
                                '• Subtracting 170.00 THB from 500.00 THB leaves you with 330.00 THB remaining for dinner tonight. If you want to adjust your daily limit downwards to 300.00 THB or 200.00 THB to boost your Phuket Trip savings rate (currently 12,000 THB out of 20,000 THB, or 60%), please type a new message specifying your revised integer threshold and I will recalculate every percentage for you again...',
                                style: devFestDisplayStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFCBD5E1),
                                  height: 1.54,
                                  letterSpacing: 0,
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 4 — The Foe (Wall of Text) vs. The Hero (Interactive Native UI).
class FoeVsHeroSlide extends FlutterDeckSlideWidget {
  const FoeVsHeroSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-04',
            title: 'Wall of Text vs. Interactive Visual UI',
            preloadImages: {'assets/slides/slide_04_foe_vs_hero.png'},
            speakerNotes: _kSlide04Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final ink = devFestInkColor(context);
        final border = devFestBorderColor(context);

        return DevFestSlideCanvas(
          slideNumber: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const DevFestLocationLockup(
                    braceColor: DevFestColors.halftoneYellow,
                    scale: 0.74,
                  ),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Wall of Text ',
                            style: devFestDisplayStyle(
                              fontSize: 32,
                              color: ink,
                            ),
                          ),
                          TextSpan(
                            text: 'vs.',
                            style: devFestDisplayStyle(
                              fontSize: 32,
                              color: DevFestColors.red,
                            ),
                          ),
                          TextSpan(
                            text: ' Interactive Native UI',
                            style: devFestDisplayStyle(
                              fontSize: 32,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: DevFestColors.black02,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: border, width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/slides/slide_04_foe_vs_hero.png',
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: DevFestNotchedCard(
                      backgroundColor: DevFestColors.pastelRed,
                      borderColor: DevFestColors.black02,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'The Foe · Traditional Text AI',
                                  style: devFestDisplayStyle(
                                    fontSize: 19,
                                    color: DevFestColors.black02,
                                    letterSpacing: -0.4,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const DevFestPill(
                                label: 'DENSE TEXT',
                                backgroundColor: DevFestColors.black02,
                                textColor: DevFestColors.pureWhite,
                                borderColor: DevFestColors.black02,
                                fontSize: 11,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              for (final point in const [
                                '• Passive UX',
                                '• High cognitive load',
                                '• Hard to take action',
                              ])
                                Text(
                                  point,
                                  style: devFestMonoStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: DevFestColors.black02,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: DevFestNotchedCard(
                      backgroundColor: DevFestColors.pastelGreen,
                      borderColor: DevFestColors.black02,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'The Hero · Agentic Visual UI',
                                  style: devFestDisplayStyle(
                                    fontSize: 19,
                                    color: DevFestColors.black02,
                                    letterSpacing: -0.4,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const DevFestPill(
                                label: 'INTERACTIVE',
                                backgroundColor: DevFestColors.halftoneYellow,
                                fontSize: 11,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              for (final point in const [
                                '• Active UX',
                                '• Dynamic UI widgets',
                                '• Instant comprehension',
                              ])
                                Text(
                                  point,
                                  style: devFestMonoStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: DevFestColors.black02,
                                  ),
                                ),
                            ],
                          ),
                        ],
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

/// Slide 5 — Official DevFest 2026 Pastel Blue Scalloped Quote Transition.
class JustAddUiQuoteSlide extends FlutterDeckSlideWidget {
  const JustAddUiQuoteSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-05',
            title: 'So… Just Add UI Into the Chat? How?',
            speakerNotes: _kSlide05Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final isDark = devFestIsDark(context);
        final bg =
            isDark ? DevFestColors.darkPastelBlue : DevFestColors.pastelBlue;
        final ink = isDark ? DevFestColors.offWhite : DevFestColors.black02;

        return DevFestSlideCanvas(
          slideNumber: 5,
          backgroundColor: bg,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 70,
                child: FractionallySizedBox(
                  heightFactor: 0.84,
                  child: DevFestScallopedFrame(
                    strokeColor: ink,
                    gap: 26,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const DevFestOutlinedGlyph(
                          glyph: '“',
                          fillColor: DevFestColors.blue,
                          fontSize: 54,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'So… just add UI\ninto the chat?',
                          style: devFestDisplayStyle(
                            fontSize: 50,
                            color: ink,
                            height: 1.12,
                            letterSpacing: -1.3,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const DevFestPill(
                          label: 'How? →',
                          backgroundColor: DevFestColors.pastelYellow,
                          fontSize: 28,
                          useDisplayFont: true,
                          hardShadow: true,
                          padding: EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 36),
              Expanded(
                flex: 30,
                child: FractionallySizedBox(
                  heightFactor: 0.80,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      DevFestLocationLockup(
                        braceColor: DevFestColors.blue,
                        forceDarkInk: !isDark,
                      ),
                      DevFestMonolineStarburst(size: 140, color: ink),
                      const DevFestThreeDots(
                        colors: <Color>[
                          DevFestColors.blue,
                          DevFestColors.blue,
                          DevFestColors.blue,
                        ],
                        dotSize: 36,
                        spacing: 14,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared crisp stroked display/mono glyph matching `-webkit-text-stroke` in
/// the HTML reference (`“`, `//`, `[ ]`, `{ }`, `<>`).
class DevFestOutlinedGlyph extends StatelessWidget {
  const DevFestOutlinedGlyph({
    super.key,
    required this.glyph,
    required this.fillColor,
    this.fontSize = 44,
    this.strokeWidth = 2.6,
  });

  final String glyph;
  final Color fillColor;
  final double fontSize;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final base = devFestMonoStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1.0,
    );
    return Stack(
      children: [
        Text(
          glyph,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..color = DevFestColors.black02,
          ),
        ),
        Text(
          glyph,
          style: base.copyWith(color: fillColor),
        ),
      ],
    );
  }
}
