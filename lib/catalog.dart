import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import 'pages/selfie_camera_page.dart';
import 'services/gemini_service.dart';
import 'three_d/headphones/product_3d_preview_card.dart';
import 'three_d/holo_lanyard/holo_reward_lanyard_card.dart';
import 'three_d/island/savings_banner.dart';
import 'three_d/island/savings_island_inline_3d.dart';
import 'three_d/island/scene_app.dart';
import 'three_d/shaders/shader_backdrop.dart';
import 'widgets/charts/cashflow_sankey_chart.dart';
import 'widgets/charts/expense_burn_rate_chart.dart';
import 'widgets/charts/stock_portfolio_chart.dart';

// ─── Banking-Grade Design System Constants ──────────────────────────────────
const Color kBankPrimary = Color(0xFF1D4ED8); // Royal Banking Blue
const Color kBankPrimarySoft = Color(0xFFEFF6FF); // Soft Blue Tint
const Color kBankNavy = Color(0xFF0F172A); // Deep Slate Navy
const Color kBankSlate = Color(0xFF64748B); // Muted Label Slate
const Color kBankBorder = Color(0xFFE2E8F0); // Crisp Hairline Border
const Color kBankSurfaceSubtle = Color(0xFFF8FAFC); // Subtle Card Tint
const Color kBankEmerald = Color(0xFF059669); // Verified Emerald Green
const Color kBankEmeraldSoft = Color(0xFFECFDF5); // Verified Emerald Tint

final BoxDecoration hudDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: kBankBorder, width: 1),
  boxShadow: const [
    BoxShadow(
      color: Color(0x0F0F172A),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
  ],
);

const TextStyle hudTitleStyle = TextStyle(
  color: kBankNavy,
  fontWeight: FontWeight.w700,
  fontSize: 17,
  letterSpacing: -0.2,
);

const TextStyle hudSubtitleStyle = TextStyle(
  color: kBankSlate,
  fontWeight: FontWeight.w600,
  fontSize: 12,
  letterSpacing: 0.2,
);

const TextStyle hudValueStyle = TextStyle(
  color: kBankNavy,
  fontWeight: FontWeight.w700,
  fontSize: 16,
);

// ─── 0. MascotSlipCard (Banking-Grade E-Slip + AI Mascot Generator) ─────────

/// Persistent per-surface state so scrolling in ListView.builder or returning
/// from Camera / Gallery / async AI generation never loses or drops cell state.
class MascotSlipSessionState extends ChangeNotifier {
  static final Map<String, MascotSlipSessionState> _sessions = {};

  static MascotSlipSessionState forSurface({
    required String keyId,
    required String initialShopName,
    required double initialAmount,
    required String initialCategory,
    required int initialMascotIndex,
    Uint8List? initialSelfieBytes,
  }) {
    return _sessions.putIfAbsent(
      keyId,
      () => MascotSlipSessionState(
        shopName: initialShopName,
        amount: initialAmount,
        category: initialCategory,
        selectedMascotPath: kMascotAssets[
            initialMascotIndex.clamp(0, kMascotAssets.length - 1)],
        selfieBytes: initialSelfieBytes,
      ),
    );
  }

  static void clearSurface(String keyId) {
    _sessions.remove(keyId);
  }

  MascotSlipSessionState({
    required this.shopName,
    required this.amount,
    required this.category,
    required this.selectedMascotPath,
    this.selfieBytes,
  });

  String shopName;
  double amount;
  String category;
  bool categoryManuallyEdited = false;
  String selectedMascotPath;
  Uint8List? selfieBytes;
  Uint8List? generatedImageBytes;
  bool isGenerating = false;
  bool useV1Prompt = false;
  String? statusMessage;

