/// 3D Sky Bomb + Dynamic Number Fireworks (`฿15,000`) & Growing Gold Coin Pile
/// for the data-driven 3D Savings Island.
///
/// Triggered automatically when the user slides savings past 75% (or taps
/// Celebrate):
///   1. Blazing rocket streaks into the sky with sparkling trail.
///   2. Detonation triggers full-screen GPU shockwave ripple, camera shake,
///      transient HDR sky PointLight flash, expanding additive blast core, and
///      a spherical bomb spark burst.
///   3. ~340 HDR emissive InstancedMesh sparks burst outward from the blast
///      center and snap via exponential drag into crisp glowing 3D text
///      spelling the exact savings amount (`฿16,000`!) oriented toward the
///      camera, twinkling with Bloom & reflecting on the Super Ultra ocean
///      waves before cascading down into golden willow trails.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Normalized 2D glyph point (`x` in `-1..1`, `y` in `-1..1`, `+y` up)
/// extracted from rasterizing dynamic savings text onto an offscreen canvas.
class FireworkGlyphPoint {
  const FireworkGlyphPoint(this.x, this.y, this.t);

  final double x;
  final double y;
  /// Horizontal 0..1 gradient coordinate across the banner text.
  final double t;
}

/// Rasterizes [text] (e.g. `"฿16,000"`) onto an offscreen canvas and extracts
/// up to [maxPoints] crisp normalized 2D coordinates for 3D sky fireworks.
Future<List<FireworkGlyphPoint>> sampleFireworkTextPoints(
  String text, {
  int maxPoints = 320,
  int canvasWidth = 240,
  int canvasHeight = 76,
}) async {
  final clean = text.trim().isEmpty ? 'CONGRATZ!' : text.trim();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, canvasWidth.toDouble(), canvasHeight.toDouble()),
  );

  final painter = TextPainter(
    text: TextSpan(
      text: clean,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 48,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: canvasWidth.toDouble() - 12);

  final dx = (canvasWidth - painter.width) * 0.5;
  final dy = (canvasHeight - painter.height) * 0.5;
  painter.paint(canvas, Offset(dx, dy));
  painter.dispose();

  final picture = recorder.endRecording();
  final image = await picture.toImage(canvasWidth, canvasHeight);
  picture.dispose();
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();

  if (byteData == null) {
    return _fallbackRingGlyphPoints(maxPoints);
  }

  final bytes = byteData.buffer.asUint8List(
    byteData.offsetInBytes,
    byteData.lengthInBytes,
  );

  final raw = <(int, int)>[];
  var minX = canvasWidth;
  var maxX = 0;
  var minY = canvasHeight;
  var maxY = 0;

  // Step by 2px grid so strokes stay sharp while keeping point count bounded.
  for (var y = 0; y < canvasHeight; y += 2) {
    for (var x = 0; x < canvasWidth; x += 2) {
      final alpha = bytes[(y * canvasWidth + x) * 4 + 3];
      if (alpha > 110) {
        raw.add((x, y));
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  if (raw.isEmpty) {
    return _fallbackRingGlyphPoints(maxPoints);
  }

  final spanX = math.max(1, maxX - minX).toDouble();
  final spanY = math.max(1, maxY - minY).toDouble();
  final midX = (minX + maxX) * 0.5;
  final midY = (minY + maxY) * 0.5;
  final normScale = math.max(spanX * 0.5, spanY * 1.4);

  final stride = math.max(1, (raw.length / maxPoints).ceil());
  final points = <FireworkGlyphPoint>[];
  for (var i = 0; i < raw.length && points.length < maxPoints; i += stride) {
    final (px, py) = raw[i];
    final nx = (px - midX) / normScale;
    // Flip Y so canvas top becomes +Y up in 3D world space.
    final ny = -(py - midY) / normScale;
    final t = ((px - minX) / spanX).clamp(0.0, 1.0);
    points.add(FireworkGlyphPoint(nx, ny, t));
  }
  return points;
}

List<FireworkGlyphPoint> _fallbackRingGlyphPoints(int count) {
  final n = math.min(count, 96);
  return List<FireworkGlyphPoint>.generate(n, (i) {
    final a = (i / n) * math.pi * 2;
    return FireworkGlyphPoint(math.cos(a) * 0.8, math.sin(a) * 0.45, i / n);
  });
}

enum _SparkKind { rocket, trail, bombRing, glyph }

class _FireworkSpark {
  _FireworkSpark({
    required this.kind,
    required this.position,
    required this.velocity,
    required this.baseColor,
    required this.baseScale,
    required this.lifetime,
    this.target,
    this.twinklePhase = 0.0,
  });

  final _SparkKind kind;
  final vm.Vector3 position;
  final vm.Vector3 velocity;
  final vm.Vector3? target;
  final vm.Vector4 baseColor;
  final double baseScale;
  final double lifetime;
  final double twinklePhase;
  double age = 0.0;
  bool alive = true;
}

/// Manages the 3D Celebration Rocket → Sky Bomb Detonation → Dynamic `฿X`
/// Number Fireworks in world space using a single GPU `InstancedMesh` draw call
/// plus an additive blast flash sphere and transient HDR sky `PointLight`.
class SavingsFireworksRig {
  SavingsFireworksRig({this.onDetonate}) : root = Node(name: 'savings_fireworks') {
    _sparkMaterial = UnlitMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0);
    _sparkBatch = InstancedMesh(
      geometry: IcosphereGeometry(radius: 0.13, subdivisions: 1),
      material: _sparkMaterial,
      cullInstances: false,
    );
    for (var i = 0; i < _maxSparks; i++) {
      _sparkBatch.addInstance(_hiddenTransform, color: vm.Vector4.zero());
    }

    _sparksNode = Node(name: 'firework_sparks')
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..addComponent(InstancedMeshComponent(_sparkBatch));

    _flashMaterial = UnlitMaterial()
      ..alphaMode = AlphaMode.blend
      ..baseColorFactor = vm.Vector4(4.5, 3.2, 1.4, 0.0);
    _flashSphere = Node(
      name: 'bomb_flash_core',
      mesh: Mesh(SphereGeometry(radius: 1.0, segments: 20, rings: 12), _flashMaterial),
    )
      ..shadowCastingMode = ShadowCastingMode.off
      ..visible = false;

    _blastLight = PointLight(
      color: vm.Vector3(1.0, 0.84, 0.45),
      intensity: 0.0,
      range: 46.0,
      castsShadow: false,
    );
    _blastLightNode = Node(name: 'bomb_sky_light')
      ..position = _defaultBlastCenter.clone()
      ..addComponent(PointLightComponent(_blastLight));

    root
      ..add(_sparksNode)
      ..add(_flashSphere)
      ..add(_blastLightNode);
  }

  static const int _maxSparks = 480;
  static const double _rocketDuration = 0.72;
  static final vm.Matrix4 _hiddenTransform = vm.Matrix4.diagonal3Values(0, 0, 0);
  static final vm.Vector3 _launchOrigin = vm.Vector3(1.8, 1.2, -1.6);
  static final vm.Vector3 _defaultBlastCenter = vm.Vector3(0.4, 11.4, -1.8);

  final Node root;
  final void Function(vm.Vector3 blastWorldPosition)? onDetonate;

  late final UnlitMaterial _sparkMaterial;
  late final InstancedMesh _sparkBatch;
  late final Node _sparksNode;
  late final UnlitMaterial _flashMaterial;
  late final Node _flashSphere;
  late final PointLight _blastLight;
  late final Node _blastLightNode;

  final math.Random _rng = math.Random(42);
  final List<_FireworkSpark> _sparks = <_FireworkSpark>[];

  bool _rocketActive = false;
  double _rocketElapsed = 0.0;
  double _trailAccumulator = 0.0;
  double _flashAge = -1.0;
  vm.Vector3 _blastCenter = _defaultBlastCenter.clone();
  double _textHalfWidth = 6.6;
  double _textHalfHeight = 4.6;
  vm.Vector3 _camRight = vm.Vector3(1, 0, 0);
  vm.Vector3 _camUp = vm.Vector3(0, 1, 0);
  List<FireworkGlyphPoint> _pendingGlyphs = const <FireworkGlyphPoint>[];
  int _launchSerial = 0;

  bool get isActive => _rocketActive || _sparks.isNotEmpty || _flashAge >= 0.0;

  /// Unparented proxy nodes sharing the fireworks' spark & additive-flash
  /// materials so `SceneView.warmUpExtraNodes` (flutter_scene 0.24.6) compiles
  /// both pipelines upfront instead of hitching on the first bomb detonation.
  List<Node> createWarmUpNodes() {
    final flashProxy = Node(
      name: 'warmup_firework_flash',
      mesh: Mesh(
        SphereGeometry(radius: 0.01, segments: 8, rings: 6),
        _flashMaterial,
      ),
    )..shadowCastingMode = ShadowCastingMode.off;

    final sparkBatch = InstancedMesh(
      geometry: IcosphereGeometry(radius: 0.01, subdivisions: 0),
      material: _sparkMaterial,
      cullInstances: false,
    )..addInstance(vm.Matrix4.identity(), color: vm.Vector4(1, 1, 1, 1));
    final sparkProxy = Node(name: 'warmup_firework_sparks')
      ..shadowCastingMode = ShadowCastingMode.off
      ..addComponent(InstancedMeshComponent(sparkBatch));

    return <Node>[flashProxy, sparkProxy];
  }

  /// Launches a celebratory rocket that detonates into a sky bomb + glowing
  /// 3D fireworks spelling [displayText] (e.g. `"฿16,000"`).
  Future<void> launch({
    required String displayText,
    required vm.Vector3 cameraRight,
    required vm.Vector3 cameraUp,
    vm.Vector3? blastCenter,
    double textHalfWidth = 6.6,
    double textHalfHeight = 4.6,
  }) async {
    final serial = ++_launchSerial;
    final glyphs = await sampleFireworkTextPoints(displayText, maxPoints: 320);
    if (serial != _launchSerial) return;

    _pendingGlyphs = glyphs;
    _camRight = cameraRight.length2 > 1e-4
        ? cameraRight.normalized()
        : vm.Vector3(1, 0, 0);
    _camUp = cameraUp.length2 > 1e-4
        ? cameraUp.normalized()
        : vm.Vector3(0, 1, 0);
    _blastCenter = (blastCenter ?? _defaultBlastCenter).clone();
    _textHalfWidth = textHalfWidth;
    _textHalfHeight = textHalfHeight;

    _rocketActive = true;
    _rocketElapsed = 0.0;
    _trailAccumulator = 0.0;
    _flashAge = -1.0;
  }

  void tick(double dt) {
    if (dt <= 0 || !dt.isFinite) return;
    final step = dt.clamp(0.0, 0.05);

    if (_rocketActive) {
      _rocketElapsed += step;
      final t = (_rocketElapsed / _rocketDuration).clamp(0.0, 1.0);
      final eased = 1.0 - math.pow(1.0 - t, 1.8).toDouble();
      final pos = vm.Vector3(
        _launchOrigin.x + (_blastCenter.x - _launchOrigin.x) * eased + math.sin(t * 14.0) * 0.22 * (1 - t),
        _launchOrigin.y + (_blastCenter.y - _launchOrigin.y) * eased,
        _launchOrigin.z + (_blastCenter.z - _launchOrigin.z) * eased + math.cos(t * 11.0) * 0.18 * (1 - t),
      );

      _trailAccumulator += step;
      while (_trailAccumulator >= 0.016) {
        _trailAccumulator -= 0.016;
        _pushSpark(
          _FireworkSpark(
            kind: _SparkKind.trail,
            position: pos.clone(),
            velocity: vm.Vector3(
              (_rng.nextDouble() - 0.5) * 1.4,
              -2.2 - _rng.nextDouble() * 1.4,
              (_rng.nextDouble() - 0.5) * 1.4,
            ),
            baseColor: vm.Vector4(3.8, 2.5, 0.85, 1.0),
            baseScale: 0.72,
            lifetime: 0.42,
            twinklePhase: _rng.nextDouble() * math.pi * 2,
          ),
        );
      }

      // Live rocket head spark (short 1-frame life refreshed each tick)
      _pushSpark(
        _FireworkSpark(
          kind: _SparkKind.rocket,
          position: pos,
          velocity: vm.Vector3.zero(),
          baseColor: vm.Vector4(5.0, 4.4, 2.4, 1.0),
          baseScale: 1.55,
          lifetime: 0.04,
        ),
      );

      if (t >= 1.0) {
        _rocketActive = false;
        _detonate();
      }
    }

    // Update sky bomb flash core & transient HDR PointLight
    if (_flashAge >= 0.0) {
      _flashAge += step;
      const flashLife = 0.55;
      if (_flashAge >= flashLife) {
        _flashAge = -1.0;
        _flashSphere.visible = false;
        _blastLight.intensity = 0.0;
      } else {
        final u = (_flashAge / flashLife).clamp(0.0, 1.0);
        final coreRadius = 0.4 + 4.8 * math.pow(u, 0.45);
        final alpha = math.pow(1.0 - u, 2.2).toDouble();
        _flashSphere
          ..visible = true
          ..position = _blastCenter.clone()
          ..scale = vm.Vector3.all(coreRadius);
        _flashMaterial.baseColorFactor = vm.Vector4(
          4.8 * (1.0 - 0.3 * u),
          3.4 * (1.0 - 0.4 * u),
          1.5,
          alpha * 0.85,
        );
        _blastLightNode.position = _blastCenter.clone();
        _blastLight.intensity = 52.0 * math.pow(1.0 - u, 2.5);
      }
    }

    // Integrate sparks
    for (final s in _sparks) {
      s.age += step;
      if (s.age >= s.lifetime) {
        s.alive = false;
        continue;
      }
      switch (s.kind) {
        case _SparkKind.rocket:
          break;
        case _SparkKind.trail:
          s.velocity.y -= 4.2 * step;
          s.position.addScaled(s.velocity, step);
        case _SparkKind.bombRing:
          final drag = math.exp(-2.1 * step);
          s.velocity.scale(drag);
          s.velocity.y -= 2.4 * step;
          s.position.addScaled(s.velocity, step);
        case _SparkKind.glyph:
          final target = s.target!;
          if (s.age < 0.45) {
            // Explosive snap from blast center into razor-sharp 3D digits!
            final snap = 1.0 - math.exp(-9.5 * step);
            s.position.x += (target.x - s.position.x) * snap;
            s.position.y += (target.y - s.position.y) * snap;
            s.position.z += (target.z - s.position.z) * snap;
          } else if (s.age < 2.45) {
            // Crisp readable hold with delicate shimmer drift
            s.position.y -= 0.14 * step;
            s.position.x += math.sin(s.age * 5.0 + s.twinklePhase) * 0.08 * step;
          } else {
            // Cascading golden willow fall with gentle breeze
            s.velocity.y -= 2.9 * step;
            s.velocity.x += 0.35 * step;
            s.position.addScaled(s.velocity, step);
          }
      }
    }
    _sparks.removeWhere((s) => !s.alive);

    _uploadInstances();
  }

  void _detonate() {
    _flashAge = 0.0;
    onDetonate?.call(_blastCenter.clone());

    // 1. Spherical bomb explosion ring (~110 blazing gold/cyan/amber sparks)
    const bombCount = 110;
    for (var i = 0; i < bombCount; i++) {
      final theta = _rng.nextDouble() * math.pi * 2.0;
      final phi = math.acos(2.0 * _rng.nextDouble() - 1.0);
      final speed = 7.5 + _rng.nextDouble() * 8.5;
      final dir = vm.Vector3(
        math.sin(phi) * math.cos(theta),
        math.cos(phi),
        math.sin(phi) * math.sin(theta),
      );
      final isCyan = i % 5 == 0;
      final color = isCyan
          ? vm.Vector4(0.9, 3.6, 4.5, 1.0)
          : (i % 3 == 0
              ? vm.Vector4(4.6, 2.2, 0.55, 1.0)
              : vm.Vector4(4.8, 3.8, 1.1, 1.0));
      _pushSpark(
        _FireworkSpark(
          kind: _SparkKind.bombRing,
          position: _blastCenter.clone(),
          velocity: dir * speed,
          baseColor: color,
          baseScale: 0.85 + _rng.nextDouble() * 0.45,
          lifetime: 1.45 + _rng.nextDouble() * 0.65,
          twinklePhase: _rng.nextDouble() * math.pi * 2.0,
        ),
      );
    }

    // 2. Dynamic `฿X` sky number firework glyph sparks oriented toward camera!
    for (final g in _pendingGlyphs) {
      final targetPos = _blastCenter +
          _camRight * (g.x * _textHalfWidth) +
          _camUp * (g.y * _textHalfHeight);

      // Vibrant HDR gold -> emerald -> sky-cyan gradient across the digits!
      final vm.Vector4 color;
      if (g.t < 0.45) {
        final u = g.t / 0.45;
        color = vm.Vector4(
          4.8 - 1.6 * u,
          3.8 + 0.6 * u,
          0.9 + 1.3 * u,
          1.0,
        );
      } else {
        final u = (g.t - 0.45) / 0.55;
        color = vm.Vector4(
          3.2 - 2.1 * u,
          4.4 - 0.4 * u,
          2.2 + 2.4 * u,
          1.0,
        );
      }

      _pushSpark(
        _FireworkSpark(
          kind: _SparkKind.glyph,
          position: _blastCenter.clone(),
          velocity: vm.Vector3(
            (_rng.nextDouble() - 0.5) * 0.9,
            -0.35 - _rng.nextDouble() * 0.6,
            (_rng.nextDouble() - 0.5) * 0.9,
          ),
          target: targetPos,
          baseColor: color,
          baseScale: 1.08 + _rng.nextDouble() * 0.25,
          lifetime: 3.9 + _rng.nextDouble() * 0.75,
          twinklePhase: _rng.nextDouble() * math.pi * 2.0,
        ),
      );
    }
  }

  void _pushSpark(_FireworkSpark spark) {
    if (_sparks.length >= _maxSparks) {
      // Drop oldest trail/ring spark first so number glyphs stay intact.
      final idx = _sparks.indexWhere((s) => s.kind != _SparkKind.glyph);
      _sparks.removeAt(idx >= 0 ? idx : 0);
    }
    _sparks.add(spark);
  }

  void _uploadInstances() {
    final activeCount = math.min(_sparks.length, _maxSparks);
    _sparkBatch.updateInstanceTransforms((transforms) {
      for (var i = 0; i < activeCount; i++) {
        final s = _sparks[i];
        final lifeT = (s.age / s.lifetime).clamp(0.0, 1.0);
        final fadeOut = lifeT < 0.72
            ? 1.0
            : (1.0 - (lifeT - 0.72) / 0.28).clamp(0.0, 1.0);
        final twinkle = 0.78 + 0.22 * math.sin(s.age * 16.0 + s.twinklePhase);
        final scale = s.baseScale * fadeOut * twinkle;
        transforms[i].setIdentity();
        transforms[i].setTranslation(s.position);
        transforms[i].scaleByVector3(vm.Vector3.all(scale));
      }
      for (var i = activeCount; i < _maxSparks; i++) {
        transforms[i].setFrom(_hiddenTransform);
      }
    }, recomputeWinding: false);

    for (var i = 0; i < activeCount; i++) {
      final s = _sparks[i];
      final lifeT = (s.age / s.lifetime).clamp(0.0, 1.0);
      final glow = (1.0 - lifeT * 0.45).clamp(0.2, 1.0);
      _sparkBatch.setInstanceColor(
        i,
        vm.Vector4(
          s.baseColor.x * glow,
          s.baseColor.y * glow,
          s.baseColor.z * glow,
          1.0,
        ),
      );
    }
  }
}

/// Growing 3D metallic gold coin / treasure stack beside the island banner,
/// driven directly by `savingsData.progress` (`0% -> 100%`).
class SavingsTreasurePile {
  SavingsTreasurePile({vm.Vector3? origin})
      : root = Node(name: 'savings_treasure_pile') {
    final base = origin ?? vm.Vector3(1.55, 0.0, -1.35);
    root.position = base;

    final goldMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 0.78, 0.18, 1.0)
      ..metallicFactor = 1.0
      ..roughnessFactor = 0.18
      ..emissiveFactor = vm.Vector4(0.18, 0.12, 0.02, 1.0);

    _coinBatch = InstancedMesh(
      geometry: CylinderGeometry(
        bottomRadius: 0.18,
        topRadius: 0.18,
        height: 0.055,
        radialSegments: 16,
      ),
      material: goldMaterial,
      // Single combined frustum cull for the tight 1.5 m coin cluster.
      cullInstances: false,
    );

    final rng = math.Random(108);
    // 7 organic coin stacks clustered around the banner base
    const stackCenters = <(double, double)>[
      (0.0, 0.0),
      (0.40, 0.12),
      (-0.36, 0.18),
      (0.22, -0.34),
      (-0.28, -0.26),
      (0.56, -0.18),
      (-0.08, 0.44),
    ];
    final stackHeights = List<int>.filled(stackCenters.length, 0);

    for (var i = 0; i < maxCoins; i++) {
      final stackIdx = i % stackCenters.length;
      final level = stackHeights[stackIdx]++;
      final (cx, cz) = stackCenters[stackIdx];
      final jitterX = (rng.nextDouble() - 0.5) * 0.04;
      final jitterZ = (rng.nextDouble() - 0.5) * 0.04;
      final yaw = rng.nextDouble() * math.pi * 2.0;
      final tilt = (rng.nextDouble() - 0.5) * 0.06;
      final transform = vm.Matrix4.compose(
        vm.Vector3(cx + jitterX, 0.028 + level * 0.056, cz + jitterZ),
        vm.Quaternion.euler(yaw, tilt, 0.0),
        vm.Vector3.all(1.0),
      );
      _coinTransforms.add(transform);
      _coinBatch.addInstance(_hiddenTransform);
    }

    root.addComponent(InstancedMeshComponent(_coinBatch));
  }

  static const int maxCoins = 49;
  static final vm.Matrix4 _hiddenTransform = vm.Matrix4.diagonal3Values(0, 0, 0);

  final Node root;
  late final InstancedMesh _coinBatch;
  final List<vm.Matrix4> _coinTransforms = <vm.Matrix4>[];
  int _visibleCoins = -1;

  int get visibleCoins => _visibleCoins < 0 ? 0 : _visibleCoins;

  void setProgress(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    final count = (clamped * maxCoins).round().clamp(0, maxCoins);
    if (count == _visibleCoins) return;
    _visibleCoins = count;

    _coinBatch.updateInstanceTransforms((transforms) {
      for (var i = 0; i < maxCoins; i++) {
        if (i < count) {
          transforms[i].setFrom(_coinTransforms[i]);
        } else {
          transforms[i].setFrom(_hiddenTransform);
        }
      }
    }, recomputeWinding: false);
  }
}
