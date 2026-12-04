import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';
import 'package:image_picker/image_picker.dart';

import '../../catalog.dart';
import '../../main.dart';
import '../../services/gemini_service.dart';
import '../../three_d/headphones/product_3d_preview_card.dart';
import '../../three_d/holo_lanyard/holo_reward_lanyard_card.dart';
import '../../three_d/island/island_scene.dart';
import '../../three_d/island/savings_banner.dart';
import '../../three_d/island/scene_app.dart';
import '../../widgets/charts/cashflow_sankey_chart.dart';
import '../../widgets/charts/expense_burn_rate_chart.dart';
import '../../widgets/charts/stock_portfolio_chart.dart';
import '../deck_config.dart';
import '../deck_theme.dart';
import '../services/deck_gemini_service.dart';
import '../widgets/deck_guards.dart';
import '../widgets/devfest_motifs.dart';

const String _kSlide11Notes =
    'Start on Text Check-In (10 sec) to show AI doesn\'t force widgets '
    'unnecessarily. Then tap Cashflow Sankey (tap Savings), scrub the '
    'Burn-Rate spline, and tap GOOG/AAPL on the Donut.';

const String _kSlide12Notes =
    'Shout out Sinouk Coffee for the Vientiane crowd! Focus purely on Gemini '
    'Multimodal Image here: click Sample Selfie (or Finder Photo on macOS) '
    'and hit GENERATE MASCOT SLIP to watch gemini-nano-banana-2.1 blend your '
    'custom e-slip.';

const String _kSlide13Notes =
    'Now let\'s push Flutter\'s 2D engine + fragment shaders! Flame Verlet '
    'spring physics makes this reward lanyard physically swing inside chat, '
    'paired with our custom holo_foil.glsl thin-film shader flipping rainbow '
    '-> gold on claim!';

const String _kSlide14Notes =
    'Zero WebGL iframe, zero pre-rendered video — this is native Metal/Vulkan '
    '3D rendering inside Flutter\'s Impeller GPU pipeline! Drag to orbit 360° '
    'right inside the A2UI card.';

const String _kSlide15Notes =
    'Click Expand Fullscreen so the island fills the projector! Flip Normal -> '
    'Ultra -> Super -> Realistic live so the crowd gasps, then drag Phuket '
    'Trip past 75% for golden sunset + Sky Bomb & ฿X 3D Fireworks! Pause 2 '
    'seconds for applause.';

const String _kSlide16Notes =
    'Quick 60-second proof: every widget we just interacted with lives inside '
    'ONE conversational A2UI app! Tap any prompt chip on the left or type '
    'freely to show Gemini selecting the right widget.';

// ─── Slide 11: Text & Interactive Charts ─────────────────────────────────────

class TextAndChartsSlide extends FlutterDeckSlideWidget {
  const TextAndChartsSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-11',
            title: 'Text & Interactive Charts',
            speakerNotes: _kSlide11Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => const _TextAndChartsBody(),
    );
  }
}

enum _ChartsStageTab { text, sankey, burn, donut }

class _TextAndChartsBody extends StatefulWidget {
  const _TextAndChartsBody();

  @override
  State<_TextAndChartsBody> createState() => _TextAndChartsBodyState();
}

class _TextAndChartsBodyState extends State<_TextAndChartsBody> {
  _ChartsStageTab _activeTab = _ChartsStageTab.text;

  static const List<CashflowFlow> _sankeyFlows = <CashflowFlow>[
    CashflowFlow(label: 'Savings', amount: 12000, color: Color(0xFF059669)),
    CashflowFlow(label: 'Housing', amount: 8500, color: Color(0xFF1D4ED8)),
    CashflowFlow(
      label: 'Food & Coffee',
      amount: 5500,
      color: Color(0xFFD97706),
    ),
    CashflowFlow(label: 'Invest', amount: 4000, color: Color(0xFF7C3AED)),
  ];

  static const List<PortfolioSlice> _portfolioSlices = <PortfolioSlice>[
    PortfolioSlice(
      name: 'Alphabet Inc.',
      ticker: 'GOOG',
      value: 58000,
      changePercent: 4.82,
      color: DevFestColors.blue,
    ),
    PortfolioSlice(
      name: 'Apple Inc.',
      ticker: 'AAPL',
      value: 42000,
      changePercent: 2.14,
      color: Color(0xFF059669),
    ),
  ];

