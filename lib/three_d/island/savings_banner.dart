import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'render/flagpole.dart';
import 'render/wind.dart';

/// Compiled material for the dynamic savings cloth banner.
const String kSavingsBannerFmat = 'assets/materials/savings_banner.fmat';

/// Live GenUI savings state rendered onto the waving 3D cloth banner on the
/// Savings Island and used to select the island's initial lighting mood.
class SavingsIslandData {
  const SavingsIslandData({
    this.goalName = 'PHUKET TRIP',
    this.savedAmount = 12000,
    this.targetAmount = 20000,
    this.message = 'CONGRATZ! 🎉',
  });

  final String goalName;
  final double savedAmount;
  final double targetAmount;
  final String message;

  double get progress =>
      targetAmount <= 0 ? 1.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  int get percent => (progress * 100).round();

  /// Suggests an island lighting time-of-day (0..24h) driven by savings ratio:
  /// - >= 75%: warm golden sunset paradise (17.2h)
  /// - 40%..74%: bright sunny tropical morning (10.5h)
  /// - < 40%: atmospheric twilight (18.4h)
  double get moodTimeOfDay {
    final p = progress;
    if (p >= 0.75) return 17.2;
    if (p >= 0.40) return 10.5;
    return 18.4;
  }

  String get moodLabel {
    final p = progress;
    if (p >= 0.75) return 'Golden Sunset Paradise';
    if (p >= 0.40) return 'Sunny Island Breeze';
    return 'Twilight Focus Camp';
  }

  static String formatBaht(double amount) {
    final rounded = amount.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final fromRight = rounded.length - i;
      if (i > 0 && fromRight % 3 == 0) buf.write(',');
      buf.write(rounded[i]);
    }
    return '฿$buf';
  }

  String get headlineText =>
      'SAVING ${formatBaht(savedAmount)} / ${formatBaht(targetAmount)}';

  String get fireworkNumberText => formatBaht(savedAmount);

  bool get isCelebrationTier => progress > 0.75;

  SavingsIslandData copyWith({
    String? goalName,
    double? savedAmount,
    double? targetAmount,
    String? message,
  }) {
    return SavingsIslandData(
      goalName: goalName ?? this.goalName,
      savedAmount: savedAmount ?? this.savedAmount,
      targetAmount: targetAmount ?? this.targetAmount,
      message: message ?? this.message,
    );
  }
}

/// A prominent waving 3D cloth banner on a tall flagpole whose GPU texture is
/// dynamically rasterized from [SavingsIslandData] via `ui.Picture` →
/// `ui.Image` → RGBA bytes → `Texture2D.fromData(...)`.
class SavingsClothBanner {
  SavingsClothBanner._(this.root, this._material, this._texture);

  final Node root;
  final PreprocessedMaterial _material;
  Texture2D _texture;
  int _updateSerial = 0;

  /// Texture handle retained so the GPU resource stays alive with the banner.
  Texture2D get texture => _texture;

  /// Re-rasterizes the cloth banner live when the user drags the savings slider.
  Future<void> updateData(SavingsIslandData data) async {
    final serial = ++_updateSerial;
    final nextTexture = await _renderBannerTexture(data);
    if (serial != _updateSerial) return;
    _texture = nextTexture;
    _material.parameters.setTexture(
      'banner_tex',
      nextTexture.gpuTexture,
      sampler: nextTexture.sampledSampler,
    );
    // Boost cloth glow slightly when celebration tier (>75%) is unlocked.
    _material.parameters.setVec4(
      'flag',
      vm.Vector4(3.0, data.isCelebrationTier ? 0.34 : 0.22, 0.0, 0.0),
    );
  }

