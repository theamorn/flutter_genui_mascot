import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../deck_config.dart';
import '../deck_theme.dart';

/// Official DevFest 2026 `{ DevFest [Vientiane] }` vector lockup matching
/// `docs/presentation_preview/app.js`.
class DevFestLocationLockup extends StatelessWidget {
  const DevFestLocationLockup({
    super.key,
    this.braceColor = DevFestColors.halftoneYellow,
    this.location = kEventLocation,
    this.scale = 1.0,
    this.forceDarkInk = false,
  });

  final Color braceColor;
  final String location;
  final double scale;
  final bool forceDarkInk;

  @override
  Widget build(BuildContext context) {
    final wordmarkColor =
        forceDarkInk ? DevFestColors.black02 : devFestInkColor(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CustomPaint(
          size: Size(20 * scale, 58 * scale),
          painter: _CurlyBracePainter(
            fillColor: braceColor,
            isRight: false,
          ),
        ),
        SizedBox(width: 8 * scale),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'DevFest',
              style: devFestDisplayStyle(
                fontSize: 30 * scale,
                fontWeight: FontWeight.w800,
                color: wordmarkColor,
                height: 1.0,
                letterSpacing: -0.9 * scale,
              ),
            ),
            SizedBox(height: 4 * scale),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14 * scale,
                vertical: 2 * scale,
              ),
              decoration: BoxDecoration(
                color: DevFestColors.pureWhite,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: DevFestColors.black02,
                  width: math.max(1.2, 1.75 * scale),
                ),
              ),
              child: Text(
                location,
                style: devFestMonoStyle(
                  fontSize: 11 * scale,
                  fontWeight: FontWeight.w600,
                  color: DevFestColors.black02,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
        SizedBox(width: 8 * scale),
        CustomPaint(
          size: Size(20 * scale, 58 * scale),
          painter: _CurlyBracePainter(
            fillColor: braceColor,
            isRight: true,
          ),
        ),
      ],
    );
  }
}

class _CurlyBracePainter extends CustomPainter {
  const _CurlyBracePainter({
    required this.fillColor,
    required this.isRight,
  });

  final Color fillColor;
  final bool isRight;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 22.0;
    final sy = size.height / 64.0;
    canvas.save();
    canvas.scale(sx, sy);
    if (isRight) {
      canvas.translate(22, 0);
      canvas.scale(-1, 1);
    }

    final path = Path()
      ..moveTo(19, 4)
      ..lineTo(13, 4)
      ..cubicTo(9, 4, 7, 6.5, 7, 11)
      ..lineTo(7, 24)
      ..cubicTo(7, 27.5, 5, 29.5, 2, 31)
      ..lineTo(2, 33)
      ..cubicTo(5, 34.5, 7, 36.5, 7, 40)
      ..lineTo(7, 53)
      ..cubicTo(7, 57.5, 9, 60, 13, 60)
      ..lineTo(19, 60)
      ..lineTo(19, 52)
      ..lineTo(15, 52)
      ..cubicTo(14, 52, 13.5, 51.3, 13.5, 50)
      ..lineTo(13.5, 38)
      ..cubicTo(13.5, 34.5, 12, 33, 9.5, 32)
      ..cubicTo(12, 31, 13.5, 29.5, 13.5, 26)
      ..lineTo(13.5, 14)
      ..cubicTo(13.5, 12.7, 14, 12, 15, 12)
      ..lineTo(19, 12)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = DevFestColors.black02
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CurlyBracePainter oldDelegate) =>
      oldDelegate.fillColor != fillColor || oldDelegate.isRight != isRight;
}

/// Official 4-color outlined `<>` Google Developer Groups emblem.
class GdgLogoLockup extends StatelessWidget {
  const GdgLogoLockup({
    super.key,
    this.compact = false,
    this.forceDarkInk = false,
  });

  final bool compact;
  final bool forceDarkInk;

  @override
  Widget build(BuildContext context) {
    final textColor =
        forceDarkInk ? DevFestColors.black02 : devFestInkColor(context);
    final scale = compact ? 0.68 : 1.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(52 * scale, 28 * scale),
          painter: const _GdgEmblemPainter(),
        ),
        SizedBox(width: compact ? 6 : 10),
        if (compact)
          Text(
            'GDG $kEventLocation',
            style: devFestDisplayStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: textColor,
              height: 1.1,
              letterSpacing: -0.1,
            ),
          )
        else
          Text(
            'Google\nDeveloper\nGroups',
            style: devFestDisplayStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
              height: 1.15,
              letterSpacing: -0.1,
            ),
          ),
      ],
    );
  }
}

