import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

// Local banking palette matching lib/catalog.dart without exporting colliding names.
const Color _kBankPrimary = Color(0xFF1D4ED8);
const Color _kBankNavy = Color(0xFF0F172A);
const Color _kBankSlate = Color(0xFF64748B);
const Color _kBankBorder = Color(0xFFE2E8F0);
const Color _kBankSurfaceSubtle = Color(0xFFF8FAFC);
const Color _kBankEmerald = Color(0xFF059669);
const Color _kBankCrimson = Color(0xFFDC2626);

/// Data model representing a single holding inside [PortfolioAllocationDonut].
class PortfolioSlice {
  final String name;
  final String ticker;
  final double value;
  final double changePercent;
  final Color color;

  const PortfolioSlice({
    required this.name,
    required this.ticker,
    required this.value,
    required this.changePercent,
    required this.color,
  });
}

/// Compact glowing mini sparkline curve with gradient fill and glowing end-dot.
class StockSparkline extends StatefulWidget {
  final List<double> points;
  final bool isPositive;
  final double width;
  final double height;

  const StockSparkline({
    super.key,
    required this.points,
    required this.isPositive,
    this.width = 68,
    this.height = 32,
  });

  @override
  State<StockSparkline> createState() => _StockSparklineState();
}

class _StockSparklineState extends State<StockSparkline>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _anim = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant StockSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points ||
        oldWidget.isPositive != widget.isPositive) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = widget.isPositive ? _kBankEmerald : _kBankCrimson;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          return CustomPaint(
            size: Size(widget.width, widget.height),
            painter: _StockSparklinePainter(
              points: widget.points,
              color: accentColor,
              progress: _anim.value,
            ),
          );
        },
      ),
    );
  }
}