  static Future<SavingsClothBanner> build({
    required SavingsIslandData data,
    String name = 'savings_banner',
    double poleHeight = 4.6,
    double bannerLength = 3.0,
    double bannerHeight = 1.5,
  }) async {
    final material = await loadFmatMaterial(kSavingsBannerFmat);
    material.parameters
      ..setVec4('flag', vm.Vector4(bannerLength, 0.22, 0.0, 0.0))
      ..setVec4('tint', vm.Vector4(1.0, 1.0, 1.0, 1.0));

    final bannerTexture = await _renderBannerTexture(data);
    material.parameters.setTexture(
      'banner_tex',
      bannerTexture.gpuTexture,
      sampler: bannerTexture.sampledSampler,
    );

    final poleMetal = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.84, 0.86, 0.90, 1.0)
      ..metallicFactor = 0.95
      ..roughnessFactor = 0.28;
    final goldMetal = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.78, 0.22, 1.0)
      ..metallicFactor = 0.95
      ..roughnessFactor = 0.22;

    final root = Node(name: name)
      ..add(
        Node(
          name: '${name}_base',
          mesh: Mesh(
            CylinderGeometry(
              bottomRadius: 0.22,
              topRadius: 0.14,
              height: 0.22,
              radialSegments: 16,
            ),
            poleMetal,
          ),
        )
          ..position = vm.Vector3(0, 0.11, 0)
          ..shadowStatic = true,
      )
      ..add(
        Node(
          name: '${name}_pole',
          mesh: Mesh(
            CylinderGeometry(
              bottomRadius: 0.06,
              topRadius: 0.042,
              height: poleHeight - 0.22,
              radialSegments: 12,
            ),
            poleMetal,
          ),
        )
          ..position = vm.Vector3(0, 0.22 + (poleHeight - 0.22) / 2, 0)
          ..shadowStatic = true,
      )
      ..add(
        Node(
          name: '${name}_finial',
          mesh: Mesh(SphereGeometry(radius: 0.11), goldMetal),
        )
          ..position = vm.Vector3(0, poleHeight + 0.08, 0)
          ..shadowStatic = true,
      )
      ..add(
        Node(
          name: '${name}_cloth',
          mesh: Mesh(
            Flagpole.flagGrid(
              length: bannerLength,
              height: bannerHeight,
              columns: 28,
              rows: 14,
            ),
            material,
          ),
        )
          ..position = vm.Vector3(0, poleHeight - 0.08, 0)
          ..frustumCulled = false,
      );

    return SavingsClothBanner._(root, material, bannerTexture);
  }

  /// Updates the cloth shader's wind vector & clock every frame.
  void apply(Wind wind) =>
      _material.parameters.setVec4('wind', wind.shaderParams);

  /// Rasterizes the live savings goal, progress bar, and celebratory message
  /// into an RGBA8 GPU texture via [Texture2D.fromData].
  static Future<Texture2D> _renderBannerTexture(
    SavingsIslandData data, {
    int width = 1024,
    int height = 512,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );
    final rect = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

    // Rich celebratory royal-navy -> sapphire -> emerald cloth backdrop
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF0F172A),
          Color(0xFF1E3A8A),
          Color(0xFF047857),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Subtle diagonal gold ribbon sheen
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          const Color(0x44FBBF24),
          const Color(0x00FBBF24),
          const Color(0x2834D399),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sheenPaint);

    // Double gold banner frame
    final outerFrame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..color = const Color(0xFFFBBF24);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(20), const Radius.circular(24)),
      outerFrame,
    );
    final innerFrame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x88FDE68A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(38), const Radius.circular(16)),
      innerFrame,
    );

    // Top goal pill
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(width / 2, 92), width: 460, height: 58),
      const Radius.circular(29),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = const Color(0x40FFFFFF),
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xBBFDE68A),
    );

    _drawCenteredText(
      canvas,
      '★  ${data.goalName.toUpperCase()}  ★',
      Offset(width / 2, 92),
      const TextStyle(
        color: Color(0xFFFEF08A),
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: 3.0,
      ),
      maxWidth: 440,
    );

    // Hero live savings headline
    _drawCenteredText(
      canvas,
      data.headlineText,
      Offset(width / 2, 206),
      const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 54,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
        shadows: [
          Shadow(color: Color(0xCC000000), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      maxWidth: width - 110.0,
    );

    // Progress bar track + emerald/gold fill
    const barLeft = 110.0;
    const barTop = 278.0;
    final barWidth = width - barLeft * 2;
    const barHeight = 46.0;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(barLeft, barTop, barWidth, barHeight),
      const Radius.circular(23),
    );
    canvas.drawRRect(trackRect, Paint()..color = const Color(0x660F172A));

    final fillWidth = (barWidth * data.progress).clamp(32.0, barWidth);
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(barLeft, barTop, fillWidth, barHeight),
      const Radius.circular(23),
    );
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF10B981), Color(0xFF34D399), Color(0xFFFBBF24)],
      ).createShader(Rect.fromLTWH(barLeft, barTop, barWidth, barHeight));
    canvas.drawRRect(fillRect, fillPaint);

    canvas.drawRRect(
      trackRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xCCFFFFFF),
    );

    _drawCenteredText(
      canvas,
      '${data.percent}% REACHED',
      Offset(width / 2, barTop + barHeight / 2),
      const TextStyle(
        color: Color(0xFF0F172A),
        fontSize: 24,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
      maxWidth: barWidth - 24,
    );

    // Celebratory bottom message
    _drawCenteredText(
      canvas,
      data.message.toUpperCase(),
      Offset(width / 2, 404),
      const TextStyle(
        color: Color(0xFFFDE047),
        fontSize: 56,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.0,
        shadows: [
          Shadow(color: Color(0xCC000000), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      maxWidth: width - 110.0,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final byteData = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to rasterize SavingsClothBanner RGBA bytes.');
    }
    final rgba = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return Texture2D.fromData(
      rgba,
      width,
      height,
      format: DataTextureFormat.rgba8,
      sampling: const TextureSampling(mipmaps: false),
    );
  }

  static void _drawCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style, {
    required double maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
    painter.dispose();
  }
}
