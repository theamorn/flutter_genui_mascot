import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vector_math/vector_math_64.dart' as vm64;

import 'holo_card_game.dart';

/// The holographic badge rendered from Verlet lanyard physics pose with 3D
/// perspective and thin-film interference foil shader (`holo_foil.glsl`).
class HoloBadge extends PositionComponent
    with HasGameReference<HoloCardGame>, DragCallbacks, TapCallbacks {
  HoloBadge() : super(priority: 2);

  static const _uSize = 0;
  static const _uTime = 2;
  static const _uTilt = 3;
  static const _uShine = 5;
  static const _uClaimed = 6;
  static const _uFace = 7;

  final Paint _foil = Paint();
  final Paint _shadow = Paint()
    ..color = const Color(0x73000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
  final Paint _ring = Paint()..style = PaintingStyle.stroke;
  final Vector2 _finger = Vector2.zero();

  static const _legible = [Shadow(color: Color(0x99000000), blurRadius: 8)];

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size;
  }

  @override
  bool containsLocalPoint(Vector2 point) =>
      game.physics.hitTest(vm.Vector2(point.x, point.y));

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _finger.setFrom(event.localPosition);
    game.grab(_finger);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    _finger.add(event.localDelta);
    game.dragTo(_finger);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    game.release(event.velocity);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    game.release(Vector2.zero());
  }

  @override
  void onTapUp(TapUpEvent event) => game.tapBadge();

  @override
  void render(Canvas canvas) {
    final physics = game.physics;
    final pose = physics.pose;
    final width = physics.config.cardWidth;
    final height = physics.config.cardHeight;
    final s = game.visualScale;
    final yaw = game.spin.yaw;
    final lean = (game.scrollProgress * 0.25 + pose.angularVelocity * 0.04)
        .clamp(-0.6, 0.6);
    final backFacing = math.cos(yaw) < 0;
    final card = Rect.fromLTWH(0, 0, width, height);

    canvas.save();
    canvas.translate(pose.center.x, pose.center.y);
    canvas.rotate(pose.angle);

    final shadowWidth = width * math.max(math.cos(yaw).abs(), 0.04);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, 12 * s),
          width: shadowWidth,
          height: height,
        ),
        Radius.circular(math.min(height * 0.1, shadowWidth / 2)),
      ),
      _shadow,
    );

    canvas.transform(
      (vm64.Matrix4.identity()
            ..setEntry(3, 2, 0.0015 / s)
            ..rotateX(lean)
            ..rotateY(yaw))
          .storage,
    );
    if (backFacing) canvas.scale(-1, 1);
    canvas.translate(-width / 2, -height / 2);

    final shader = game.foilShader;
    if (shader != null) {
      shader
        ..setFloat(_uSize, width)
        ..setFloat(_uSize + 1, height)
        ..setFloat(_uTime, game.elapsed)
        ..setFloat(_uTilt, math.sin(yaw))
        ..setFloat(_uTilt + 1, lean)
        ..setFloat(_uShine, game.shine)
        ..setFloat(_uClaimed, game.claimedAmount)
        ..setFloat(_uFace, backFacing ? 1 : 0);
      _foil.shader = shader;
      canvas.drawRect(card, _foil);
    } else {
      final fallbackPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: game.claimed
              ? const [Color(0xFFF59E0B), Color(0xFFB45309)]
              : const [Color(0xFF4F46E5), Color(0xFF06B6D4), Color(0xFF9333EA)],
        ).createShader(card);
      canvas.drawRRect(
        RRect.fromRectAndRadius(card, Radius.circular(height * 0.1)),
        fallbackPaint,
      );
    }
    _drawLabels(canvas, width, height, s, backFacing: backFacing);
    canvas.restore();

    _ring
      ..strokeWidth = 2.4 * s
      ..color = Color.lerp(
        const Color(0xFFD9DCE6),
        const Color(0xFFFFD27A),
        game.claimedAmount,
      )!;
    canvas.drawCircle(Offset(pose.hole.x, pose.hole.y), 5.5 * s, _ring);
  }

  void _drawLabels(
    Canvas canvas,
    double width,
    double height,
    double s, {
    required bool backFacing,
  }) {
    final inset = 15.0 * s;
    final small = TextStyle(
      color: const Color(0xE6FFFFFF),
      fontSize: 10.5 * s,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.8 * s,
      shadows: _legible,
    );
    final big = TextStyle(
      color: const Color(0xFFFFFFFF),
      fontSize: 30 * s,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5 * s,
      shadows: _legible,
    );

    if (!backFacing) {
      _text(canvas, game.title.toUpperCase(), small, Offset(inset, 24 * s));
      _text(canvas, game.rewardAmount, big, Offset(inset, 42 * s));
      _text(
        canvas,
        game.claimed ? '✓ BONUS CLAIMED' : 'TAP TO CLAIM REWARD',
        small.copyWith(fontSize: 8.5 * s, letterSpacing: 1.3 * s),
        Offset(inset, height - 22 * s),
      );
    } else if (game.claimed) {
      _text(canvas, 'REWARD CODE', small, Offset(inset, 24 * s));
      _text(
        canvas,
        '${game.promoCode} ✓',
        big.copyWith(fontSize: 22 * s),
        Offset(inset, 48 * s),
      );
      _text(
        canvas,
        '${game.rewardAmount} UNLOCKED',
        small.copyWith(fontSize: 8.5 * s),
        Offset(inset, height - 22 * s),
      );
    } else {
      _text(
        canvas,
        game.backBrand,
        big.copyWith(fontSize: 22 * s, letterSpacing: 3.5 * s),
        Offset(inset, 44 * s),
      );
      _text(canvas, 'HOLO REWARD PASS', small, Offset(inset, height - 26 * s));
    }
  }

  void _text(Canvas canvas, String text, TextStyle style, Offset at) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }
}