  void updateFromProps({
    required String newShopName,
    required double newAmount,
    required String newCategory,
  }) {
    bool changed = false;
    if (newShopName.isNotEmpty && newShopName != shopName) {
      shopName = newShopName;
      changed = true;
    }
    if (newAmount > 0 && newAmount != amount) {
      amount = newAmount;
      changed = true;
    }
    if (!categoryManuallyEdited &&
        newCategory.isNotEmpty &&
        newCategory != category) {
      category = newCategory;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void notify() => notifyListeners();
}

class MascotSlipCard extends StatefulWidget {
  final String? surfaceId;
  final String initialShopName;
  final double initialAmount;
  final String initialCategory;
  final int initialMascotIndex;
  final GeminiMascotService geminiService;
  final Uint8List? initialSelfieBytes;
  final Future<Uint8List?> Function(BuildContext context)? onCustomSelfiePick;

  const MascotSlipCard({
    super.key,
    this.surfaceId,
    required this.initialShopName,
    required this.initialAmount,
    required this.initialCategory,
    this.initialMascotIndex = 0,
    this.geminiService = const GeminiMascotService(),
    this.initialSelfieBytes,
    this.onCustomSelfiePick,
  });

  @override
  State<MascotSlipCard> createState() => _MascotSlipCardState();
}

class _MascotSlipCardState extends State<MascotSlipCard>
    with AutomaticKeepAliveClientMixin {
  late MascotSlipSessionState _session;

  String get _shopName => _session.shopName;
  set _shopName(String v) => _session.shopName = v;

  double get _amount => _session.amount;
  set _amount(double v) => _session.amount = v;

  String get _category => _session.category;
  set _category(String v) => _session.category = v;

  String get _selectedMascotPath => _session.selectedMascotPath;
  set _selectedMascotPath(String v) => _session.selectedMascotPath = v;

  Uint8List? get _selfieBytes => _session.selfieBytes;
  set _selfieBytes(Uint8List? v) => _session.selfieBytes = v;

  Uint8List? get _generatedImageBytes => _session.generatedImageBytes;

  bool get _isGenerating => _session.isGenerating;

  bool get _useV1Prompt => _session.useV1Prompt;
  set _useV1Prompt(bool v) => _session.useV1Prompt = v;

  String? get _statusMessage => _session.statusMessage;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initOrBindSession();
  }

  void _initOrBindSession() {
    final normalizedShop = widget.initialShopName.trim().isEmpty
        ? 'Sinouk Coffee'
        : widget.initialShopName.trim();
    final normalizedAmount =
        widget.initialAmount > 0 ? widget.initialAmount : 85.0;
    final normalizedCategory = ReceiptExtractionResult.normalizeCategory(
      widget.initialCategory,
    );

    if (widget.surfaceId != null && widget.surfaceId!.isNotEmpty) {
      _session = MascotSlipSessionState.forSurface(
        keyId: widget.surfaceId!,
        initialShopName: normalizedShop,
        initialAmount: normalizedAmount,
        initialCategory: normalizedCategory,
        initialMascotIndex: widget.initialMascotIndex,
        initialSelfieBytes: widget.initialSelfieBytes,
      );
      _session.updateFromProps(
        newShopName: normalizedShop,
        newAmount: normalizedAmount,
        newCategory: normalizedCategory,
      );
    } else {
      final idx = widget.initialMascotIndex.clamp(0, kMascotAssets.length - 1);
      _session = MascotSlipSessionState(
        shopName: normalizedShop,
        amount: normalizedAmount,
        category: normalizedCategory,
        selectedMascotPath: kMascotAssets[idx],
        selfieBytes: widget.initialSelfieBytes,
      );
    }
    _session.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant MascotSlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final normalizedShop = widget.initialShopName.trim().isEmpty
        ? 'Sinouk Coffee'
        : widget.initialShopName.trim();
    final normalizedAmount =
        widget.initialAmount > 0 ? widget.initialAmount : 85.0;
    final normalizedCategory = ReceiptExtractionResult.normalizeCategory(
      widget.initialCategory,
    );

    if (oldWidget.surfaceId != widget.surfaceId) {
      _session.removeListener(_onSessionChanged);
      _initOrBindSession();
    } else {
      if (oldWidget.initialShopName != widget.initialShopName) {
        _shopName = normalizedShop;
      }
      if (oldWidget.initialAmount != widget.initialAmount) {
        _amount = normalizedAmount;
      }
      if (oldWidget.initialCategory != widget.initialCategory) {
        _category = normalizedCategory;
      }
      if (widget.initialSelfieBytes != null &&
          !identical(oldWidget.initialSelfieBytes, widget.initialSelfieBytes)) {
        _selfieBytes = widget.initialSelfieBytes;
        _session.statusMessage =
            'Selfie attached! Ready to blend with mascot.';
      }
      _session.notify();
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  Future<void> _snapSelfie() async {
    final targetSession = _session;
    final Uint8List? result = widget.onCustomSelfiePick != null
        ? await widget.onCustomSelfiePick!(context)
        : await Navigator.of(context).push<Uint8List>(
            MaterialPageRoute(
              builder: (_) => const SelfieCameraPage(
                preferFrontCamera: true,
                title: 'Snap Selfie for Mascot Slip',
              ),
            ),
          );
    if (result != null) {
      targetSession.selfieBytes = result;
      targetSession.statusMessage =
          'Selfie attached! Ready to blend with mascot.';
      targetSession.notify();
    }
  }

  Future<void> _pickSelfieFromGallery() async {
    final targetSession = _session;
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      targetSession.selfieBytes = bytes;
      targetSession.statusMessage =
          'Photo selected! Ready to generate mascot slip.';
      targetSession.notify();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick photo: $e')),
        );
      }
    }
  }

