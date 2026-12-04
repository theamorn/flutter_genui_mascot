import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Animated GLSL fragment shader backdrops ported from flutter_3d.
enum HomeShader {
  /// A ray-marched Shadertoy sea with its own sky and moving horizon.
  sea('shaders/water.glsl', [Color(0xFF0EA5E9), Color(0xFF0B3D63)]),

  /// A blue sky with drifting clouds.
  sky('shaders/sky.glsl', [Color(0xFF80CCFF), Color(0xFFCCE6FF)]);

  const HomeShader(this.asset, this.fallback);

  final String asset;

  /// Top-to-bottom gradient shown until the shader loads, or if it can't.
  final List<Color> fallback;
}

/// The sea's wave heights (the shader's `SEA_HEIGHT`), calmest to roughest.
const List<double> kSeaLevels = [0.12, 0.3, 0.5, 0.72, 0.85];

/// What the sea's shader takes from its host: `look` is an extra heading for
/// its camera in radians, `height` its wave height. The sky ignores both.
typedef SeaInput = ({double look, double height});

/// A calm default sea: facing ahead at a gentle swell.
const AlwaysStoppedAnimation<SeaInput> kStillSea = AlwaysStoppedAnimation((
  look: 0.0,
  height: 0.28,
));

/// Pixels shaded per logical pixel, at most.
const double kShadeScale = 1.5;

/// The size in pixels of the image a [size] box is shaded into at [scale].
(int, int) shadedPixels(Size size, double scale) => (
  math.max(1, (size.width * scale).ceil()),
  math.max(1, (size.height * scale).ceil()),
);

typedef ProgramLoader = Future<ui.FragmentProgram> Function(String asset);

/// Paints [shader] across its box, animated. Obeys [TickerMode].
class ShaderBackdrop extends StatefulWidget {
  const ShaderBackdrop({
    super.key,
    required this.shader,
    this.sea = kStillSea,
    this.loader = ui.FragmentProgram.fromAsset,
  });

  final HomeShader shader;
  final ValueListenable<SeaInput> sea;
  final ProgramLoader loader;

  static const Key fallbackKey = Key('shader-backdrop-fallback');

  @override
  State<ShaderBackdrop> createState() => _ShaderBackdropState();
}

class _ShaderBackdropState extends State<ShaderBackdrop>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker = createTicker(
    (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
  );
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final program = await widget.loader(widget.shader.asset);
      if (!mounted) return;
      setState(() => _shader = program.fragmentShader());
      _ticker.start();
    } catch (e) {
      debugPrint('shader backdrop: ${widget.shader.asset} did not load: $e');
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) {
      return DecoratedBox(
        key: ShaderBackdrop.fallbackKey,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: widget.shader.fallback,
          ),
        ),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ShaderPainter(
          shader,
          widget.shader,
          _seconds,
          widget.sea,
          math.min(kShadeScale, MediaQuery.devicePixelRatioOf(context)),
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _ShaderPainter extends CustomPainter {
  _ShaderPainter(this.shader, this.kind, this.seconds, this.sea, this.scale)
    : super(repaint: Listenable.merge([seconds, sea]));

  final ui.FragmentShader shader;
  final HomeShader kind;
  final ValueNotifier<double> seconds;
  final ValueListenable<SeaInput> sea;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final (w, h) = shadedPixels(size, scale);
    final shaded = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    shader
      ..setFloat(0, shaded.width)
      ..setFloat(1, shaded.height)
      ..setFloat(2, seconds.value);
    if (kind == HomeShader.sea) {
      shader
        ..setFloat(3, sea.value.height)
        ..setFloat(4, sea.value.look);
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(shaded, Paint()..shader = shader);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    canvas.drawImageRect(
      image,
      shaded,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
    image.dispose();
  }

  @override
  bool shouldRepaint(_ShaderPainter old) =>
      old.shader != shader || old.sea != sea || old.scale != scale;
}

/// Subtle holographic foil shimmer overlay powered by `shaders/holo_foil.glsl`.
/// Gracefully renders an empty box if the shader cannot load (e.g. in tests).
class HoloFoilShimmer extends StatefulWidget {
  const HoloFoilShimmer({
    super.key,
    this.opacity = 0.22,
    this.goldMode = false,
    this.loader = ui.FragmentProgram.fromAsset,
  });

  final double opacity;
  final bool goldMode;
  final ProgramLoader loader;

  @override
  State<HoloFoilShimmer> createState() => _HoloFoilShimmerState();
}

class _HoloFoilShimmerState extends State<HoloFoilShimmer>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker = createTicker(
    (elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6,
  );
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final program = await widget.loader('shaders/holo_foil.glsl');
      if (!mounted) return;
      setState(() => _shader = program.fragmentShader());
      _ticker.start();
    } catch (_) {
      // Safe fallback in headless tests without compiled shader assets.
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: Opacity(
        opacity: widget.opacity,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _HoloShimmerPainter(
              shader: shader,
              seconds: _seconds,
              goldMode: widget.goldMode,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _HoloShimmerPainter extends CustomPainter {
  _HoloShimmerPainter({
    required this.shader,
    required this.seconds,
    required this.goldMode,
  }) : super(repaint: seconds);

  final ui.FragmentShader shader;
  final ValueNotifier<double> seconds;
  final bool goldMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = seconds.value;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, t)
      ..setFloat(3, math.sin(t * 0.65) * 0.45)
      ..setFloat(4, math.cos(t * 0.45) * 0.25)
      ..setFloat(5, 1.0)
      ..setFloat(6, goldMode ? 1.0 : 0.0)
      ..setFloat(7, 0.0);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_HoloShimmerPainter old) =>
      old.shader != shader || old.goldMode != goldMode;
}
