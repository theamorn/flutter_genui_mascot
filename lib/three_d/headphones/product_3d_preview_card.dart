// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart' hide Material;

import 'product_scene.dart';

/// Interactive 3D Nimbus One headphones turntable embedded in shopping cards.
///
/// Supports drag-to-orbit with fling inertia, live yaw telemetry, auto-spin
/// toggle, and 1-tap pose reset. Gracefully falls back when Flutter GPU is
/// unavailable (e.g., headless widget tests) and disposes its [Scene] on
/// unmount.
class Product3DPreviewCard extends StatefulWidget {
  const Product3DPreviewCard({
    super.key,
    this.productName = 'Nimbus One',
    this.height = 220,
    this.borderRadius = 16,
  });

  final String productName;
  final double height;
  final double borderRadius;

  static const LinearGradient backdropGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1E3A8A), Color(0xFF4F46E5), Color(0xFF7C3AED)],
  );

  @override
  State<Product3DPreviewCard> createState() => _Product3DPreviewCardState();
}

class _Product3DPreviewCardState extends State<Product3DPreviewCard> {
  final ProductScene _product = ProductScene();
  late final ValueNotifier<int> _yawDeg = ValueNotifier<int>(
    _product.yawDegrees,
  );

  bool _dragging = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _product.load().then(
      (_) {
        if (!mounted) return;
        _yawDeg.value = _product.yawDegrees;
        setState(() {});
      },
      onError: (Object error) {
        debugPrint('Product3DPreviewCard: 3D load unavailable ($error)');
        if (mounted) setState(() => _error = error);
      },
    );
  }

  @override
  void dispose() {
    _yawDeg.dispose();
    _product.dispose();
    super.dispose();
  }

  void _onTick(Duration _, double dt) {
    _product.tick(dt);
    final deg = _product.yawDegrees;
    if (_yawDeg.value != deg) {
      _yawDeg.value = deg;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: Product3DPreviewCard.backdropGradient,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (_error != null) {
                return _Product3DFallback(productName: widget.productName);
              }
              if (!_product.loaded) {
                return const _Product3DLoading();
              }

              final height = constraints.maxHeight;
              return Stack(
                fit: StackFit.expand,
                children: [
                  MouseRegion(
                    cursor: _dragging
                        ? SystemMouseCursors.grabbing
                        : SystemMouseCursors.grab,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) {
                        setState(() => _dragging = true);
                        _product.dragStart();
                      },
                      onPanUpdate: (details) {
                        _product.dragUpdate(details.delta, height);
                        _yawDeg.value = _product.yawDegrees;
                      },
                      onPanEnd: (details) {
                        setState(() => _dragging = false);
                        _product.dragEnd(
                          details.velocity.pixelsPerSecond,
                          height,
                        );
                      },
                      onPanCancel: () {
                        setState(() => _dragging = false);
                        _product.dragEnd(Offset.zero, height);
                      },
                      child: SceneView(
                        _product.scene,
                        onTick: _onTick,
                        warmUp: true,
                        errorBuilder: (context, error, retry) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.white70,
                                size: 28,
                              ),
                              const SizedBox(height: 6),
                              TextButton.icon(
                                onPressed: retry,
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Retry 3D View'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Top-left interactive badge
                  Positioned(
                    top: 10,
                    left: 10,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xB80F172A),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.view_in_ar_rounded,
                              size: 13,
                              color: Color(0xFF93C5FD),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'DRAG TO ORBIT · 3D GPU',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Bottom-right telemetry & turntable controls
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xCC0F172A),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF60A5FA),
                              width: 1.2,
                            ),
                          ),
                          child: ValueListenableBuilder<int>(
                            valueListenable: _yawDeg,
                            builder: (context, deg, _) {
                              final sign = deg >= 0 ? '+' : '';
                              return Text(
                                'YAW $sign$deg°',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF93C5FD),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        _MiniControlPill(
                          label: _product.autoSpin ? '⟳ Spin' : '⏸ Paused',
                          accentColor: _product.autoSpin
                              ? const Color(0xFF34D399)
                              : const Color(0xFFCBD5E1),
                          onTap: () {
                            setState(() => _product.toggleAutoSpin());
                          },
                        ),
                        const SizedBox(width: 6),
                        _MiniControlPill(
                          label: '↺',
                          accentColor: Colors.white,
                          onTap: () {
                            _product.resetPose();
                            _yawDeg.value = _product.yawDegrees;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MiniControlPill extends StatelessWidget {
  const _MiniControlPill({
    required this.label,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xCC0F172A),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: accentColor, width: 1.2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: accentColor,
          ),
        ),
      ),
    );
  }
}

class _Product3DLoading extends StatelessWidget {
  const _Product3DLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'LOADING 3D PREVIEW…',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _Product3DFallback extends StatelessWidget {
  const _Product3DFallback({required this.productName});

  final String productName;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('product_3d_fallback'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.headphones_rounded,
              size: 48,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${productName.toUpperCase()} · 3D STUDIO',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Interactive Flutter GPU 3D Turntable',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