  Future<void> _generateMascotImage() async {
    final targetSession = _session;
    final service = widget.geminiService;
    targetSession.isGenerating = true;
    targetSession.statusMessage =
        'Calling Firebase AI (${GeminiMascotService.imageModelName})...';
    targetSession.notify();

    try {
      final bytes = await service.generateMascotSlipImage(
        category: targetSession.category,
        shopName: targetSession.shopName,
        mascotAssetPath: targetSession.selectedMascotPath,
        selfieBytes: targetSession.selfieBytes,
        useV1Prompt: targetSession.useV1Prompt,
      );

      if (bytes != null) {
        targetSession.generatedImageBytes = bytes;
        targetSession.statusMessage =
            'AI Mascot generated for ${targetSession.category} at ${targetSession.shopName}!';
      } else {
        targetSession.statusMessage =
            'No image returned from model. Please try again.';
      }
      targetSession.notify();
    } catch (e) {
      targetSession.statusMessage = 'Error generating mascot: $e';
      targetSession.notify();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating mascot: $e')),
        );
      }
    } finally {
      targetSession.isGenerating = false;
      targetSession.notify();
    }
  }

  Future<void> _saveSlipToGallery() async {
    if (_generatedImageBytes == null) return;
    try {
      final fileName =
          'mascot_${_category}_${DateTime.now().millisecondsSinceEpoch}';
      final result = await ImageGallerySaverPlus.saveImage(
        _generatedImageBytes!,
        quality: 100,
        name: fileName,
      );
      if (!mounted) return;
      final ok = result is Map && result['isSuccess'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Mascot slip saved to gallery!'
                : 'Saved to device storage.',
          ),
          backgroundColor: kBankEmerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving slip: $e')),
      );
    }
  }

  void _showFullImageDialog() {
    if (_generatedImageBytes == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('AI Generated Mascot Slip', style: hudTitleStyle),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  _generatedImageBytes!,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'CLOSE',
                  style: TextStyle(
                    color: kBankPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return const Color(0xFFDC2626);
      case 'coffee':
        return const Color(0xFFB45309);
      case 'travel':
        return const Color(0xFF0284C7);
      case 'shopping':
        return const Color(0xFFD97706);
      case 'entertainment':
        return const Color(0xFF7C3AED);
      case 'health':
        return const Color(0xFF059669);
      case 'invest':
        return const Color(0xFF0D9488);
      default:
        return kBankPrimary;
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant_rounded;
      case 'coffee':
        return Icons.local_cafe_rounded;
      case 'travel':
        return Icons.flight_takeoff_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'entertainment':
        return Icons.movie_rounded;
      case 'health':
        return Icons.favorite_rounded;
      case 'invest':
        return Icons.trending_up_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final categoryColor = _getCategoryColor(_category);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: hudDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Top Banking E-Slip Receipt Header with subtle Holo Foil Shimmer ──
          Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        categoryColor.withValues(alpha: 0.08),
                        kBankPrimarySoft.withValues(alpha: 0.6),
                        Colors.white,
                      ],
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: HoloFoilShimmer(opacity: 0.08),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Verified Banking Badge + Category Pill
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: kBankEmeraldSoft,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: kBankEmerald,
                                      size: 14,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      'VERIFIED E-SLIP',
                                      style: TextStyle(
                                        color: kBankEmerald,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _shopName.toUpperCase(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: kBankNavy,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: categoryColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _getCategoryIcon(_category),
                                color: categoryColor,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _category.toUpperCase(),
                                style: TextStyle(
                                  color: categoryColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Amount Summary + Mascot / Generated AI Slip Artwork Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kBankBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x080F172A),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL AMOUNT',
                                  style: TextStyle(
                                    color: kBankSlate,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '฿${_amount.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    color: kBankNavy,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Ref: SLIP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                                  style: const TextStyle(
                                    color: kBankSlate,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Hero Mascot / Generated AI Image Slot
                          GestureDetector(
                            onTap: _generatedImageBytes != null
                                ? _showFullImageDialog
                                : null,
                            child: Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                color: kBankSurfaceSubtle,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _generatedImageBytes != null
                                      ? kBankEmerald
                                      : kBankPrimary.withValues(alpha: 0.35),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (_generatedImageBytes != null
                                            ? kBankEmerald
                                            : kBankPrimary)
                                        .withValues(alpha: 0.14),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (_generatedImageBytes != null)
                                      Image.memory(
                                        _generatedImageBytes!,
                                        key: const Key(
                                          'generated_mascot_image',
                                        ),
                                        fit: BoxFit.cover,
                                      )
                                    else
                                      Image.asset(
                                        _selectedMascotPath,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.pets_rounded,
                                          size: 44,
                                          color: kBankSlate,
                                        ),
                                      ),
                                    if (_generatedImageBytes != null)
                                      const Positioned.fill(
                                        child: HoloFoilShimmer(
                                          opacity: 0.16,
                                          goldMode: true,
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
              ),
            ],
          ),

          // Perforated Receipt Divider
          const _DashedReceiptDivider(),

          // ── Interactive Customization Controls inside GenUI Widget ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. AI GUESSED CATEGORY (TAP TO ADJUST)',
                  style: hudSubtitleStyle,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kExpenseCategories.map((cat) {
                    final selected = _category == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (_) {
                        _category = cat;
                        _session.categoryManuallyEdited = true;
                        _session.notify();
                      },
                      selectedColor: kBankPrimarySoft,
                      backgroundColor: kBankSurfaceSubtle,
                      checkmarkColor: kBankPrimary,
                      side: BorderSide(
                        color: selected ? kBankPrimary : kBankBorder,
                        width: selected ? 1.5 : 1,
                      ),
                      labelStyle: TextStyle(
                        color: selected ? kBankPrimary : kBankNavy,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 12,
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                const Text(
                  '2. PICK YOUR MASCOT CHARACTER',
                  style: hudSubtitleStyle,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 76,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: kMascotAssets.length,
                    itemBuilder: (context, index) {
                      final path = kMascotAssets[index];
                      final isSelected = _selectedMascotPath == path;
                      return GestureDetector(
                        key: Key('mascot_option_$index'),
                        onTap: () {
                          _selectedMascotPath = path;
                          _session.notify();
                        },
                        child: Container(
                          width: 72,
                          height: 72,
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? kBankPrimary : kBankBorder,
                              width: isSelected ? 2.5 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: kBankPrimary.withValues(
                                        alpha: 0.2,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              path,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.face_rounded,
                                color: kBankSlate,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  '3. SNAP A SELFIE TO BLEND WITH YOUR MASCOT',
                  style: hudSubtitleStyle,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (_selfieBytes != null) ...[
                      Stack(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: kBankEmerald,
                                width: 2,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                _selfieBytes!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 6,
                            top: -2,
                            child: GestureDetector(
                              onTap: () {
                                _selfieBytes = null;
                                _session.notify();
                              },
                              child: const CircleAvatar(
                                radius: 10,
                                backgroundColor: Color(0xFFDC2626),
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('snap_selfie_btn'),
                        onPressed: _snapSelfie,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kBankPrimary,
                          backgroundColor: kBankPrimarySoft,
                          side: BorderSide(
                            color: kBankPrimary.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.camera_front_rounded, size: 18),
                        label: Text(
                          _selfieBytes == null ? 'Snap Selfie' : 'Retake',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      key: const Key('gallery_selfie_btn'),
                      onPressed: _pickSelfieFromGallery,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kBankNavy,
                        backgroundColor: kBankSurfaceSubtle,
                        side: const BorderSide(color: kBankBorder),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text(
                        'Gallery',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: const Text('Sticker V1 Mode (Die-Cut Border)'),
                    selected: _useV1Prompt,
                    onSelected: (v) {
                      _useV1Prompt = v;
                      _session.notify();
                    },
                    selectedColor: kBankPrimarySoft,
                    backgroundColor: kBankSurfaceSubtle,
                    checkmarkColor: kBankPrimary,
                    side: BorderSide(
                      color: _useV1Prompt ? kBankPrimary : kBankBorder,
                    ),
                    labelStyle: TextStyle(
                      color: _useV1Prompt ? kBankPrimary : kBankSlate,
                      fontWeight:
                          _useV1Prompt ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 11,
                    ),
                  ),
                ),

                if (_statusMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: kBankPrimarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: kBankPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: const TextStyle(
                              color: kBankPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                if (_isGenerating)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: kBankSurfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kBankBorder),
                    ),
                    alignment: Alignment.center,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: kBankPrimary,
                            strokeWidth: 2.5,
                          ),
                        ),
                        SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Gemini is painting your custom e-slip...',
                            style: TextStyle(
                              color: kBankNavy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          key: const Key('generate_mascot_slip_btn'),
                          onPressed: _generateMascotImage,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kBankPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: Text(
                            _generatedImageBytes == null
                                ? 'GENERATE MASCOT SLIP'
                                : 'REGENERATE MASCOT',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                      if (_generatedImageBytes != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            key: const Key('save_mascot_slip_btn'),
                            onPressed: _saveSlipToGallery,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kBankEmerald,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: const Text(
                              'SAVE',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedReceiptDivider extends StatelessWidget {
  const _DashedReceiptDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dashCount = (constraints.maxWidth / 10).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              dashCount,
              (_) => Container(
                width: 5,
                height: 1.5,
                color: kBankBorder,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── 1. ExpenseProgressLineGraph (powered by ExpenseBurnRateChart) ───────────

const List<Color> _kChartSlicePalette = <Color>[
  kBankPrimary,
  kBankEmerald,
  Color(0xFF7C3AED),
  Color(0xFFD97706),
  Color(0xFF0284C7),
  Color(0xFFDB2777),
];

Color _parseColorHex(String? hex, Color fallback) {
  if (hex == null || hex.trim().isEmpty) return fallback;
  final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
  final parsed = int.tryParse(cleaned, radix: 16);
  if (parsed == null) return fallback;
  if (cleaned.length <= 6) return Color(0xFF000000 | parsed);
  return Color(parsed);
}

List<double> _sparklinePointsForStock(
  Map<Object?, Object?> stock, {
  required bool isPositive,
  required double magnitude,
  required int seed,
}) {
  final rawHistory = stock['history'];
  if (rawHistory is List && rawHistory.length >= 2) {
    final parsed = rawHistory
        .whereType<num>()
        .map((n) => n.toDouble())
        .toList(growable: false);
    if (parsed.length >= 2) return parsed;
  }
  final delta = magnitude.clamp(0.4, 8.0);
  final sign = isPositive ? 1.0 : -1.0;
  final base = 100.0;
  return List<double>.generate(8, (i) {
    final t = i / 7.0;
    final wobble = (((i * 3 + seed * 5) % 5) - 2) * 0.28;
    return base + sign * delta * t * 1.4 + wobble;
  });
}

// ─── 2. DailyBalanceWidget (with live Water ShaderBackdrop reacting to budget)

class DailyBalanceCard extends StatefulWidget {
  final double initialLimit;
  final double leftForDinner;
  final List<Object?> expenses;
  const DailyBalanceCard({
    super.key,
    required this.initialLimit,
    required this.leftForDinner,
    required this.expenses,
  });

  @override
  State<DailyBalanceCard> createState() => _DailyBalanceCardState();
}

class _DailyBalanceCardState extends State<DailyBalanceCard> {
  late double _dailyLimit;
  double get _totalSpent {
    var sum = 0.0;
    for (final exp in widget.expenses) {
      if (exp is Map) {
        sum += (exp['amount'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return sum > 0
        ? sum
        : (widget.initialLimit - widget.leftForDinner).clamp(0.0, 99999.0);
  }

  double get _spendRatio =>
      _dailyLimit <= 0 ? 1.0 : (_totalSpent / _dailyLimit).clamp(0.0, 1.25);

  String get _budgetStatusLabel {
    final r = _spendRatio;
    if (r < 0.45) return 'ON BUDGET';
    if (r < 0.80) return 'WATCH PACE';
    return 'NEAR LIMIT';
  }

  Color get _budgetAccentColor {
    final r = _spendRatio;
    if (r < 0.45) return const Color(0xFF34D399);
    if (r < 0.80) return const Color(0xFFFBBF24);
    return const Color(0xFFF87171);
  }

  double get _remainingBudget => (_dailyLimit - _totalSpent).clamp(0.0, 99999.0);

  @override
  void initState() {
    super.initState();
    _dailyLimit = widget.initialLimit;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _budgetAccentColor;
    final clampedProgress = _spendRatio.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sleek Fintech Radial Daily Quota Gauge Hero (no water waves!)
        Container(
          key: const Key('daily_balance_gauge_banner'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF172554)],
            ),
            border: Border.all(
              color: accent.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: clampedProgress),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedRatio, _) {
                    return CustomPaint(
                      painter: _DailyQuotaGaugePainter(
                        progress: animatedRatio,
                        accentColor: accent,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(animatedRatio * 100).round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                              ),
                            ),
                            const Text(
                              'USED',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        _budgetStatusLabel,
                        style: TextStyle(
                          color: accent,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Daily HUD Check-in',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Spent ฿${_totalSpent.toStringAsFixed(0)} of ฿${_dailyLimit.toStringAsFixed(0)} limit',
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: kBankSurfaceSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kBankBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Daily Spending Limit',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: hudSubtitleStyle,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  _StepperButton(
                    key: const Key('daily_limit_minus_btn'),
                    icon: Icons.remove_circle_outline_rounded,
                    color: kBankSlate,
                    onTap: () {
                      setState(() {
                        _dailyLimit = (_dailyLimit - 50).clamp(50, 5000);
                      });
                    },
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '฿${_dailyLimit.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: kBankPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StepperButton(
                    key: const Key('daily_limit_plus_btn'),
                    icon: Icons.add_circle_outline_rounded,
                    color: kBankPrimary,
                    onTap: () {
                      setState(() {
                        _dailyLimit = (_dailyLimit + 50).clamp(50, 5000);
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text("Today's Transactions", style: hudSubtitleStyle),
        const SizedBox(height: 10),
        ...widget.expenses.map((exp) {
          if (exp is! Map) return const SizedBox.shrink();
          final name = exp['name']?.toString() ?? '';
          final amount = (exp['amount'] as num?)?.toDouble() ?? 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: kBankPrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      name,
                      style: const TextStyle(
                        color: kBankNavy,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                Text('฿${amount.toStringAsFixed(0)}', style: hudValueStyle),
              ],
            ),
          );
        }),
        const Divider(color: kBankBorder, height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'REMAINING FOR DINNER',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: kBankSlate,
                fontSize: 12,
                letterSpacing: 0.4,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: kBankEmeraldSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '฿${_remainingBudget.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: kBankEmerald,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DailyQuotaGaugePainter extends CustomPainter {
  const _DailyQuotaGaugePainter({
    required this.progress,
    required this.accentColor,
  });

  final double progress;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 7;
    const startAngle = math.pi * 0.78;
    const totalSweep = math.pi * 1.44;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = const Color(0x2E94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    final sweep = totalSweep * progress.clamp(0.0, 1.0);
    if (sweep > 0.01) {
      final glowPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawArc(rect, startAngle, sweep, false, glowPaint);

      final arcPaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweep, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(_DailyQuotaGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accentColor != accentColor;
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _StepperButton({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(icon, color: color, size: 26),
    );
  }
}

// ─── 6. SavingsIsland3DPreviewCard ────────────────────────────────────────────

class SavingsIsland3DPreviewCard extends StatefulWidget {
  const SavingsIsland3DPreviewCard({super.key, required this.data});

  final SavingsIslandData data;

  @override
  State<SavingsIsland3DPreviewCard> createState() =>
      _SavingsIsland3DPreviewCardState();
}

class _SavingsIsland3DPreviewCardState
    extends State<SavingsIsland3DPreviewCard> {
  late SavingsIslandData _currentData;
  int _celebrationNonce = 0;

  @override
  void initState() {
    super.initState();
    _currentData = widget.data;
  }

  @override
  void didUpdateWidget(covariant SavingsIsland3DPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.savedAmount != widget.data.savedAmount ||
        oldWidget.data.targetAmount != widget.data.targetAmount ||
        oldWidget.data.goalName != widget.data.goalName) {
      _currentData = widget.data;
    }
  }

  void _onCardSliderChanged(double value) {
    final target =
        _currentData.targetAmount <= 0 ? 20000.0 : _currentData.targetAmount;
    final p = (value / target).clamp(0.0, 1.0);
    setState(() {
      _currentData = _currentData.copyWith(
        savedAmount: value,
        message: p > 0.75
            ? 'CONGRATZ! 🎆'
            : (p >= 0.40 ? 'GREAT PACE! 🌴' : 'KEEP SAVING! 💪'),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _currentData;
    final target = data.targetAmount <= 0 ? 20000.0 : data.targetAmount;
    final unlocked = data.isCelebrationTier;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: hudDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Live 3D Island Demo in ULTRA Mode (not 2D water!)
          SavingsIslandInline3DView(
            data: data,
            celebrationNonce: _celebrationNonce,
            onTapCelebrate: () => setState(() => _celebrationNonce++),
          ),

          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        '3D Savings Island',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: hudTitleStyle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${data.percent}% of target',
                      style: const TextStyle(
                        color: kBankEmerald,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 6,
                    activeTrackColor:
                        unlocked ? const Color(0xFFF59E0B) : kBankEmerald,
                    inactiveTrackColor: kBankSurfaceSubtle,
                    thumbColor:
                        unlocked ? const Color(0xFFF59E0B) : kBankPrimary,
                    overlayColor:
                        (unlocked ? const Color(0xFFF59E0B) : kBankPrimary)
                            .withValues(alpha: 0.16),
                  ),
                  child: Slider(
                    key: const Key('card_savings_slider'),
                    min: 0,
                    max: target,
                    value: data.savedAmount.clamp(0.0, target),
                    onChanged: _onCardSliderChanged,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  unlocked
                      ? '🎆 >75% unlocked! Bomb + ${data.fireworkNumberText} Sky Fireworks active in Super Ultra!'
                      : 'Slide past 75% to trigger 3D Bomb + ${data.fireworkNumberText} Sky Fireworks live!',
                  style: TextStyle(
                    color: unlocked ? const Color(0xFFB45309) : kBankSlate,
                    fontWeight: unlocked ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  key: const Key('explore_3d_island_btn'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Theme(
                          data: kIslandTheme,
                          child: SavingsIslandScreen(
                            savingsData: data,
                            autoCelebrateOnOpen: unlocked,
                          ),
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        unlocked ? const Color(0xFFD97706) : kBankPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    unlocked
                        ? Icons.celebration_rounded
                        : Icons.explore_rounded,
                    size: 19,
                  ),
                  label: Text(
                    unlocked
                        ? 'LAUNCH 3D ISLAND + 🎆 FIREWORKS'
                        : 'EXPLORE 3D ISLAND',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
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

// ─── A2UI v1.0 Catalog Definition ─────────────────────────────────────────────

const String kStoryCatalogId = 'story_catalog';

GeminiMascotService activeGeminiService = const GeminiMascotService();

final List<ComponentImplementation> catalogItemsList = <ComponentImplementation>[
  // 0. MascotSlipWidget
  ComponentImplementation(
    name: 'MascotSlipWidget',
    schema: Schema.object(
      description:
          'Interactive expense slip generator where the user picks a mascot, snaps a selfie, and uses Gemini image generation to create a custom illustrated expense slip.',
      properties: {
        'shopName': Schema.string(
          description: 'Name of the shop, cafe, or merchant from the slip.',
        ),
        'amount': Schema.number(
          description: 'Total expense amount from the slip.',
        ),
        'category': Schema.string(
          description:
              'Guessed expense category: Food, Coffee, Shopping, Bill, Entertainment, Invest, Travel, or Health.',
        ),
        'mascotIndex': Schema.number(
          description: 'Optional initial mascot index from 0 to 4.',
        ),
      },
      required: ['shopName', 'amount', 'category'],
    ),
    builder: (context, node, props, buildChild) {
      final shopName = props.string('shopName') ?? 'Sinouk Coffee Vientiane';
      final amount = props.number('amount') ?? 85.0;
      final category = props.string('category') ?? 'Coffee';
      final mascotIndex = (props.number('mascotIndex') ?? 0).toInt();
      final surfaceId = A2uiSurface.maybeOf(context)?.id ?? node.instanceId;

      return MascotSlipCard(
        key: ValueKey('mascot_slip_$surfaceId'),
        surfaceId: surfaceId,
        initialShopName: shopName,
        initialAmount: amount,
        initialCategory: category,
        initialMascotIndex: mascotIndex,
        geminiService: activeGeminiService,
      );
    },
  ),

  // 1. ExpenseProgressLineGraph (Interactive 30-day Burn-Rate Area Spline Chart)
  ComponentImplementation(
    name: 'ExpenseProgressLineGraph',
    schema: Schema.object(
      description:
          'Displays an interactive 30-day cumulative expense burn-rate spline chart with scrubber tooltip and days remaining.',
      properties: {
        'progressPercentage': Schema.number(
          description: '0 to 1 progress of expense',
        ),
        'daysLeft': Schema.number(description: 'Days left in month'),
        'monthlyBudget': Schema.number(
          description: 'Optional monthly budget cap in Baht (defaults to 15000)',
        ),
      },
      required: ['progressPercentage', 'daysLeft'],
    ),
    builder: (context, node, props, buildChild) {
      final progress = props.number('progressPercentage') ?? 0.65;
      final daysLeft = (props.number('daysLeft') ?? 10).toInt();
      final budget = props.number('monthlyBudget') ?? 15000;

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(20.0),
        decoration: hudDecoration,
        child: ExpenseBurnRateChart(
          initialProgress: progress,
          initialDaysLeft: daysLeft,
          monthlyBudget: budget,
        ),
      );
    },
  ),

  // 2. DailyBalanceWidget (with live GLSL water shader)
  ComponentImplementation(
    name: 'DailyBalanceWidget',
    schema: Schema.object(
      description:
          'Displays daily spending limit, live ocean shader reacting to budget pressure, today expenses, and remaining dinner budget.',
      properties: {
        'dailyLimit': Schema.number(),
        'leftForDinner': Schema.number(),
        'expenses': Schema.list(
          items: Schema.object(
            properties: {'name': Schema.string(), 'amount': Schema.number()},
          ),
        ),
      },
      required: ['dailyLimit', 'leftForDinner', 'expenses'],
    ),
    builder: (context, node, props, buildChild) {
      final dailyLimit = props.number('dailyLimit') ?? 500;
      final leftForDinner = props.number('leftForDinner') ?? 100;
      final rawExpenses = props.list('expenses');
      final expensesList = rawExpenses.isNotEmpty
          ? rawExpenses
          : const [
              {'name': 'Coffee', 'amount': 50},
              {'name': 'Lunch', 'amount': 80},
            ];

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(20.0),
        decoration: hudDecoration,
        child: DailyBalanceCard(
          initialLimit: dailyLimit,
          leftForDinner: leftForDinner,
          expenses: expensesList,
        ),
      );
    },
  ),

  // 3. StockWidget (Interactive Portfolio Allocation Donut + Sparklines)
  ComponentImplementation(
    name: 'StockWidget',
    schema: Schema.object(
      description:
          'Displays stock portfolio allocation donut chart, sparklines, performance, and reassurance message.',
      properties: {
        'stocks': Schema.list(
          items: Schema.object(
            properties: {
              'name': Schema.string(),
              'ticker': Schema.string(description: 'Stock ticker symbol'),
              'dropPercent': Schema.number(),
              'value': Schema.number(),
              'history': Schema.list(
                items: Schema.number(),
                description: 'Optional price history points for sparkline',
              ),
              'logoUrl': Schema.string(description: 'URL to the brand logo image'),
            },
          ),
        ),
        'reassuranceMessage': Schema.string(),
      },
      required: ['stocks', 'reassuranceMessage'],
    ),
    builder: (context, node, props, buildChild) {
      final rawStocks = props.list('stocks');
      final stocks = rawStocks.isNotEmpty
          ? rawStocks
          : const [
              {
                'name': 'Google',
                'ticker': 'GOOG',
                'dropPercent': -1.2,
                'value': 1500,
              },
              {
                'name': 'Apple',
                'ticker': 'AAPL',
                'dropPercent': 0.8,
                'value': 1500,
              },
            ];
      final message =
          props.string('reassuranceMessage') ??
          'Portfolio balanced for long-term growth.';

      final parsedStocks = stocks.whereType<Map>().toList(growable: false);
      final slices = <PortfolioSlice>[
        for (var i = 0; i < parsedStocks.length; i++)
          () {
            final s = parsedStocks[i];
            final name = s['name']?.toString() ?? 'Stock';
            final ticker = (s['ticker']?.toString().trim().isNotEmpty ?? false)
                ? s['ticker']!.toString().toUpperCase()
                : name.substring(0, name.length.clamp(1, 4)).toUpperCase();
            final drop = (s['dropPercent'] as num?)?.toDouble() ?? 0.0;
            final val = (s['value'] as num?)?.toDouble() ?? 0.0;
            final isPos = drop <= 0;
            return PortfolioSlice(
              name: name,
              ticker: ticker,
              value: val,
              changePercent: isPos ? drop.abs() : -drop.abs(),
              color: _kChartSlicePalette[i % _kChartSlicePalette.length],
            );
          }(),
      ];

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(20.0),
        decoration: hudDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kBankPrimarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.query_stats_rounded,
                    color: kBankPrimary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Wealth Portfolio Overview',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: hudTitleStyle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            PortfolioAllocationDonut(slices: slices),
            const SizedBox(height: 16),
            ...List.generate(parsedStocks.length, (index) {
              final stock = parsedStocks[index];
              final name = stock['name']?.toString() ?? 'Stock';
              final drop = (stock['dropPercent'] as num?)?.toDouble() ?? 0.0;
              final val = (stock['value'] as num?)?.toDouble() ?? 0.0;
              final isPositive = drop <= 0;
              final Color indicatorColor = isPositive
                  ? kBankEmerald
                  : const Color(0xFFDC2626);
              final sparkPoints = _sparklinePointsForStock(
                stock,
                isPositive: isPositive,
                magnitude: drop.abs(),
                seed: index + 1,
              );

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kBankSurfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kBankBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kBankBorder),
                      ),
                      child: StockSparkline(
                        points: sparkPoints,
                        isPositive: isPositive,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: kBankNavy,
                            ),
                          ),
                          Text(
                            '\$${val.toStringAsFixed(0)} USD',
                            style: const TextStyle(
                              color: kBankSlate,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: indicatorColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${isPositive ? '+' : '-'}${drop.abs()}%',
                        style: TextStyle(
                          color: indicatorColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 6),
            Text(
              message,
              style: const TextStyle(
                color: kBankSlate,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    },
  ),

  // 4. RecommendExpenseWidget (Flame 2D Holographic Reward Lanyard)
  ComponentImplementation(
    name: 'RecommendExpenseWidget',
    schema: Schema.object(
      description:
          'Displays an interactive holographic lanyard reward card with Verlet physics, rainbow-to-gold foil flip, sparkles, and confetti when budget is under limit.',
      properties: {
        'rewardAvailable': Schema.number(),
        'title': Schema.string(description: 'Short badge header title'),
        'promoCode': Schema.string(description: 'Claimable reward promo code'),
      },
    ),
    builder: (context, node, props, buildChild) {
      final reward = props.number('rewardAvailable') ?? 2000;
      final title = props.string('title') ?? 'SAVINGS BONUS';
      final promoCode =
          props.string('promoCode') ?? 'SAVE${reward.round()}';

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(16.0),
        decoration: hudDecoration,
        child: HoloRewardLanyardCard(
          rewardAmount: reward,
          title: title,
          promoCode: promoCode,
        ),
      );
    },
  ),

  // 5. ProductShoppingWidget (Embedded 3D Nimbus Headphones Turntable)
  ComponentImplementation(
    name: 'ProductShoppingWidget',
    schema: Schema.object(
      description:
          'Displays a shopping recommendation card with interactive 3D product turntable, specs, price, and purchase authorization button.',
      properties: {
        'id': Schema.string(),
        'productId': Schema.string(),
        'name': Schema.string(),
        'specs': Schema.list(items: Schema.string()),
        'price': Schema.number(),
        'imageUrl': Schema.string(),
        'url': Schema.string(description: 'URL to the product page'),
      },
      required: ['name', 'price'],
    ),
    builder: (context, node, props, buildChild) {
      final name = props.string('name') ?? 'Nimbus One Headphones';
      final price = props.number('price') ?? 8990.0;
      final url = props.string('url') ?? 'https://store.google.com';
      final rawSpecs = props.list('specs');
      final specs = rawSpecs.isNotEmpty
          ? rawSpecs.map((e) => e.toString()).toList()
          : const [
              'Spatial Audio + Adaptive ANC',
              'Spun Anodized Aluminium & Protein Leather',
              '38h Battery Life',
            ];
      final id = props.string('productId') ?? props.string('id') ?? 'nimbus_one';

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(18),
        decoration: hudDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Product3DPreviewCard(
              productName: name,
              height: 220,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(name.toUpperCase(), style: hudTitleStyle),
                ),
                const SizedBox(width: 12),
                Text(
                  '฿${price.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: kBankPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...specs.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $s', style: hudSubtitleStyle),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              key: const Key('authorize_purchase_btn'),
              onPressed: () {
                final surface = A2uiSurface.maybeOf(context);
                if (surface != null) {
                  unawaited(
                    surface.dispatchAction(
                      {
                        'event': {
                          'name': 'buy_now',
                          'context': {
                            'id': id,
                            'name': name,
                            'price': price,
                            'url': url,
                          },
                        },
                      },
                      node.instanceId,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: kBankPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.shopping_bag_outlined, size: 18),
              label: const Text(
                'AUTHORIZE PURCHASE',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    },
  ),

  // 6. SavingsIsland3DWidget (Data-driven 3D Savings Island with waving cloth banner)
  ComponentImplementation(
    name: 'SavingsIsland3DWidget',
    schema: Schema.object(
      description:
          'Displays a 3D Savings Island preview card with live ocean shader, savings goal progress, and a button to launch the fullscreen interactive Flutter GPU 3D Island featuring a waving cloth banner printed with the user\'s live savings progress.',
      properties: {
        'goalName': Schema.string(description: 'Savings goal title, e.g. PHUKET TRIP'),
        'savedAmount': Schema.number(description: 'Amount saved so far in Baht'),
        'targetAmount': Schema.number(description: 'Target savings goal in Baht'),
        'message': Schema.string(
          description: 'Celebratory banner message, e.g. CONGRATZ! 🎉',
        ),
      },
      required: ['goalName', 'savedAmount', 'targetAmount'],
    ),
    builder: (context, node, props, buildChild) {
      final goalName = props.string('goalName') ?? 'PHUKET TRIP';
      final savedAmount = props.number('savedAmount') ?? 12000;
      final targetAmount = props.number('targetAmount') ?? 20000;
      final message = props.string('message') ?? 'CONGRATZ! 🎉';

      return SavingsIsland3DPreviewCard(
        data: SavingsIslandData(
          goalName: goalName,
          savedAmount: savedAmount,
          targetAmount: targetAmount,
          message: message,
        ),
      );
    },
  ),

  // 7. CashflowSankeyWidget (Interactive glowing Bezier Sankey Cashflow diagram)
  ComponentImplementation(
    name: 'CashflowSankeyWidget',
    schema: Schema.object(
      description:
          'Displays an interactive glowing Bezier Sankey cashflow diagram showing how total income streams into categorized expense and savings buckets.',
      properties: {
        'totalIncome': Schema.number(description: 'Total monthly income in Baht'),
        'flows': Schema.list(
          items: Schema.object(
            properties: {
              'label': Schema.string(),
              'amount': Schema.number(),
              'colorHex': Schema.string(
                description: 'Optional hex color string, e.g. #059669',
              ),
            },
            required: ['label', 'amount'],
          ),
        ),
      },
      required: ['totalIncome', 'flows'],
    ),
    builder: (context, node, props, buildChild) {
      final totalIncome = props.number('totalIncome') ?? 30000;
      final rawFlows = props.list('flows');
      final flows = <CashflowFlow>[
        if (rawFlows.isNotEmpty)
          for (var i = 0; i < rawFlows.length; i++)
            if (rawFlows[i] is Map)
              () {
                final m = rawFlows[i]! as Map;
                final fallbackColor =
                    _kChartSlicePalette[i % _kChartSlicePalette.length];
                return CashflowFlow(
                  label: m['label']?.toString() ?? 'Category',
                  amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
                  color: _parseColorHex(
                    m['colorHex']?.toString(),
                    fallbackColor,
                  ),
                );
              }()
        else ...const [
          CashflowFlow(label: 'Savings', amount: 12000, color: kBankEmerald),
          CashflowFlow(label: 'Housing', amount: 8500, color: kBankPrimary),
          CashflowFlow(
            label: 'Food & Coffee',
            amount: 5500,
            color: Color(0xFFD97706),
          ),
          CashflowFlow(
            label: 'Invest',
            amount: 4000,
            color: Color(0xFF7C3AED),
          ),
        ],
      ];

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(20.0),
        decoration: hudDecoration,
        child: CashflowSankeyChart(
          totalIncome: totalIncome,
          flows: flows,
        ),
      );
    },
  ),
];

final CatalogImplementation storyCatalog = CatalogImplementation(
  id: kStoryCatalogId,
  protocolVersion: A2uiProtocolVersion.v1_0,
  components: catalogItemsList,
);

/// Backwards-compatible alias for [storyCatalog].
final CatalogImplementation catalog = storyCatalog;