class _StockSparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;
  final double progress;

  const _StockSparklinePainter({
    required this.points,
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const padX = 5.0;
    const padY = 5.0;
    final drawWidth = math.max(1.0, size.width - padX * 2);
    final drawHeight = math.max(1.0, size.height - padY * 2);

    if (points.length == 1) {
      final center = Offset(size.width / 2, size.height / 2);
      canvas.drawCircle(center, 5, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(center, 2.5, Paint()..color = color);
      return;
    }

    double minVal = points.first;
    double maxVal = points.first;
    for (final p in points) {
      if (p < minVal) minVal = p;
      if (p > maxVal) maxVal = p;
    }
    final range = maxVal - minVal;

    final offsets = List<Offset>.generate(points.length, (i) {
      final tX = i / (points.length - 1);
      final tY = range == 0 ? 0.5 : (points[i] - minVal) / range;
      return Offset(
        padX + tX * drawWidth,
        padY + (1.0 - tY) * drawHeight,
      );
    });

    final spline = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = i > 0 ? offsets[i - 1] : offsets[i];
      final p1 = offsets[i];
      final p2 = offsets[i + 1];
      final p3 = i + 2 < offsets.length ? offsets[i + 2] : offsets[i + 1];

      final cp1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6.0,
        (p1.dy + (p2.dy - p0.dy) / 6.0).clamp(padY * 0.5, size.height - padY * 0.5),
      );
      final cp2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6.0,
        (p2.dy - (p3.dy - p1.dy) / 6.0).clamp(padY * 0.5, size.height - padY * 0.5),
      );
      spline.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }

    final clipRight = padX + drawWidth * progress;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, clipRight + 6, size.height));

    // Gradient fill underneath the sparkline
    final fillPath = Path.from(spline)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // Subtle glow stroke
    canvas.drawPath(
      spline,
      Paint()
        ..color = color.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );

    // Crisp foreground stroke
    canvas.drawPath(
      spline,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.restore();

    // Glowing end-dot once sweep approaches completion
    if (progress > 0.85) {
      final dotAlpha = ((progress - 0.85) / 0.15).clamp(0.0, 1.0);
      final end = offsets.last;
      canvas.drawCircle(
        end,
        5.5,
        Paint()..color = color.withValues(alpha: 0.25 * dotAlpha),
      );
      canvas.drawCircle(
        end,
        3.1,
        Paint()..color = Colors.white.withValues(alpha: dotAlpha),
      );
      canvas.drawCircle(
        end,
        2.2,
        Paint()..color = color.withValues(alpha: dotAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StockSparklinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.color != color ||
        oldDelegate.progress != progress;
  }
}

/// Animated interactive portfolio allocation donut chart with tap-to-select
/// slice expansion, center detail readout, and compact legend pills.
class PortfolioAllocationDonut extends StatefulWidget {
  final List<PortfolioSlice> slices;

  const PortfolioAllocationDonut({
    super.key,
    required this.slices,
  });

  @override
  State<PortfolioAllocationDonut> createState() =>
      _PortfolioAllocationDonutState();
}

class _PortfolioAllocationDonutState extends State<PortfolioAllocationDonut>
    with TickerProviderStateMixin {
  late AnimationController _sweepController;
  late Animation<double> _sweepAnim;
  late AnimationController _selectController;
  late Animation<double> _selectAnim;

  int? _selectedIndex;

  List<PortfolioSlice> get _validSlices =>
      widget.slices.where((s) => s.value > 0).toList(growable: false);

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _sweepAnim = CurvedAnimation(
      parent: _sweepController,
      curve: Curves.easeOutCubic,
    );

    _selectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _selectAnim = CurvedAnimation(
      parent: _selectController,
      curve: Curves.easeOutBack,
    );

    _sweepController.forward();
  }

  @override
  void didUpdateWidget(covariant PortfolioAllocationDonut oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slices != widget.slices) {
      if (_selectedIndex != null && _selectedIndex! >= _validSlices.length) {
        _selectedIndex = null;
      }
      _sweepController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _sweepController.dispose();
    _selectController.dispose();
    super.dispose();
  }

  void _toggleSlice(int? index) {
    setState(() {
      if (index == null || _selectedIndex == index) {
        _selectedIndex = null;
      } else {
        _selectedIndex = index;
      }
    });
    _selectController.forward(from: 0.0);
  }

  void _handleDonutTap(Offset localPosition, double donutSize) {
    final slices = _validSlices;
    if (slices.isEmpty) return;

    final center = Offset(donutSize / 2, donutSize / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);

    final outerRadius = donutSize / 2 - 8;
    final innerRadius = outerRadius - 32;

    // Tapping inside center hole clears selection back to portfolio total.
    if (distance < innerRadius) {
      _toggleSlice(null);
      return;
    }
    if (distance > outerRadius + 10) return;

    // Normalize angle starting from -pi/2 (12 o'clock) clockwise [0, 2*pi).
    double angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    final total = slices.fold<double>(0.0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    double cursor = 0.0;
    for (int i = 0; i < slices.length; i++) {
      final sweep = (slices[i].value / total) * 2 * math.pi;
      if (angle >= cursor && angle <= cursor + sweep) {
        _toggleSlice(i);
        return;
      }
      cursor += sweep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final slices = _validSlices;
    if (slices.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _kBankSurfaceSubtle,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kBankBorder),
        ),
        child: const Center(
          child: Text(
            'No portfolio holdings to display',
            style: TextStyle(
              color: _kBankSlate,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    final totalValue = slices.fold<double>(0.0, (sum, s) => sum + s.value);
    final weightedChange = totalValue > 0
        ? slices.fold<double>(
              0.0,
              (sum, s) => sum + s.changePercent * (s.value / totalValue),
            )
        : 0.0;
    final selectedSlice =
        (_selectedIndex != null && _selectedIndex! < slices.length)
            ? slices[_selectedIndex!]
            : null;

    const donutSize = 184.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Interactive Donut + Center Hole Readout ──
        Center(
          child: SizedBox(
            width: donutSize,
            height: donutSize,
            child: GestureDetector(
              key: const ValueKey('portfolio_donut_canvas'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  _handleDonutTap(details.localPosition, donutSize),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([_sweepAnim, _selectAnim]),
                    builder: (context, _) {
                      return CustomPaint(
                        size: const Size(donutSize, donutSize),
                        painter: _PortfolioDonutPainter(
                          slices: slices,
                          totalValue: totalValue,
                          selectedIndex: _selectedIndex,
                          sweepProgress: _sweepAnim.value,
                          selectProgress: _selectAnim.value,
                        ),
                      );
                    },
                  ),
                  SizedBox(
                    width: donutSize * 0.56,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: selectedSlice != null
                          ? _CenterSliceReadout(
                              key: ValueKey('center_${selectedSlice.ticker}'),
                              slice: selectedSlice,
                              sharePercent:
                                  (selectedSlice.value / totalValue) * 100,
                            )
                          : _CenterTotalReadout(
                              key: const ValueKey('center_total'),
                              totalValue: totalValue,
                              weightedChange: weightedChange,
                              assetCount: slices.length,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // ── Compact Legend Pills ──
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: List.generate(slices.length, (i) {
            final slice = slices[i];
            final sharePct = (slice.value / totalValue) * 100;
            final isSelected = _selectedIndex == i;
            final isDimmed = _selectedIndex != null && !isSelected;

            return GestureDetector(
              key: ValueKey('portfolio_legend_${slice.ticker}'),
              onTap: () => _toggleSlice(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? slice.color.withValues(alpha: 0.12)
                      : _kBankSurfaceSubtle,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? slice.color : _kBankBorder,
                    width: isSelected ? 1.4 : 1.0,
                  ),
                ),
                child: Opacity(
                  opacity: isDimmed ? 0.52 : 1.0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: slice.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        slice.ticker,
                        style: const TextStyle(
                          color: _kBankNavy,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${sharePct.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: _kBankSlate,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _CenterTotalReadout extends StatelessWidget {
  final double totalValue;
  final double weightedChange;
  final int assetCount;

  const _CenterTotalReadout({
    super.key,
    required this.totalValue,
    required this.weightedChange,
    required this.assetCount,
  });

  @override
  Widget build(BuildContext context) {
    final isPos = weightedChange >= 0;
    final badgeColor = isPos ? _kBankEmerald : _kBankCrimson;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'PORTFOLIO',
          style: TextStyle(
            color: _kBankSlate,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _formatDollar(totalValue),
            style: const TextStyle(
              color: _kBankNavy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${isPos ? '+' : ''}${weightedChange.toStringAsFixed(1)}% • $assetCount',
            style: TextStyle(
              color: badgeColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CenterSliceReadout extends StatelessWidget {
  final PortfolioSlice slice;
  final double sharePercent;

  const _CenterSliceReadout({
    super.key,
    required this.slice,
    required this.sharePercent,
  });

  @override
  Widget build(BuildContext context) {
    final isPos = slice.changePercent >= 0;
    final changeColor = isPos ? _kBankEmerald : _kBankCrimson;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: slice.color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            slice.ticker,
            style: TextStyle(
              color: slice.color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _formatDollar(slice.value),
            style: const TextStyle(
              color: _kBankNavy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${sharePercent.toStringAsFixed(1)}% share',
          style: const TextStyle(
            color: _kBankSlate,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${isPos ? '+' : ''}${slice.changePercent.toStringAsFixed(1)}%',
          style: TextStyle(
            color: changeColor,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PortfolioDonutPainter extends CustomPainter {
  final List<PortfolioSlice> slices;
  final double totalValue;
  final int? selectedIndex;
  final double sweepProgress;
  final double selectProgress;

  const _PortfolioDonutPainter({
    required this.slices,
    required this.totalValue,
    required this.selectedIndex,
    required this.sweepProgress,
    required this.selectProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (slices.isEmpty || totalValue <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width / 2 - 22;
    const strokeWidth = 22.0;

    // Subtle track ring underneath
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..color = _kBankBorder.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    final totalSweep = 2 * math.pi * sweepProgress;
    final gapAngle = slices.length > 1 ? 0.035 : 0.0;
    double startAngle = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final rawSweep = (slice.value / totalValue) * totalSweep;
      final drawSweep = math.max(0.0, rawSweep - gapAngle);

      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;
      final expand = isSelected ? 6.5 * selectProgress.clamp(0.0, 1.15) : 0.0;
      final radius = baseRadius + expand * 0.55;
      final activeStroke = strokeWidth + expand * 0.55;

      final rect = Rect.fromCircle(center: center, radius: radius);

      // Soft outer glow for selected slice
      if (isSelected) {
        canvas.drawArc(
          rect,
          startAngle + gapAngle / 2,
          drawSweep,
          false,
          Paint()
            ..color = slice.color.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = activeStroke + 7
            ..strokeCap = StrokeCap.butt
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }

      canvas.drawArc(
        rect,
        startAngle + gapAngle / 2,
        drawSweep,
        false,
        Paint()
          ..color = slice.color.withValues(alpha: isDimmed ? 0.34 : 1.0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = activeStroke
          ..strokeCap = StrokeCap.butt,
      );

      startAngle += rawSweep;
    }

    // Crisp inner hairline accent ring around the center hole
    canvas.drawCircle(
      center,
      baseRadius - strokeWidth / 2 - 4,
      Paint()
        ..color = _kBankPrimary.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _PortfolioDonutPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.selectProgress != selectProgress;
  }
}

String _formatDollar(double amount) {
  final rounded = amount.round();
  final isNegative = rounded < 0;
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final reverseIdx = digits.length - i;
    if (i > 0 && reverseIdx % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return '${isNegative ? '-' : ''}\$$buffer';
}
