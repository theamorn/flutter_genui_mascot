import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

// Local banking palette matching lib/catalog.dart without exporting colliding names.
const Color _kBankPrimary = Color(0xFF1D4ED8);
const Color _kBankPrimarySoft = Color(0xFFEFF6FF);
const Color _kBankNavy = Color(0xFF0F172A);
const Color _kBankSlate = Color(0xFF64748B);
const Color _kBankBorder = Color(0xFFE2E8F0);
const Color _kBankSurfaceSubtle = Color(0xFFF8FAFC);
const Color _kBankEmerald = Color(0xFF059669);
const Color _kBankAmber = Color(0xFFD97706);
const Color _kBankCrimson = Color(0xFFDC2626);

/// Interactive 30-day cumulative expense burn-rate area spline chart.
///
/// Renders a smooth cubic-bezier cumulative spending curve with a glowing
/// vertical gradient fill whose accent color shifts dynamically by budget usage:
/// - `< 50%`: emerald
/// - `50% – 80%`: amber
/// - `> 80%`: crimson
///
/// Includes a dashed "Ideal Pace" diagonal reference line from Day 1 to Day 30
/// and a horizontal drag/tap scrubber with a floating tooltip pill showing the
/// inspected day, cumulative spend vs. budget, and projected end-of-month
/// surplus or overspend.
class ExpenseBurnRateChart extends StatefulWidget {
  final double initialProgress;
  final int initialDaysLeft;
  final double monthlyBudget;

  const ExpenseBurnRateChart({
    super.key,
    required this.initialProgress,
    required this.initialDaysLeft,
    this.monthlyBudget = 15000,
  });

  @override
  State<ExpenseBurnRateChart> createState() => _ExpenseBurnRateChartState();
}