class _GdgEmblemPainter extends CustomPainter {
  const _GdgEmblemPainter();

  void _drawBar(
    Canvas canvas, {
    required double x,
    required double y,
    required double angleDeg,
    required Color fill,
  }) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angleDeg * math.pi / 180.0);
    final rrect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 22, 9),
      const Radius.circular(4.5),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = DevFestColors.black02
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 58.0, size.height / 32.0);
    _drawBar(canvas, x: 4, y: 13, angleDeg: -38, fill: DevFestColors.red);
    _drawBar(canvas, x: 9, y: 11, angleDeg: 38, fill: DevFestColors.blue);
    _drawBar(canvas, x: 33, y: 21, angleDeg: -38, fill: DevFestColors.yellow);
    _drawBar(canvas, x: 38, y: 2, angleDeg: 38, fill: DevFestColors.green);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GdgEmblemPainter oldDelegate) => false;
}

/// Signature DevFest 2026 rounded card with optional bottom-right folder notch
/// cradling the GDG logo, optional hard bottom shadow, or dashed muted border.
class DevFestNotchedCard extends StatelessWidget {
  const DevFestNotchedCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 2.0,
    this.borderRadius = 26.0,
    this.padding,
    this.showGdgNotch = false,
    this.notchBackgroundColor,
    this.hardShadow = false,
    this.dashed = false,
  });

  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool showGdgNotch;
  final Color? notchBackgroundColor;
  final bool hardShadow;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? devFestCardColor(context);
    final border = borderColor ?? devFestBorderColor(context);
    final notchBg = notchBackgroundColor ?? devFestCanvasColor(context);

    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (showGdgNotch) {
      content = Stack(
        fit: StackFit.passthrough,
        children: [
          content,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
              decoration: BoxDecoration(
                color: notchBg,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22),
                ),
                border: Border(
                  top: BorderSide(color: border, width: borderWidth),
                  left: BorderSide(color: border, width: borderWidth),
                ),
              ),
              child: const GdgLogoLockup(),
            ),
          ),
        ],
      );
    }

    if (dashed) {
      return CustomPaint(
        painter: _DashedRRectPainter(
          color: border,
          strokeWidth: borderWidth,
          radius: borderRadius,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: ColoredBox(color: bg, child: content),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: borderWidth),
        boxShadow: hardShadow
            ? const [
                BoxShadow(
                  color: DevFestColors.black02,
                  offset: Offset(0, 6),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          math.max(0, borderRadius - borderWidth),
        ),
        child: content,
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  final Color color;
  final double strokeWidth;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    const dashLen = 8.0;
    const gapLen = 6.0;
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.radius != radius;
}

/// Official DevFest 2026 rounded monospace pill sticker.
class DevFestPill extends StatelessWidget {
  const DevFestPill({
    super.key,
    required this.label,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.fontSize = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.hardShadow = false,
    this.useDisplayFont = false,
  });

  final String label;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final bool hardShadow;
  final bool useDisplayFont;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? devFestCardColor(context);
    final fg = textColor ??
        (backgroundColor != null
            ? DevFestColors.black02
            : devFestInkColor(context));
    final border = borderColor ??
        (backgroundColor != null
            ? DevFestColors.black02
            : devFestBorderColor(context));

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 2),
        boxShadow: hardShadow
            ? const [
                BoxShadow(
                  color: DevFestColors.black02,
                  offset: Offset(0, 4),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: Text(
        label,
        style: useDisplayFont
            ? devFestDisplayStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: fg,
                height: 1.15,
                letterSpacing: -0.3,
              )
            : devFestMonoStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: fg,
                height: 1.2,
                letterSpacing: 0.2,
              ),
      ),
    );
  }
}

/// Tactile DevFest 2026 pill button with hard `#1E1E1E` bottom offset shadow.
class DevFestButton extends StatelessWidget {
  const DevFestButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.backgroundColor = DevFestColors.pastelYellow,
    this.textColor = DevFestColors.black02,
    this.fontSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    this.mono = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color textColor;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final bool mono;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: expand ? double.infinity : null,
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: DevFestColors.black02, width: 2),
            boxShadow: const [
              BoxShadow(
                color: DevFestColors.black02,
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          alignment: expand ? Alignment.center : null,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: mono
                ? devFestMonoStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    height: 1.2,
                  )
                : devFestDisplayStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1.15,
                    letterSpacing: -0.2,
                  ),
          ),
        ),
      ),
    );
    return button;
  }
}

