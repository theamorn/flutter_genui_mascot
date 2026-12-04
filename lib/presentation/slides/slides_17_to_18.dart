// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../three_d/island/island_scene.dart';
import '../../three_d/island/savings_banner.dart';
import '../../three_d/island/scene_app.dart';
import '../deck_config.dart';
import '../deck_theme.dart';
import '../widgets/deck_guards.dart';
import '../widgets/devfest_motifs.dart';

const String _kSlide17Notes =
    'Wrap up the entire 30-minute journey in 3 simple takeaways every beginner '
    'can try tonight: Firebase AI Logic + App Check, A2UI JSON blueprints, and '
    'Flutter\'s limitless rendering power.';

const String _kSlide18Notes =
    'Hit "Encore Fireworks" on your closing thank-you line! Leave this living '
    '60 fps golden-hour Realistic 3D tropical island running on the giant '
    'projector throughout Q&A while attendees scan the QR code.';

/// Slide 17 — Official DevFest 2026 Pastel Pink Scalloped Statement Template.
class ImaginationSummarySlide extends FlutterDeckSlideWidget {
  const ImaginationSummarySlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-17',
            title: 'Up to Your Imagination',
            speakerNotes: _kSlide17Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (context) {
        final isDark = devFestIsDark(context);
        final bg =
            isDark ? DevFestColors.darkPastelPink : DevFestColors.pastelRed;
        final ink = isDark ? DevFestColors.offWhite : DevFestColors.black02;

        return DevFestSlideCanvas(
          slideNumber: 17,
          backgroundColor: bg,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 68,
                child: FractionallySizedBox(
                  heightFactor: 0.88,
                  child: DevFestScallopedFrame(
                    strokeColor: ink,
                    gap: 22,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You Own the Catalog.\nAI Orchestrates the\nExperience.',
                          style: devFestDisplayStyle(
                            fontSize: 44,
                            color: ink,
                            height: 1.08,
                            letterSpacing: -1.2,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            const DevFestPill(label: 'Prompt'),
                            Text(
                              '→',
                              style: devFestDisplayStyle(
                                fontSize: 18,
                                color: ink,
                              ),
                            ),
                            const DevFestPill(
                              label: 'Firebase AI Logic',
                              backgroundColor: DevFestColors.pastelYellow,
                            ),
                            Text(
                              '→',
                              style: devFestDisplayStyle(
                                fontSize: 18,
                                color: ink,
                              ),
                            ),
                            const DevFestPill(
                              label: 'A2UI',
                              backgroundColor: DevFestColors.pastelBlue,
                            ),
                            Text(
                              '→',
                              style: devFestDisplayStyle(
                                fontSize: 18,
                                color: ink,
                              ),
                            ),
                            const DevFestPill(
                              label: 'Text · Widgets · 2D · Shaders · 3D',
                              backgroundColor: DevFestColors.halftoneGreen,
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const _TakeawayPillRow(
                          text:
                              '1. Start simple: Firebase AI Logic + App Check',
                        ),
                        const SizedBox(height: 10),
                        const _TakeawayPillRow(
                          text:
                              '2. Escape text walls safely with A2UI JSON blueprints',
                        ),
                        const SizedBox(height: 10),
                        const _TakeawayPillRow(
                          text:
                              '3. With Flutter, it’s up to your imagination ✨',
                          backgroundColor: DevFestColors.halftoneYellow,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 36),
              Expanded(
                flex: 32,
                child: FractionallySizedBox(
                  heightFactor: 0.84,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      DevFestLocationLockup(
                        braceColor: DevFestColors.red,
                        forceDarkInk: !isDark,
                      ),
                      DevFestMonolineStarburst(size: 150, color: ink),
                      const DevFestThreeDots(
                        colors: <Color>[
                          DevFestColors.red,
                          DevFestColors.red,
                          DevFestColors.red,
                        ],
                        dotSize: 40,
                        spacing: 16,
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

class _TakeawayPillRow extends StatelessWidget {
  const _TakeawayPillRow({
    required this.text,
    this.backgroundColor,
  });

  final String text;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? devFestCardColor(context);
    final fg = backgroundColor != null
        ? DevFestColors.black02
        : devFestInkColor(context);
    final border = backgroundColor != null
        ? DevFestColors.black02
        : devFestBorderColor(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 2),
      ),
      child: Text(
        text,
        style: devFestMonoStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Slide 18 — Fullscreen Live Realistic 3D Island Golden-Hour Q&A Finale + QR.
class ClosingIslandQrSlide extends FlutterDeckSlideWidget {
  const ClosingIslandQrSlide({
    super.key,
    this.gpuChildOverride,
    @visibleForTesting this.fireworksTriggerForTest,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-18',
            title: 'Closing & Q&A — Fullscreen Realistic Island',
            speakerNotes: _kSlide18Notes,
          ),
        );

  final WidgetBuilder? gpuChildOverride;
  final ValueNotifier<int>? fireworksTriggerForTest;

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => _ClosingIslandQrBody(
        gpuChildOverride: gpuChildOverride,
        fireworksTriggerForTest: fireworksTriggerForTest,
      ),
    );
  }
}

class _ClosingIslandQrBody extends StatefulWidget {
  const _ClosingIslandQrBody({
    this.gpuChildOverride,
    this.fireworksTriggerForTest,
  });

  final WidgetBuilder? gpuChildOverride;
  final ValueNotifier<int>? fireworksTriggerForTest;

  @override
  State<_ClosingIslandQrBody> createState() => _ClosingIslandQrBodyState();
}

class _ClosingIslandQrBodyState extends State<_ClosingIslandQrBody> {
  ValueNotifier<int>? _ownedTrigger;
  bool _showQr = true;

  ValueNotifier<int> get _fireworksTrigger =>
      widget.fireworksTriggerForTest ??
      (_ownedTrigger ??= ValueNotifier<int>(0));

  @override
  void dispose() {
    _ownedTrigger?.dispose();
    super.dispose();
  }

  String _shortRepoDisplayUrl() {
    return kDeckRepoUrl
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst('/', '/\n');
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF0C1A2A),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ActiveSlideGpuGate(
            slideNumber: 18,
            builder: widget.gpuChildOverride ??
                (_) => Theme(
                      data: kIslandTheme,
                      child: IslandSceneScreen(
                        savingsData: const SavingsIslandData(
                          goalName: 'PHUKET TRIP',
                          savedAmount: 20000,
                          targetAmount: 20000,
                          message: 'THANK YOU VIENTIANE! 🎆',
                        ),
                        initialQuality: IslandQuality.superUltraRealistic,
                        initialTimeOfDay: 17.4,
                        presentationMode: true,
                        ambientOrbit: true,
                        fireworksTrigger: _fireworksTrigger,
                        showBackButton: false,
                      ),
                    ),
          ),
          Positioned(
            left: 42,
            bottom: 38,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: _showQr ? 524 : 452,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: DevFestColors.offWhite.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: DevFestColors.black02, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 44,
                    offset: Offset(0, 20),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      DevFestLocationLockup(
                        braceColor: DevFestColors.halftoneYellow,
                        scale: 0.62,
                        forceDarkInk: true,
                      ),
                      DevFestPill(
                        label: kEventYear,
                        backgroundColor: DevFestColors.pastelBlue,
                        fontSize: 12,
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Thank You & Q&A!',
                    style: devFestDisplayStyle(
                      fontSize: 28,
                      color: DevFestColors.black02,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    kSpeakerName,
                    style: devFestMonoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DevFestColors.black02,
                      height: 1.35,
                    ),
                  ),
                  Text(
                    kSpeakerRole,
                    style: devFestMonoStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF333333),
                      height: 1.35,
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _showQr
                        ? Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: 476,
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: DevFestColors.pureWhite,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: DevFestColors.black02,
                                      width: 2,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      QrImageView(
                                        data: kDeckRepoUrl,
                                        semanticsLabel: kDeckRepoUrl,
                                        size: 216,
                                        padding: EdgeInsets.zero,
                                        eyeStyle: const QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: DevFestColors.black02,
                                        ),
                                        dataModuleStyle:
                                            const QrDataModuleStyle(
                                          dataModuleShape:
                                              QrDataModuleShape.square,
                                          color: DevFestColors.black02,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Scan for Repo & Live Demo',
                                              style: devFestDisplayStyle(
                                                fontSize: 17,
                                                color: DevFestColors.black02,
                                                height: 1.2,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              _shortRepoDisplayUrl(),
                                              style: devFestMonoStyle(
                                                fontSize: 11.5,
                                                color: DevFestColors.inkMuted,
                                                height: 1.4,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            const GdgLogoLockup(
                                              compact: true,
                                              forceDarkInk: true,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      DevFestButton(
                        key: const Key('slide_18_toggle_qr_btn'),
                        label: _showQr ? '🙈 Hide QR' : '📱 Show QR',
                        backgroundColor: _showQr
                            ? DevFestColors.pastelBlue
                            : DevFestColors.pastelGreen,
                        fontSize: 13.5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        onPressed: () {
                          setState(() => _showQr = !_showQr);
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DevFestButton(
                          key: const Key('slide_18_encore_fireworks_btn'),
                          label: '🎆 Encore Fireworks (฿20,000)',
                          backgroundColor: DevFestColors.pastelYellow,
                          fontSize: 13.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          expand: true,
                          onPressed: () {
                            _fireworksTrigger.value++;
                          },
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
    );
  }
}