class _ExpenseBurnRateChartState extends State<ExpenseBurnRateChart>
    with SingleTickerProviderStateMixin {
  static const int _totalDays = 30;

  late AnimationController _revealController;
  late Animation<double> _revealAnim;

  late int _currentDay;
  late int _selectedDay;
  late List<double> _dailyCumulative; // Length 30, index 0 = Day 1

  double get _safeBudget => widget.monthlyBudget > 0 ? widget.monthlyBudget : 15000;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _revealAnim = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOutCubic,
    );
    _rebuildSeries(resetSelectedDay: true);
    _revealController.forward();
  }

  @override
  void didUpdateWidget(covariant ExpenseBurnRateChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialProgress != widget.initialProgress ||
        oldWidget.initialDaysLeft != widget.initialDaysLeft ||
        oldWidget.monthlyBudget != widget.monthlyBudget) {
      _rebuildSeries(resetSelectedDay: true);
      _revealController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  void _rebuildSeries({required bool resetSelectedDay}) {
    final daysLeft = widget.initialDaysLeft.clamp(0, _totalDays - 1);
    _currentDay = (_totalDays - daysLeft).clamp(1, _totalDays);
    if (resetSelectedDay) {
      _selectedDay = _currentDay;
    } else {
      _selectedDay = _selectedDay.clamp(1, _totalDays);
    }

    final clampedProgress = widget.initialProgress.clamp(0.0, 1.5);
    final actualSpent = clampedProgress * _safeBudget;

    // Build organic deterministic daily weights for actual days 1.._currentDay
    // so cumulative spending curves smoothly and lands exactly on actualSpent.
    final weights = List<double>.generate(_currentDay, (i) {
      final day = i + 1;
      final weekendBoost = (day % 7 == 6 || day % 7 == 0) ? 1.38 : 0.88;
      final billSpike = (day == 1 || day == 15) ? 1.28 : 1.0;
      final wave = 1.0 + 0.16 * math.sin(day * 0.65);
      return weekendBoost * billSpike * wave;
    });
    final totalWeight = weights.fold<double>(0.0, (sum, w) => sum + w);

    final series = List<double>.filled(_totalDays, 0.0);
    double running = 0.0;
    for (int i = 0; i < _currentDay; i++) {
      running += totalWeight > 0 ? actualSpent * (weights[i] / totalWeight) : 0.0;
      series[i] = running;
    }
    series[_currentDay - 1] = actualSpent;

    // Project remaining days smoothly at current average daily burn rate.
    final dailyVelocity = actualSpent / _currentDay;
    for (int i = _currentDay; i < _totalDays; i++) {
      final day = i + 1;
      final subtleMod = 1.0 + 0.06 * math.sin(day * 0.7);
      series[i] = series[i - 1] + dailyVelocity * subtleMod;
    }
    if (_currentDay < _totalDays) {
      // Normalize final projected day to match linear run-rate projection cleanly.
      final targetEom = dailyVelocity * _totalDays;
      final rawAdded = series[_totalDays - 1] - actualSpent;
      final desiredAdded = targetEom - actualSpent;
      if (rawAdded > 0) {
        for (int i = _currentDay; i < _totalDays; i++) {
          final frac = (series[i] - actualSpent) / rawAdded;
          series[i] = actualSpent + frac * desiredAdded;
        }
      }
    }

    _dailyCumulative = series;
  }

  Color _statusColor(double ratio) {
    if (ratio < 0.5) return _kBankEmerald;
    if (ratio <= 0.8) return _kBankAmber;
    return _kBankCrimson;
  }

  void _updateScrubPosition(double localX, double chartWidth) {
    const leftPad = _BurnRateChartPainter.leftPadding;
    const rightPad = _BurnRateChartPainter.rightPadding;
    final plotWidth = math.max(1.0, chartWidth - leftPad - rightPad);
    final normalized = ((localX - leftPad) / plotWidth).clamp(0.0, 1.0);
    final day = (normalized * (_totalDays - 1)).round() + 1;
    if (day != _selectedDay) {
      setState(() => _selectedDay = day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedSpend = _dailyCumulative[_selectedDay - 1];
    final selectedRatio = selectedSpend / _safeBudget;
    final activeColor = _statusColor(selectedRatio);
    final isProjectedDay = _selectedDay > _currentDay;

    final projectedEom = (selectedSpend / _selectedDay) * _totalDays;
    final eomDelta = _safeBudget - projectedEom; // positive = surplus, negative = overspend
    final isSurplus = eomDelta >= 0;

    final daysRemainingFromSelected = (_totalDays - _selectedDay).clamp(0, _totalDays);
    final maxY = math.max(
      _safeBudget * 1.12,
      _dailyCumulative.last * 1.12,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Top header row ──
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _kBankPrimarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.show_chart_rounded,
                color: _kBankPrimary,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Expense Burn Rate',
                style: TextStyle(
                  color: _kBankNavy,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  letterSpacing: -0.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: activeColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: activeColor.withValues(alpha: 0.28)),
              ),
              child: Text(
                '${_formatBaht(selectedSpend)} / ${_formatBaht(_safeBudget)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: activeColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                '${(selectedRatio * 100).round()}% of budget  •  $daysRemainingFromSelected days left',
                style: const TextStyle(
                  color: _kBankSlate,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            _ProjectedBadge(isSurplus: isSurplus, amount: eomDelta.abs()),
          ],
        ),
        const SizedBox(height: 14),

        // ── Interactive Chart Canvas + Floating Tooltip Pill ──
        LayoutBuilder(
          builder: (context, constraints) {
            final chartWidth = constraints.maxWidth;
            const chartHeight = 178.0;
            const leftPad = _BurnRateChartPainter.leftPadding;
            const rightPad = _BurnRateChartPainter.rightPadding;
            final plotWidth = math.max(1.0, chartWidth - leftPad - rightPad);
            final dayFraction = (_selectedDay - 1) / (_totalDays - 1);
            final anchorX = leftPad + dayFraction * plotWidth;

            const tooltipMaxWidth = 216.0;
            final clampedTooltipLeft = (anchorX - tooltipMaxWidth / 2)
                .clamp(0.0, math.max(0.0, chartWidth - tooltipMaxWidth))
                .toDouble();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Floating Tooltip Pill track above the curve
                SizedBox(
                  height: 54,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOut,
                        left: clampedTooltipLeft,
                        top: 0,
                        child: _BurnTooltipPill(
                          width: math.min(tooltipMaxWidth, chartWidth),
                          day: _selectedDay,
                          isProjected: isProjectedDay,
                          spent: selectedSpend,
                          budget: _safeBudget,
                          eomDelta: eomDelta,
                          accentColor: activeColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  key: const ValueKey('expense_burn_rate_scrubber'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _updateScrubPosition(d.localPosition.dx, chartWidth),
                  onHorizontalDragStart: (d) =>
                      _updateScrubPosition(d.localPosition.dx, chartWidth),
                  onHorizontalDragUpdate: (d) =>
                      _updateScrubPosition(d.localPosition.dx, chartWidth),
                  child: Container(
                    height: chartHeight,
                    decoration: BoxDecoration(
                      color: _kBankSurfaceSubtle,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _kBankBorder),
                    ),
                    child: AnimatedBuilder(
                      animation: _revealAnim,
                      builder: (context, _) {
                        return CustomPaint(
                          size: Size(chartWidth, chartHeight),
                          painter: _BurnRateChartPainter(
                            dailyCumulative: _dailyCumulative,
                            currentDay: _currentDay,
                            selectedDay: _selectedDay,
                            monthlyBudget: _safeBudget,
                            maxY: maxY,
                            accentColor: activeColor,
                            revealProgress: _revealAnim.value,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        // ── Compact Legend + Interactive Hint ──
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _LegendItem(
              color: activeColor,
              label: 'Actual Spend',
              dashed: false,
            ),
            const _LegendItem(
              color: _kBankSlate,
              label: 'Ideal Pace',
              dashed: true,
            ),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.touch_app_rounded, size: 13, color: _kBankPrimary),
                SizedBox(width: 4),
                Text(
                  'Drag chart to scrub',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _kBankPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ProjectedBadge extends StatelessWidget {
  final bool isSurplus;
  final double amount;

  const _ProjectedBadge({
    required this.isSurplus,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSurplus ? _kBankEmerald : _kBankCrimson;
    final prefix = isSurplus ? '+' : '-';
    final suffix = isSurplus ? 'surplus' : 'over';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'EOM $prefix${_formatBaht(amount)} $suffix',
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _BurnTooltipPill extends StatelessWidget {
  final double width;
  final int day;
  final bool isProjected;
  final double spent;
  final double budget;
  final double eomDelta;
  final Color accentColor;

  const _BurnTooltipPill({
    required this.width,
    required this.day,
    required this.isProjected,
    required this.spent,
    required this.budget,
    required this.eomDelta,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isSurplus = eomDelta >= 0;
    final badgeColor = isSurplus ? _kBankEmerald : _kBankCrimson;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _kBankNavy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.55), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  isProjected ? 'Day $day (Proj.)' : 'Day $day',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  isSurplus
                      ? '+${_formatCompactBaht(eomDelta)} left'
                      : '-${_formatCompactBaht(eomDelta.abs())} over',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: badgeColor == _kBankEmerald
                        ? const Color(0xFF34D399)
                        : const Color(0xFFF87171),
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${_formatBaht(spent)} / ${_formatBaht(budget)}',
            style: const TextStyle(
              color: Color(0xFFE2E8F0),
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.dashed,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 2, color: color),
              const SizedBox(width: 2),
              Container(width: 5, height: 2, color: color),
            ],
          )
        else
          Container(
            width: 12,
            height: 3,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _kBankSlate,
          ),
        ),
      ],
    );
  }
}

class _BurnRateChartPainter extends CustomPainter {
  static const double leftPadding = 40.0;
  static const double rightPadding = 14.0;
  static const double topPadding = 16.0;
  static const double bottomPadding = 26.0;

  final List<double> dailyCumulative;
  final int currentDay;
  final int selectedDay;
  final double monthlyBudget;
  final double maxY;
  final Color accentColor;
  final double revealProgress;

  const _BurnRateChartPainter({
    required this.dailyCumulative,
    required this.currentDay,
    required this.selectedDay,
    required this.monthlyBudget,
    required this.maxY,
    required this.accentColor,
    required this.revealProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dailyCumulative.isEmpty) return;

    final plotLeft = leftPadding;
    final plotRight = size.width - rightPadding;
    final plotTop = topPadding;
    final plotBottom = size.height - bottomPadding;
    final plotWidth = math.max(1.0, plotRight - plotLeft);
    final plotHeight = math.max(1.0, plotBottom - plotTop);

    Offset pointFor(int dayIndex, double value) {
      final tX = dailyCumulative.length > 1
          ? dayIndex / (dailyCumulative.length - 1)
          : 0.0;
      final tY = (value / maxY).clamp(0.0, 1.0);
      return Offset(
        plotLeft + tX * plotWidth,
        plotBottom - tY * plotHeight,
      );
    }

    // 1. Subtle horizontal gridlines + Y labels (0, 50% budget, 100% budget)
    final gridValues = [0.0, monthlyBudget * 0.5, monthlyBudget];
    final gridPaint = Paint()
      ..color = _kBankBorder.withValues(alpha: 0.85)
      ..strokeWidth = 1;

    for (final val in gridValues) {
      final y = plotBottom - (val / maxY).clamp(0.0, 1.0) * plotHeight;
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);

      final label = val == 0 ? '฿0' : _formatCompactBaht(val);
      _drawText(
        canvas,
        label,
        Offset(4, y - 6),
        const TextStyle(
          color: _kBankSlate,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    // 2. X-axis day ticks (Day 1, Day 10, Day 20, Day 30)
    for (final dayTick in const [1, 10, 20, 30]) {
      final pt = pointFor(dayTick - 1, 0);
      final text = 'D$dayTick';
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: dayTick == selectedDay ? _kBankNavy : _kBankSlate,
            fontSize: 10,
            fontWeight:
                dayTick == selectedDay ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (pt.dx - tp.width / 2).clamp(plotLeft, plotRight - tp.width);
      tp.paint(canvas, Offset(dx, plotBottom + 7));
    }

    // 3. Dashed "Ideal Pace" diagonal reference line from Day 1 (0) to Day 30 (monthlyBudget)
    final idealStart = pointFor(0, 0);
    final idealEnd = pointFor(dailyCumulative.length - 1, monthlyBudget);
    _drawDashedLine(
      canvas,
      idealStart,
      idealEnd,
      Paint()
        ..color = _kBankSlate.withValues(alpha: 0.55)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
      dashLength: 5,
      gapLength: 4,
    );

    // 4. Build actual & projected cubic spline paths clipped by revealProgress
    final actualPoints = <Offset>[
      for (int i = 0; i < currentDay; i++) pointFor(i, dailyCumulative[i]),
    ];

    final clipRight = plotLeft + plotWidth * revealProgress;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plotLeft - 6, 0, clipRight + 6, size.height));

    if (actualPoints.length >= 2) {
      final splinePath = _buildMonotoneSplinePath(actualPoints);

      // Glowing vertical gradient fill under actual spend curve
      final fillPath = Path.from(splinePath)
        ..lineTo(actualPoints.last.dx, plotBottom)
        ..lineTo(actualPoints.first.dx, plotBottom)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accentColor.withValues(alpha: 0.34),
            accentColor.withValues(alpha: 0.12),
            accentColor.withValues(alpha: 0.01),
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom));
      canvas.drawPath(fillPath, fillPaint);

      // Outer glow stroke
      final glowPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
      canvas.drawPath(splinePath, glowPaint);

      // Main crisp spline stroke
      final linePaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(splinePath, linePaint);
    }

    // 5. Projected continuation dashed curve from currentDay to Day 30
    if (currentDay < dailyCumulative.length) {
      final projPoints = <Offset>[
        for (int i = currentDay - 1; i < dailyCumulative.length; i++)
          pointFor(i, dailyCumulative[i]),
      ];
      if (projPoints.length >= 2) {
        final projPath = _buildMonotoneSplinePath(projPoints);
        _drawDashedPath(
          canvas,
          projPath,
          Paint()
            ..color = accentColor.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
          dashLength: 5,
          gapLength: 4,
        );
      }
    }

    canvas.restore();

    // 6. Vertical scrubber hairline + glowing active dot at selectedDay
    final selectedOffset = pointFor(
      selectedDay - 1,
      dailyCumulative[selectedDay - 1],
    );
    if (selectedOffset.dx <= clipRight + 2) {
      _drawDashedLine(
        canvas,
        Offset(selectedOffset.dx, plotTop),
        Offset(selectedOffset.dx, plotBottom),
        Paint()
          ..color = accentColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
        dashLength: 3,
        gapLength: 3,
      );

      // Soft radial glow halo
      canvas.drawCircle(
        selectedOffset,
        12,
        Paint()..color = accentColor.withValues(alpha: 0.18),
      );
      canvas.drawCircle(
        selectedOffset,
        7.5,
        Paint()..color = accentColor.withValues(alpha: 0.30),
      );
      // Crisp white ring + solid dot
      canvas.drawCircle(selectedOffset, 5.2, Paint()..color = Colors.white);
      canvas.drawCircle(selectedOffset, 3.6, Paint()..color = accentColor);
    }
  }

  /// Builds a smooth cubic Bezier spline without overshooting below/above neighbors.
  Path _buildMonotoneSplinePath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 2) {
      path.lineTo(points.last.dx, points.last.dy);
      return path;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = i > 0 ? points[i - 1] : points[i];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];

      final dx = p2.dx - p1.dx;
      final cp1x = p1.dx + dx / 3.0;
      final cp2x = p2.dx - dx / 3.0;

      // Clamp control point Y between p1.dy and p2.dy to keep curve visually monotonic.
      final minY = math.min(p1.dy, p2.dy);
      final maxY = math.max(p1.dy, p2.dy);
      final cp1y = (p1.dy + (p2.dy - p0.dy) / 6.0).clamp(minY, maxY);
      final cp2y = (p2.dy - (p3.dy - p1.dy) / 6.0).clamp(minY, maxY);

      path.cubicTo(cp1x, cp1y, cp2x, cp2y, p2.dx, p2.dy);
    }
    return path;
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    final delta = end - start;
    final distance = delta.distance;
    if (distance <= 0) return;
    final direction = delta / distance;
    double drawn = 0;
    while (drawn < distance) {
      final next = math.min(drawn + dashLength, distance);
      canvas.drawLine(
        start + direction * drawn,
        start + direction * next,
        paint,
      );
      drawn += dashLength + gapLength;
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    Path source,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    for (final metric in source.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _BurnRateChartPainter oldDelegate) {
    return oldDelegate.selectedDay != selectedDay ||
        oldDelegate.currentDay != currentDay ||
        oldDelegate.revealProgress != revealProgress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.monthlyBudget != monthlyBudget ||
        oldDelegate.dailyCumulative != dailyCumulative;
  }
}

String _formatBaht(double amount) {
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
  return '${isNegative ? '-' : ''}฿$buffer';
}

String _formatCompactBaht(double amount) {
  final abs = amount.abs();
  final sign = amount < 0 ? '-' : '';
  if (abs >= 1000) {
    final k = abs / 1000;
    final formatted = k == k.roundToDouble()
        ? k.toStringAsFixed(0)
        : k.toStringAsFixed(1);
    return '$sign฿${formatted}k';
  }
  return '$sign฿${abs.round()}';
}