/// Row of bordered DevFest accent dots.
class DevFestThreeDots extends StatelessWidget {
  const DevFestThreeDots({
    super.key,
    this.colors = const <Color>[
      DevFestColors.halftoneBlue,
      DevFestColors.halftoneYellow,
      DevFestColors.halftoneGreen,
    ],
    this.dotSize = 20,
    this.spacing = 14,
  });

  final List<Color> colors;
  final double dotSize;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < colors.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              color: colors[i],
              shape: BoxShape.circle,
              border: Border.all(color: DevFestColors.black02, width: 2),
            ),
          ),
        ],
      ],
    );
  }
}

/// Monoline wireframe globe motif (Slide 1).
class DevFestMonolineGlobe extends StatelessWidget {
  const DevFestMonolineGlobe({
    super.key,
    this.size = 46,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final stroke = color ?? devFestInkColor(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _GlobePainter(color: stroke),
    );
  }
}

class _GlobePainter extends CustomPainter {
  const _GlobePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48.0, size.height / 48.0);
    final outerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final meridianPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final latPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(const Offset(24, 24), 20, outerPaint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(24, 24), width: 20, height: 40),
      meridianPaint,
    );
    canvas.drawLine(const Offset(4, 24), const Offset(44, 24), latPaint);
    canvas.drawLine(const Offset(7, 14), const Offset(41, 14), latPaint);
    canvas.drawLine(const Offset(7, 34), const Offset(41, 34), latPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlobePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 8-point monoline starburst motif (Slides 5 & 17).
class DevFestMonolineStarburst extends StatelessWidget {
  const DevFestMonolineStarburst({
    super.key,
    this.size = 150,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final stroke = color ?? devFestInkColor(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _StarburstPainter(color: stroke),
    );
  }
}

class _StarburstPainter extends CustomPainter {
  const _StarburstPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 160.0, size.height / 160.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(80, 12), const Offset(80, 148), paint);
    canvas.drawLine(const Offset(12, 80), const Offset(148, 80), paint);
    canvas.drawLine(const Offset(32, 32), const Offset(128, 128), paint);
    canvas.drawLine(const Offset(128, 32), const Offset(32, 128), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StarburstPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Monoline curved right arrow motif (Slide 1).
class DevFestMonolineArrow extends StatelessWidget {
  const DevFestMonolineArrow({
    super.key,
    this.width = 72,
    this.height = 26,
    this.color,
  });

  final double width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final stroke = color ?? devFestInkColor(context);
    return CustomPaint(
      size: Size(width, height),
      painter: _ArrowPainter(color: stroke),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 72.0, size.height / 26.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(2, 13)
      ..lineTo(66, 13)
      ..moveTo(54, 4)
      ..cubicTo(58, 9, 62, 12, 67, 13)
      ..cubicTo(62, 14, 58, 17, 54, 22);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Official DevFest 2026 `( ( (` / `) ) )` scalloped bracket frame (Slides 5 & 17).
class DevFestScallopedFrame extends StatelessWidget {
  const DevFestScallopedFrame({
    super.key,
    required this.child,
    this.strokeColor,
    this.gap = 24,
  });

  final Widget child;
  final Color? strokeColor;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final color = strokeColor ?? devFestInkColor(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 34,
          child: CustomPaint(
            painter: _ScallopPainter(color: color, isRight: false),
          ),
        ),
        SizedBox(width: gap),
        Expanded(child: child),
        SizedBox(width: gap),
        SizedBox(
          width: 34,
          child: CustomPaint(
            painter: _ScallopPainter(color: color, isRight: true),
          ),
        ),
      ],
    );
  }
}

class _ScallopPainter extends CustomPainter {
  const _ScallopPainter({required this.color, required this.isRight});
  final Color color;
  final bool isRight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    const lobes = 6;
    const padY = 6.0;
    final usableH = math.max(12.0, size.height - padY * 2);
    final step = usableH / lobes;
    final outerX = isRight ? 6.0 : size.width - 6.0;
    final ctrlX = isRight ? size.width - 6.0 : 6.0;

    final path = Path()..moveTo(outerX, padY);
    for (var i = 0; i < lobes; i++) {
      final y0 = padY + i * step;
      final y1 = y0 + step;
      path.cubicTo(ctrlX, y0, ctrlX, y1, outerX, y1);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ScallopPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isRight != isRight;
}

/// Live Demo dark stage bezel framed in DevFest 2026 border + pastel folder tab.
class DemoStageFrame extends StatelessWidget {
  const DemoStageFrame({
    super.key,
    required this.tabLabel,
    required this.child,
    this.tabColor = DevFestColors.pastelBlue,
    this.stageBackgroundColor = DevFestColors.stageBg,
    this.onTabTap,
    this.tabKey,
    this.trailingHeader,
    this.padding = EdgeInsets.zero,
  });

  final String tabLabel;
  final Widget child;
  final Color tabColor;
  final Color stageBackgroundColor;
  final VoidCallback? onTabTap;
  final Key? tabKey;
  final Widget? trailingHeader;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final borderColor = devFestBorderColor(context);

    final tabWidget = Container(
      key: tabKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: tabColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
        border: const Border(
          top: BorderSide(color: DevFestColors.black02, width: 2),
          left: BorderSide(color: DevFestColors.black02, width: 2),
          right: BorderSide(color: DevFestColors.black02, width: 2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              shape: BoxShape.circle,
              border: Border.all(color: DevFestColors.black02, width: 1.5),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tabLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: devFestMonoStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: DevFestColors.black02,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                flex: 3,
                child: onTabTap != null
                    ? MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: onTabTap,
                          child: tabWidget,
                        ),
                      )
                    : tabWidget,
              ),
              if (trailingHeader != null) ...[
                const SizedBox(width: 10),
                Flexible(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailingHeader!,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: stageBackgroundColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: borderColor, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x240F172A),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21.5),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ],
    );
  }
}