  Widget _buildTabChip({
    required Key key,
    required String label,
    required _ChartsStageTab tab,
  }) {
    final active = _activeTab == tab;
    return GestureDetector(
      key: key,
      onTap: () => setState(() => _activeTab = tab),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? DevFestColors.halftoneBlue
                : DevFestColors.stageCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? DevFestColors.halftoneBlue
                  : DevFestColors.stageBorder,
            ),
          ),
          child: Text(
            label,
            style: devFestMonoStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? DevFestColors.stageBg : const Color(0xFF94A3B8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_activeTab) {
      case _ChartsStageTab.text:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      color: DevFestColors.blue,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(4),
                      ),
                    ),
                    child: Text(
                      'Hi! How am I doing financially today?',
                      style: devFestDisplayStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161F30),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                      bottomLeft: Radius.circular(4),
                    ),
                    border: Border.all(color: const Color(0xFF2A3852)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'LEVEL 0 · CONVERSATIONAL TEXT (NO FORCED WIDGET)',
                        style: devFestMonoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: DevFestColors.halftoneGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You\'re having a super solid week, Bank! You have ฿330 left for dinner tonight, your monthly spend is right on track at ฿12,000 / ฿15,000, and your Phuket Trip fund just hit 60%. Want to inspect any category visually?',
                        style: devFestDisplayStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFF8FAFC),
                          height: 1.55,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      case _ChartsStageTab.sankey:
        return SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const CashflowSankeyChart(
              totalIncome: 30000,
              flows: _sankeyFlows,
            ),
          ),
        );
      case _ChartsStageTab.burn:
        return SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const ExpenseBurnRateChart(
              initialProgress: 0.65,
              initialDaysLeft: 10,
              monthlyBudget: 15000,
            ),
          ),
        );
      case _ChartsStageTab.donut:
        return SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const PortfolioAllocationDonut(slices: _portfolioSlices),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StockSparkCard(
                        ticker: 'GOOG',
                        name: 'Alphabet',
                        valueLabel: '฿58,000',
                        changeLabel: '+4.82%',
                        points: const [100, 101.4, 100.8, 102.6, 103.5, 104.8],
                        isPositive: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StockSparkCard(
                        ticker: 'AAPL',
                        name: 'Apple Inc.',
                        valueLabel: '฿42,000',
                        changeLabel: '+2.14%',
                        points: const [100, 99.6, 100.5, 101.1, 101.7, 102.1],
                        isPositive: true,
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

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    return DevFestSlideCanvas(
      slideNumber: 11,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: DevFestLocationLockup(
              braceColor: DevFestColors.halftoneBlue,
              scale: 0.74,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 37,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Text & Charts',
                              style: devFestDisplayStyle(
                                fontSize: 40,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 24),
                            const DevFestBulletList(
                              fontSize: 21,
                              spacing: 16,
                              items: <({String text, Color dotColor})>[
                                (
                                  text: 'Plain Text',
                                  dotColor: DevFestColors.halftoneBlue,
                                ),
                                (
                                  text: 'Cashflow Sankey',
                                  dotColor: DevFestColors.halftoneGreen,
                                ),
                                (
                                  text: 'Burn-Rate Scrub',
                                  dotColor: DevFestColors.halftoneYellow,
                                ),
                                (
                                  text: 'Stock Donut',
                                  dotColor: DevFestColors.blue,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          DevFestPill(
                            label: 'A2UI v1.0',
                            backgroundColor: DevFestColors.pastelBlue,
                          ),
                          DevFestPill(
                            label: 'CustomPainter',
                            backgroundColor: DevFestColors.pastelGreen,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 63,
                  child: DemoStageFrame(
                    tabLabel: 'LIVE WIDGETS · CHARTS',
                    tabColor: DevFestColors.pastelBlue,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                          decoration: const BoxDecoration(
                            color: Color(0xFF11161E),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFF21262D)),
                            ),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildTabChip(
                                key: const Key('slide_11_tab_text'),
                                label: '💬 Text',
                                tab: _ChartsStageTab.text,
                              ),
                              _buildTabChip(
                                key: const Key('slide_11_tab_sankey'),
                                label: '🌊 Sankey',
                                tab: _ChartsStageTab.sankey,
                              ),
                              _buildTabChip(
                                key: const Key('slide_11_tab_burn'),
                                label: '📈 Burn-Rate',
                                tab: _ChartsStageTab.burn,
                              ),
                              _buildTabChip(
                                key: const Key('slide_11_tab_donut'),
                                label: '🍩 Donut',
                                tab: _ChartsStageTab.donut,
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: _buildTabContent(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockSparkCard extends StatelessWidget {
  const _StockSparkCard({
    required this.ticker,
    required this.name,
    required this.valueLabel,
    required this.changeLabel,
    required this.points,
    required this.isPositive,
  });

  final String ticker;
  final String name;
  final String valueLabel;
  final String changeLabel;
  final List<double> points;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: kBankSurfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBankBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$ticker · $name',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: kBankNavy,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$valueLabel ($changeLabel)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: isPositive ? kBankEmerald : const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ),
          StockSparkline(
            points: points,
            isPositive: isPositive,
            width: 60,
            height: 28,
          ),
        ],
      ),
    );
  }
}

// ─── Slide 12: AI Image Gen (Sinouk Coffee Vision + Mascot) ──────────────────

/// Persistent surface ID shared between Slide 12 (`AiImageGenSlide`) and
/// Slide 16 (`OneAppChatSlide`) so Gemini image generation continues in the
/// background as the speaker moves across slides and displays the finished
/// slip image both upon returning to Slide 12 and in Slide 16's bottom-left.
const String kSlide12MascotSlipSurfaceId = 'deck_slide_12_sinouk_slip';

final ValueNotifier<String?> _slide12SelfieNote = ValueNotifier<String?>(null);

/// Returns the shared persistent [MascotSlipSessionState] for Slide 12.
MascotSlipSessionState slide12MascotSession() {
  return MascotSlipSessionState.forSurface(
    keyId: kSlide12MascotSlipSurfaceId,
    initialShopName: 'Sinouk Coffee',
    initialAmount: 85,
    initialCategory: 'Coffee',
    initialMascotIndex: 0,
  );
}

/// Resets Slide 12's persisted session state (used between isolated tests).
void resetSlide12MascotSession() {
  MascotSlipSessionState.clearSurface(kSlide12MascotSlipSurfaceId);
  _slide12SelfieNote.value = null;
}

class AiImageGenSlide extends FlutterDeckSlideWidget {
  const AiImageGenSlide({
    super.key,
    this.geminiService,
    this.sampleSelfieLoader,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-12',
            title: 'AI Image Gen — Sinouk Coffee',
            preloadImages: {
              kFallbackSinoukSlipAsset,
              kSampleStageSelfieAsset,
            },
            speakerNotes: _kSlide12Notes,
          ),
        );

  final GeminiMascotService? geminiService;
  final Future<Uint8List> Function()? sampleSelfieLoader;

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => _AiImageGenBody(
        geminiService: geminiService,
        sampleSelfieLoader: sampleSelfieLoader,
      ),
    );
  }
}

class _AiImageGenBody extends StatefulWidget {
  const _AiImageGenBody({
    this.geminiService,
    this.sampleSelfieLoader,
  });

  final GeminiMascotService? geminiService;
  final Future<Uint8List> Function()? sampleSelfieLoader;

  @override
  State<_AiImageGenBody> createState() => _AiImageGenBodyState();
}

class _AiImageGenBodyState extends State<_AiImageGenBody> {
  Future<void> _loadSampleSelfie() async {
    try {
      final bytes = widget.sampleSelfieLoader != null
          ? await widget.sampleSelfieLoader!()
          : await loadStageSampleSelfieBytes();
      final session = slide12MascotSession();
      session.selfieBytes = bytes;
      session.statusMessage =
          'Selfie attached! Ready to blend with mascot.';
      session.notify();
      _slide12SelfieNote.value = '✓ Sample Selfie attached';
    } catch (e) {
      _slide12SelfieNote.value = 'Could not load sample selfie: $e';
    }
  }

  Future<Uint8List?> _pickFinderPhoto(BuildContext _) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final session = slide12MascotSession();
      session.selfieBytes = bytes;
      session.statusMessage =
          'Selfie attached! Ready to blend with mascot.';
      session.notify();
      _slide12SelfieNote.value = '✓ Picked: ${file.name}';
      return bytes;
    } catch (e) {
      _slide12SelfieNote.value = 'Finder photo error: $e';
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    return DevFestSlideCanvas(
      slideNumber: 12,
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
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 37,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'AI Image Gen',
                              style: devFestDisplayStyle(
                                fontSize: 40,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const DevFestBulletList(
                              fontSize: 21,
                              spacing: 15,
                              items: <({String text, Color dotColor})>[
                                (
                                  text: 'Sinouk Coffee · ฿85',
                                  dotColor: DevFestColors.yellow,
                                ),
                                (
                                  text: 'Receipt Vision OCR',
                                  dotColor: DevFestColors.blue,
                                ),
                                (
                                  text: 'Selfie + Mascot Blend',
                                  dotColor: DevFestColors.green,
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                DevFestButton(
                                  key: const Key('slide_12_sample_selfie_btn'),
                                  label: '📸 Sample Selfie',
                                  backgroundColor: DevFestColors.pureWhite,
                                  mono: true,
                                  fontSize: 13,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  onPressed: _loadSampleSelfie,
                                ),
                                DevFestButton(
                                  key: const Key('slide_12_finder_photo_btn'),
                                  label: '📁 Finder Photo',
                                  backgroundColor: DevFestColors.pureWhite,
                                  mono: true,
                                  fontSize: 13,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  onPressed: () => _pickFinderPhoto(context),
                                ),
                              ],
                            ),
                            ValueListenableBuilder<String?>(
                              valueListenable: _slide12SelfieNote,
                              builder: (context, note, _) {
                                if (note == null) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    note,
                                    style: devFestMonoStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: DevFestColors.green,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          DevFestPill(
                            label: 'gemini-nano-banana-2.1',
                            backgroundColor: DevFestColors.pastelYellow,
                          ),
                          DevFestPill(
                            label: 'Multimodal Vision',
                            backgroundColor: DevFestColors.pastelBlue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 63,
                  child: DemoStageFrame(
                    tabLabel: 'LIVE WIDGET · MascotSlipCard',
                    tabColor: DevFestColors.pastelYellow,
                    padding: const EdgeInsets.all(14),
                    child: DeckKeyboardGuard(
                      child: Theme(
                        data: ThemeData(
                          useMaterial3: true,
                          brightness: Brightness.light,
                          colorScheme: ColorScheme.fromSeed(
                            seedColor: kBankPrimary,
                            brightness: Brightness.light,
                          ),
                        ),
                        child: SingleChildScrollView(
                          child: MascotSlipCard(
                            surfaceId: kSlide12MascotSlipSurfaceId,
                            initialShopName: 'Sinouk Coffee',
                            initialAmount: 85,
                            initialCategory: 'Coffee',
                            geminiService: widget.geminiService ??
                                const DeckGeminiMascotService(),
                            onCustomSelfiePick: _pickFinderPhoto,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Slide 13: 2D Physics + GLSL Shader (Flame Verlet Holo Lanyard) ──────────

class PhysicsAndShaderSlide extends FlutterDeckSlideWidget {
  const PhysicsAndShaderSlide({super.key})
      : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-13',
            title: '2D Physics + GLSL Shader',
            speakerNotes: _kSlide13Notes,
          ),
        );

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => const _PhysicsAndShaderBody(),
    );
  }
}

class _PhysicsAndShaderBody extends StatefulWidget {
  const _PhysicsAndShaderBody();

  @override
  State<_PhysicsAndShaderBody> createState() => _PhysicsAndShaderBodyState();
}

class _PhysicsAndShaderBodyState extends State<_PhysicsAndShaderBody> {
  final ValueNotifier<TimelineScrollSignal> _scrollFeed =
      ValueNotifier<TimelineScrollSignal>((progress: 0.0, velocity: 0.0));
  final ValueNotifier<int> _claimTrigger = ValueNotifier<int>(0);
  double _flickSign = 1.0;

  @override
  void dispose() {
    _scrollFeed.dispose();
    _claimTrigger.dispose();
    super.dispose();
  }

  void _flickLanyard() {
    _flickSign = -_flickSign;
    _scrollFeed.value = (
      progress: 0.65 * _flickSign,
      velocity: 950.0 * _flickSign,
    );
  }

  void _claimLanyard() {
    _claimTrigger.value++;
  }

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    return DevFestSlideCanvas(
      slideNumber: 13,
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
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 37,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '2D Physics + Shader',
                              style: devFestDisplayStyle(
                                fontSize: 38,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 24),
                            const DevFestBulletList(
                              fontSize: 21,
                              spacing: 16,
                              items: <({String text, Color dotColor})>[
                                (
                                  text: 'Flame Verlet Rope',
                                  dotColor: DevFestColors.blue,
                                ),
                                (
                                  text: 'GLSL Holo Foil',
                                  dotColor: DevFestColors.green,
                                ),
                                (
                                  text: 'Tap → Gold Confetti',
                                  dotColor: DevFestColors.yellow,
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                DevFestButton(
                                  key: const Key('slide_13_flick_btn'),
                                  label: '⚡ Flick',
                                  backgroundColor: DevFestColors.pastelRed,
                                  onPressed: _flickLanyard,
                                ),
                                DevFestButton(
                                  key: const Key('slide_13_claim_btn'),
                                  label: '🏆 Claim',
                                  backgroundColor: DevFestColors.pureWhite,
                                  mono: true,
                                  fontSize: 13,
                                  onPressed: _claimLanyard,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          DevFestPill(
                            label: 'Flame 2D',
                            backgroundColor: DevFestColors.pastelBlue,
                          ),
                          DevFestPill(
                            label: 'holo_foil.glsl',
                            backgroundColor: DevFestColors.pastelYellow,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 63,
                  child: DemoStageFrame(
                    tabLabel: 'LIVE FLAME 2D · HoloRewardLanyardCard',
                    tabColor: DevFestColors.pastelRed,
                    padding: const EdgeInsets.all(16),
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: (notification) {
                        final delta = notification.scrollDelta ?? 0.0;
                        if (delta.abs() > 0.2) {
                          final maxExtent =
                              notification.metrics.maxScrollExtent > 0
                                  ? notification.metrics.maxScrollExtent
                                  : 1.0;
                          final progress =
                              ((notification.metrics.pixels / maxExtent) * 2 -
                                      1)
                                  .clamp(-1.0, 1.0);
                          _scrollFeed.value = (
                            progress: progress,
                            velocity: (delta * 38).clamp(-2200.0, 2200.0),
                          );
                        }
                        return false;
                      },
                      child: SingleChildScrollView(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: HoloRewardLanyardCard(
                            rewardAmount: 2000,
                            title: 'SAVINGS BONUS',
                            promoCode: 'SAVE2000',
                            height: 360,
                            scrollFeed: _scrollFeed,
                            claimTrigger: _claimTrigger,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Slide 14: Real-Time 3D Product Showcase ─────────────────────────────────

class RealTime3dSlide extends FlutterDeckSlideWidget {
  const RealTime3dSlide({
    super.key,
    this.gpuChildOverride,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-14',
            title: 'Real-Time 3D Product Showcase',
            speakerNotes: _kSlide14Notes,
          ),
        );

  final WidgetBuilder? gpuChildOverride;

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => _RealTime3dBody(gpuChildOverride: gpuChildOverride),
    );
  }
}

class _RealTime3dBody extends StatefulWidget {
  const _RealTime3dBody({this.gpuChildOverride});

  final WidgetBuilder? gpuChildOverride;

  @override
  State<_RealTime3dBody> createState() => _RealTime3dBodyState();
}

class _RealTime3dBodyState extends State<_RealTime3dBody> {
  bool _authorized = false;

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    return DevFestSlideCanvas(
      slideNumber: 14,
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
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 37,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Real-Time 3D',
                              style: devFestDisplayStyle(
                                fontSize: 40,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 24),
                            const DevFestBulletList(
                              fontSize: 21,
                              spacing: 16,
                              items: <({String text, Color dotColor})>[
                                (
                                  text: 'Nimbus One',
                                  dotColor: DevFestColors.blue,
                                ),
                                (
                                  text: 'PBR + HDR',
                                  dotColor: DevFestColors.halftoneBlue,
                                ),
                                (
                                  text: '360° Native Orbit',
                                  dotColor: DevFestColors.green,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          DevFestPill(
                            label: 'Flutter GPU',
                            backgroundColor: DevFestColors.pastelBlue,
                          ),
                          DevFestPill(
                            label: 'flutter_scene',
                            backgroundColor: DevFestColors.pastelGreen,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 63,
                  child: DemoStageFrame(
                    tabLabel: 'LIVE 3D · Product3DPreviewCard',
                    tabColor: DevFestColors.pastelBlue,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: Product3DPreviewCard.backdropGradient,
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                return ActiveSlideGpuGate(
                                  slideNumber: 14,
                                  builder: widget.gpuChildOverride ??
                                      (_) => Product3DPreviewCard(
                                            productName: 'Nimbus One Studio',
                                            height: constraints.maxHeight,
                                            borderRadius: 16,
                                          ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD10D1117),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Nimbus One Wireless',
                                      style: devFestDisplayStyle(
                                        fontSize: 17,
                                        color: Colors.white,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '฿8,990 · Within Budget',
                                      style: devFestMonoStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: DevFestColors.halftoneGreen,
                                      ),
                                    ),
                                  ],
                                ),
                                DevFestButton(
                                  label: _authorized
                                      ? '✓ AUTHORIZED'
                                      : 'AUTHORIZE PURCHASE',
                                  backgroundColor: _authorized
                                      ? DevFestColors.halftoneGreen
                                      : DevFestColors.pastelGreen,
                                  fontSize: 12.5,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 9,
                                  ),
                                  onPressed: () => setState(
                                    () => _authorized = !_authorized,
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
          ),
        ],
      ),
    );
  }
}

// ─── Slide 15: Realistic 3D Savings Island ───────────────────────────────────

class LivingWorld3dSlide extends FlutterDeckSlideWidget {
  const LivingWorld3dSlide({
    super.key,
    this.gpuChildOverride,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-15',
            title: 'Realistic 3D Savings Island',
            speakerNotes: _kSlide15Notes,
          ),
        );

  final WidgetBuilder? gpuChildOverride;

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => _LivingWorld3dBody(gpuChildOverride: gpuChildOverride),
    );
  }
}

class _LivingWorld3dBody extends StatefulWidget {
  const _LivingWorld3dBody({this.gpuChildOverride});

  final WidgetBuilder? gpuChildOverride;

  @override
  State<_LivingWorld3dBody> createState() => _LivingWorld3dBodyState();
}

class _LivingWorld3dBodyState extends State<_LivingWorld3dBody> {
  bool _expanded = false;
  final GlobalKey _stageKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);

    final stage = DemoStageFrame(
      key: _stageKey,
      tabLabel: 'LIVE 3D WORLD · IslandSceneScreen',
      tabColor: DevFestColors.pastelGreen,
      trailingHeader: DevFestButton(
        key: _expanded
            ? const Key('slide_15_exit_expand_btn')
            : const Key('slide_15_header_expand_btn'),
        label: _expanded ? '↙ Exit Fullscreen' : '⛶ Expand',
        backgroundColor: DevFestColors.pureWhite,
        mono: true,
        fontSize: 11.5,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        onPressed: () => setState(() => _expanded = !_expanded),
      ),
      child: ActiveSlideGpuGate(
        slideNumber: 15,
        builder: widget.gpuChildOverride ??
            (_) => Theme(
                  data: kIslandTheme,
                  child: const IslandSceneScreen(
                    savingsData: SavingsIslandData(
                      goalName: 'PHUKET TRIP',
                      savedAmount: 12000,
                      targetAmount: 20000,
                      message: 'GREAT PACE! 🌴',
                    ),
                    initialQuality: IslandQuality.normal,
                    showBackButton: false,
                  ),
                ),
      ),
    );

    return DevFestSlideCanvas(
      slideNumber: _expanded ? null : 15,
      padding: _expanded ? const EdgeInsets.all(16) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_expanded) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: DevFestLocationLockup(
                braceColor: DevFestColors.green,
                scale: 0.74,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_expanded) ...[
                  Expanded(
                    flex: 37,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '3D Living World',
                                style: devFestDisplayStyle(
                                  fontSize: 40,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 24),
                              const DevFestBulletList(
                                fontSize: 21,
                                spacing: 16,
                                items: <({String text, Color dotColor})>[
                                  (
                                    text: 'Phuket · ฿12k / ฿20k',
                                    dotColor: DevFestColors.green,
                                  ),
                                  (
                                    text: 'CC0 PBR + AgX LUT',
                                    dotColor: DevFestColors.blue,
                                  ),
                                  (
                                    text: '>75% → ฿X Fireworks',
                                    dotColor: DevFestColors.yellow,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              DevFestButton(
                                key: const Key('slide_15_expand_btn'),
                                label: '⛶ Expand Fullscreen',
                                backgroundColor: DevFestColors.pastelGreen,
                                onPressed: () =>
                                    setState(() => _expanded = true),
                              ),
                            ],
                          ),
                        ),
                        const Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            DevFestPill(
                              label: '.fmat Shaders',
                              backgroundColor: DevFestColors.pastelGreen,
                            ),
                            DevFestPill(
                              label: 'InstancedMesh',
                              backgroundColor: DevFestColors.pastelBlue,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 32),
                ],
                Expanded(flex: 63, child: stage),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Slide 16: All Together — One Real A2UI Chat App ─────────────────────────

class OneAppChatSlide extends FlutterDeckSlideWidget {
  const OneAppChatSlide({
    super.key,
    this.gpuChildOverride,
    this.offlineOverride,
  }) : super(
          configuration: const FlutterDeckSlideConfiguration(
            route: '/slide-16',
            title: 'All Together: One Real A2UI App',
            speakerNotes: _kSlide16Notes,
          ),
        );

  final WidgetBuilder? gpuChildOverride;
  final bool? offlineOverride;

  @override
  Widget build(BuildContext context) {
    return FlutterDeckSlide.custom(
      builder: (_) => _OneAppChatBody(
        gpuChildOverride: gpuChildOverride,
        offlineOverride: offlineOverride,
      ),
    );
  }
}

class _OneAppChatBody extends StatefulWidget {
  const _OneAppChatBody({
    this.gpuChildOverride,
    this.offlineOverride,
  });

  final WidgetBuilder? gpuChildOverride;
  final bool? offlineOverride;

  @override
  State<_OneAppChatBody> createState() => _OneAppChatBodyState();
}

class _OneAppChatBodyState extends State<_OneAppChatBody> {
  final ValueNotifier<String?> _promptTrigger = ValueNotifier<String?>(null);
  final ValueNotifier<int> _resetTrigger = ValueNotifier<int>(0);

  static const List<({String label, String prompt})> _stageChips = [
    (
      label: '💬 Morning check-in',
      prompt: 'Hi! How am I doing financially today?',
    ),
    (
      label: '📊 Dinner balance',
      prompt: 'How much dinner balance do I have left?',
    ),
    (
      label: '🌊 Cashflow Sankey',
      prompt: 'Show my monthly salary cashflow',
    ),
    (
      label: '☕ Sinouk Coffee slip',
      prompt: 'I spent 85 Baht at Sinouk Coffee',
    ),
    (
      label: '🏅 Bonus reward',
      prompt: 'Did I unlock a bonus reward?',
    ),
    (
      label: '🎧 3D Headphones',
      prompt: 'Show Nimbus One headphones in 3D',
    ),
    (
      label: '🏝️ Phuket 3D Island',
      prompt: 'Show my Phuket trip on 3D island',
    ),
  ];

  @override
  void dispose() {
    _promptTrigger.dispose();
    _resetTrigger.dispose();
    super.dispose();
  }

  void _firePrompt(String prompt) {
    _promptTrigger.value = null;
    _promptTrigger.value = prompt;
  }

  void _resetChat() {
    _resetTrigger.value++;
  }

  Future<Uint8List?> _pickFinderSlip(BuildContext _) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  void _showSlide12SlipDialog(
    BuildContext context,
    MascotSlipSessionState session,
  ) {
    final bytes = session.generatedImageBytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: DevFestColors.pureWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: DevFestColors.black02, width: 2.5),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${session.shopName} · ฿${session.amount.toStringAsFixed(0)} (${session.category})',
                  style: devFestDisplayStyle(
                    fontSize: 18,
                    color: DevFestColors.black02,
                    letterSpacing: -0.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DevFestButton(
                  label: 'CLOSE',
                  backgroundColor: DevFestColors.pastelBlue,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlide12SlipCornerPreview(
    BuildContext context,
    MascotSlipSessionState session,
  ) {
    final bytes = session.generatedImageBytes;
    if (bytes != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const Key('slide_16_generated_slip_card'),
            onTap: () => _showSlide12SlipDialog(context, session),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: DevFestColors.pureWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DevFestColors.black02, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: DevFestColors.black02,
                    offset: Offset(0, 4),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kBankEmerald, width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        bytes,
                        key: const Key('slide_16_generated_slip_image'),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const DevFestPill(
                          label: '✨ SLIDE 12 SLIP',
                          backgroundColor: DevFestColors.pastelGreen,
                          fontSize: 10.5,
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          session.shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: devFestDisplayStyle(
                            fontSize: 15,
                            color: DevFestColors.black02,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '฿${session.amount.toStringAsFixed(0)} · ${session.category}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: devFestMonoStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: kBankEmerald,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap to enlarge',
                          style: devFestMonoStyle(
                            fontSize: 10.5,
                            color: DevFestColors.inkMuted,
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
      );
    }

    if (session.isGenerating) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          key: const Key('slide_16_generating_slip_card'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: DevFestColors.pastelYellow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DevFestColors.black02, width: 2),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: DevFestColors.black02,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '✨ Gemini painting Slide 12 slip...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: devFestMonoStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DevFestColors.black02,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);
    final muted = devFestMutedInkColor(context);
    final slide12Session = slide12MascotSession();

    return DevFestSlideCanvas(
      slideNumber: 16,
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
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 37,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(top: 10, bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'One App',
                                style: devFestDisplayStyle(
                                  fontSize: 40,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'One Chat · Every Widget',
                                style: devFestMonoStyle(
                                  fontSize: 15,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final chip in _stageChips)
                                    DevFestButton(
                                      label: chip.label,
                                      backgroundColor: DevFestColors.pureWhite,
                                      mono: true,
                                      fontSize: 12.5,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      onPressed: () =>
                                          _firePrompt(chip.prompt),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      ListenableBuilder(
                        listenable: slide12Session,
                        builder: (context, _) =>
                            _buildSlide12SlipCornerPreview(
                              context,
                              slide12Session,
                            ),
                      ),
                      DevFestButton(
                        key: const Key('slide_16_reset_btn'),
                        label: '↺ Reset Chat',
                        backgroundColor: DevFestColors.pastelRed,
                        fontSize: 13,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        onPressed: _resetChat,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 63,
                  child: DemoStageFrame(
                    tabLabel: 'LIVE FULL APP · ChatScreen',
                    tabColor: DevFestColors.halftoneBlue,
                    stageBackgroundColor: const Color(0xFFF4F7FB),
                    trailingHeader: Text(
                      'Keyboard guard active when typing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: devFestMonoStyle(fontSize: 11, color: muted),
                    ),
                    child: ActiveSlideGpuGate(
                      slideNumber: 16,
                      builder: widget.gpuChildOverride ??
                          (_) => DeckKeyboardGuard(
                                child: Theme(
                                  data: ThemeData(
                                    brightness: Brightness.light,
                                    scaffoldBackgroundColor:
                                        const Color(0xFFF4F7FB),
                                    colorScheme: ColorScheme.fromSeed(
                                      seedColor: kBankPrimary,
                                      brightness: Brightness.light,
                                      primary: kBankPrimary,
                                      secondary: kBankEmerald,
                                      surface: Colors.white,
                                    ),
                                    useMaterial3: true,
                                  ),
                                  child: ListenableBuilder(
                                    listenable: DeckStageMode.isOffline,
                                    builder: (context, _) => ChatScreen(
                                      offlineMode: widget.offlineOverride ??
                                          DeckStageMode.offline,
                                      externalPromptTrigger: _promptTrigger,
                                      externalResetTrigger: _resetTrigger,
                                      geminiService:
                                          const DeckGeminiMascotService(),
                                      onCustomSlipPick: _pickFinderSlip,
                                    ),
                                  ),
                                ),
                              ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
