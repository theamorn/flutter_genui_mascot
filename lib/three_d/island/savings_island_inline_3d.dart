/// Live inline 3D Island viewport (Super Ultra Realistic mode) embedded directly
/// inside the `SavingsIsland3DWidget` chat card.
///
/// Renders the real `flutter_scene` 3D Island in
/// `IslandQuality.superUltraRealistic` mode (AgX + 32³ `.cube` tropical film
/// LUT, sculpted coastal dunes/cove/headland, CC0 photogrammetry PBR ground +
/// mirror-wet shoreline, prebaked cloud sky & sweeping cloud shadows, hybrid
/// PBR coconut palms/boulders/wooden pier/skiffs, distant horizon archipelago,
/// 3-species coastal foliage, campfire, waving 3D cloth banner, growing gold
/// coin pile, and >75% Bomb + `฿X` Sky Number Fireworks) right inside the chat
/// timeline, with automatic graceful fallback in headless `flutter test`
/// environments without a Flutter GPU context.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart' hide Material;

import 'island_scene.dart';
import 'savings_banner.dart';

class SavingsIslandInline3DView extends StatefulWidget {
  const SavingsIslandInline3DView({
    super.key,
    required this.data,
    required this.celebrationNonce,
    this.height = 248,
    this.onTapCelebrate,
  });

  final SavingsIslandData data;
  /// Incrementing this counter triggers the 3D Bomb + `฿X` Sky Fireworks.
  final int celebrationNonce;
  final double height;
  final VoidCallback? onTapCelebrate;

  @override
  State<SavingsIslandInline3DView> createState() =>
      _SavingsIslandInline3DViewState();
}

class _SavingsIslandInline3DViewState extends State<SavingsIslandInline3DView> {
  late final bool _gpuAvailable = _probeGpuContext();
  IslandScene? _island;
  bool _ready = false;
  Object? _error;
  Timer? _bannerDebounce;
  Size _viewportSize = const Size(340, 248);

  static bool _probeGpuContext() {
    try {
      gpu.gpuContext;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (_gpuAvailable) {
      unawaited(_bootUltraIsland());
    }
  }

  Future<void> _bootUltraIsland() async {
    final island = IslandScene(
      savingsData: widget.data,
      inlinePreview: true,
    );
    _island = island;
    try {
      await island.load();
      if (!mounted) {
        island.dispose();
        return;
      }
      await island.setQuality(IslandQuality.superUltraRealistic);
      if (!mounted) {
        island.dispose();
        return;
      }
      setState(() => _ready = true);
      if (widget.data.isCelebrationTier) {
        await Future<void>.delayed(const Duration(milliseconds: 650));
        if (mounted) {
          unawaited(island.triggerSavingsCelebration());
        }
      }
    } catch (e) {
      debugPrint('SavingsIslandInline3DView: load failed ($e)');
      if (mounted) {
        setState(() => _error = e);
      }
    }
  }

  @override
  void didUpdateWidget(covariant SavingsIslandInline3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final island = _island;
    if (island == null || !_ready) return;

    final prev = oldWidget.data;
    final next = widget.data;
    final dataChanged = prev.savedAmount != next.savedAmount ||
        prev.targetAmount != next.targetAmount ||
        prev.goalName != next.goalName ||
        prev.message != next.message;

    if (dataChanged) {
      final crossed75 = prev.progress <= 0.75 && next.progress > 0.75;
      unawaited(
        island.updateSavingsData(
          next,
          triggerCelebrationIfCrossed: crossed75,
          updateMood: true,
          updateBannerTexture: false,
        ),
      );
      _bannerDebounce?.cancel();
      _bannerDebounce = Timer(const Duration(milliseconds: 140), () {
        if (!mounted) return;
        unawaited(
          island.updateSavingsData(
            widget.data,
            triggerCelebrationIfCrossed: false,
            updateMood: false,
            updateBannerTexture: true,
          ),
        );
      });
    }

    if (widget.celebrationNonce != oldWidget.celebrationNonce) {
      unawaited(island.triggerSavingsCelebration());
    }
  }

  @override
  void dispose() {
    _bannerDebounce?.cancel();
    _island?.dispose();
    _island = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final unlocked = data.isCelebrationTier;

    return SizedBox(
      key: const Key('savings_island_inline_3d'),
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Live 3D Ultra Island or graceful test/loading fallback
              if (_ready && _island != null && _error == null)
                TickerMode(
                  enabled: ModalRoute.of(context)?.isCurrent ?? true,
                  child: ValueListenableBuilder<OrbitCameraController>(
                    valueListenable: _island!.orbitListenable,
                    builder: (context, orbitController, child) =>
                        CameraControls(
                      controller: orbitController,
                      autofocus: false,
                      child: child!,
                    ),
                    child: SceneView(
                      _island!.scene,
                      warmUp: true,
                      warmUpExtraNodes: _island!.warmUpExtraNodes,
                      maxFrameRate: 30,
                      errorBuilder: (context, error, retry) => GestureDetector(
                        onTap: retry,
                        child: _IslandUltraFallback(
                          data: data,
                          loading: false,
                        ),
                      ),
                      onTick: (_, dt) {
                        if (mounted) {
                          _island?.tick(dt, viewportSize: _viewportSize);
                        }
                      },
                    ),
                  ),
                )
              else
                _IslandUltraFallback(
                  data: data,
                  loading: _gpuAvailable && _error == null && !_ready,
                ),

              // Subtle top & bottom gradient scrims for crisp overlay pills
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.28, 0.70, 1.0],
                      colors: [
                        Color(0x8807131F),
                        Color(0x0007131F),
                        Color(0x0007131F),
                        Color(0xB807131F),
                      ],
                    ),
                  ),
                ),
              ),

              // Top badges: Goal Name + ULTRA 3D indicator
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0F172A),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: unlocked
                                ? const Color(0xFFFBBF24)
                                : const Color(0x66FFFFFF),
                          ),
                        ),
                        child: Text(
                          '🏝️ ${data.goalName.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFDE047),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFD97706), Color(0xFF0D9488)],
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0x66FDE047),
                          width: 0.8,
                        ),
                      ),
                      child: const Text(
                        'REALISTIC 3D',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom live banner readout + on-demand Bomb Fireworks button
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xC80F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: unlocked
                                ? const Color(0xCCFBBF24)
                                : const Color(0x44FFFFFF),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.flag_rounded,
                              color: Color(0xFFFDE047),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    data.headlineText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    '${data.percent}% · ${data.message}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFDE047),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.onTapCelebrate != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        key: const Key('inline_island_celebrate_btn'),
                        onTap: widget.onTapCelebrate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: unlocked
                                  ? const [Color(0xFFF59E0B), Color(0xFFEF4444)]
                                  : const [Color(0xFF1D4ED8), Color(0xFF059669)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '🎆 ${data.fireworkNumberText}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _IslandUltraFallback extends StatelessWidget {
  const _IslandUltraFallback({
    required this.data,
    required this.loading,
  });

  final SavingsIslandData data;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0C2D48),
            Color(0xFF145DA0),
            Color(0xFF0A4D68),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  color: Color(0xFFFDE047),
                  strokeWidth: 2.5,
                ),
              )
            else
              const Icon(
                Icons.landscape_rounded,
                color: Color(0xFF6EE7B7),
                size: 46,
              ),
            const SizedBox(height: 8),
            Text(
              loading
                  ? 'LOADING REALISTIC 3D ISLAND...'
                  : 'REALISTIC 3D ISLAND · ${data.goalName.toUpperCase()}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