/// Minimal bottom-right slide number pill ONLY (`02 / 18` … `17 / 18`).
/// Intentionally omits any repeated event or speaker footer text.
class DevFestSlideNumberPill extends StatelessWidget {
  const DevFestSlideNumberPill({
    super.key,
    required this.slideNumber,
    this.totalSlides = kTotalSlides,
  });

  final int slideNumber;
  final int totalSlides;

  @override
  Widget build(BuildContext context) {
    final label =
        '${slideNumber.toString().padLeft(2, '0')} / $totalSlides';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
      decoration: BoxDecoration(
        color: devFestCardColor(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: devFestBorderColor(context), width: 1.5),
      ),
      child: Text(
        label,
        style: devFestMonoStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: devFestInkColor(context),
          height: 1.2,
        ),
      ),
    );
  }
}

/// Keyword-only DevFest bullet list matching `styles.css .bullet-list`.
class DevFestBulletList extends StatelessWidget {
  const DevFestBulletList({
    super.key,
    required this.items,
    this.fontSize = 21,
    this.spacing = 16,
  });

  final List<({String text, Color dotColor})> items;
  final double fontSize;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final ink = devFestInkColor(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 11,
                height: 11,
                margin: EdgeInsets.only(top: fontSize * 0.36),
                decoration: BoxDecoration(
                  color: items[i].dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: DevFestColors.black02, width: 2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  items[i].text,
                  style: devFestDisplayStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    height: 1.32,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Standard DevFest 2026 slide canvas with responsive padding and optional
/// minimal bottom-right `XX / 18` pill (shown on Slides 2–17, hidden on 1 & 18).
class DevFestSlideCanvas extends StatelessWidget {
  const DevFestSlideCanvas({
    super.key,
    required this.child,
    this.slideNumber,
    this.backgroundColor,
    this.padding,
  });

  final Widget child;
  final int? slideNumber;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? devFestCanvasColor(context);
    return ColoredBox(
      color: bg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 760;
          final effectivePadding = padding ??
              EdgeInsets.fromLTRB(
                48,
                isCompact ? 28 : 38,
                48,
                slideNumber != null ? (isCompact ? 46 : 54) : 34,
              );
          return Stack(
            fit: StackFit.expand,
            children: [
              Padding(padding: effectivePadding, child: child),
              if (slideNumber != null)
                Positioned(
                  right: 48,
                  bottom: 14,
                  child: IgnorePointer(
                    child: DevFestSlideNumberPill(slideNumber: slideNumber!),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
