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

/// Data model representing an outgoing cashflow stream in [CashflowSankeyChart].
class CashflowFlow {
  final String label;
  final double amount;
  final Color color;

  const CashflowFlow({
    required this.label,
    required this.amount,
    required this.color,
  });
}

/// Interactive glowing Bezier Sankey diagram showing how total income streams
/// into categorized outgoing buckets with animated light pulses along each flow.
///
/// Tapping any right-side category node highlights its ribbon, dims the others,
/// and surfaces exact Baht amount and `% of income`.
class CashflowSankeyChart extends StatefulWidget {
  final double totalIncome;
  final List<CashflowFlow> flows;

  const CashflowSankeyChart({
    super.key,
    required this.totalIncome,
    required this.flows,
  });

  @override
  State<CashflowSankeyChart> createState() => _CashflowSankeyChartState();
}

class _CashflowSankeyChartState extends State<CashflowSankeyChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  int? _selectedIndex;

  List<CashflowFlow> get _validFlows =>
      widget.flows.where((f) => f.amount > 0).toList(growable: false);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant CashflowSankeyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null && _selectedIndex! >= _validFlows.length) {
      _selectedIndex = null;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _toggleSelection(int? index) {
    setState(() {
      if (index == null || _selectedIndex == index) {
        _selectedIndex = null;
      } else {
        _selectedIndex = index;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final flows = _validFlows;
    final safeIncome = widget.totalIncome > 0
        ? widget.totalIncome
        : flows.fold<double>(0.0, (sum, f) => sum + f.amount);
    final totalOutflow = flows.fold<double>(0.0, (sum, f) => sum + f.amount);
    final allocatedPct =
        safeIncome > 0 ? (totalOutflow / safeIncome * 100).clamp(0.0, 999.0) : 0.0;

    final selectedFlow =
        (_selectedIndex != null && _selectedIndex! < flows.length)
            ? flows[_selectedIndex!]
            : null;

    final diagramHeight = math.max(208.0, flows.length * 54.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Header ──
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _kBankPrimarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.account_tree_rounded,
                color: _kBankPrimary,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cashflow Stream',
                    style: TextStyle(
                      color: _kBankNavy,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      letterSpacing: -0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Tap a category to inspect share',
                    style: TextStyle(
                      color: _kBankSlate,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: _kBankPrimarySoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _kBankPrimary.withValues(alpha: 0.22)),
              ),
              child: Text(
                '${allocatedPct.toStringAsFixed(0)}% routed',
                style: const TextStyle(
                  color: _kBankPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (flows.isEmpty)
          Container(
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _kBankSurfaceSubtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kBankBorder),
            ),
            child: const Text(
              'No cashflow streams available',
              style: TextStyle(
                color: _kBankSlate,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        else ...[
          // ── Sankey Diagram Surface ──
          Container(
            height: diagramHeight,
            decoration: BoxDecoration(
              color: _kBankSurfaceSubtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kBankBorder),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                final leftNodeWidth = (width * 0.27).clamp(84.0, 108.0);
                final rightNodeWidth = (width * 0.34).clamp(104.0, 134.0);
                final layout = _SankeyGeometry.compute(
                  size: Size(width, height),
                  flows: flows,
                  leftNodeWidth: leftNodeWidth,
                  rightNodeWidth: rightNodeWidth,
                );

                return Stack(
                  children: [
                    // Glowing Bezier Ribbons + Traveling Pulses
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          return CustomPaint(
                            painter: _CashflowSankeyPainter(
                              geometry: layout,
                              flows: flows,
                              selectedIndex: _selectedIndex,
                              pulsePhase: _pulseController.value,
                            ),
                          );
                        },
                      ),
                    ),

                    // Left Income Pill Node (tapping clears selection)
                    Positioned(
                      left: _SankeyGeometry.outerMargin,
                      top: layout.sourceTop,
                      width: leftNodeWidth,
                      height: layout.sourceHeight,
                      child: GestureDetector(
                        key: const ValueKey('cashflow_income_node'),
                        onTap: () => _toggleSelection(null),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF1E40AF),
                                _kBankPrimary,
                                Color(0xFF2563EB),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: _kBankPrimary.withValues(alpha: 0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'INCOME',
                                style: TextStyle(
                                  color: Color(0xFFBFDBFE),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _formatBaht(safeIncome),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Right Category Pill Nodes
                    ...List.generate(flows.length, (i) {
                      final flow = flows[i];
                      final rect = layout.targetNodeRects[i];
                      final isSelected = _selectedIndex == i;
                      final isDimmed = _selectedIndex != null && !isSelected;

                      return Positioned(
                        left: rect.left,
                        top: rect.top,
                        width: rect.width,
                        height: rect.height,
                        child: GestureDetector(
                          key: ValueKey('cashflow_node_${flow.label}'),
                          onTap: () => _toggleSelection(i),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: isDimmed ? 0.44 : 1.0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? flow.color.withValues(alpha: 0.12)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: isSelected ? flow.color : _kBankBorder,
                                  width: isSelected ? 1.5 : 1.0,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: flow.color
                                              .withValues(alpha: 0.22),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 3.5,
                                    height: math.max(16.0, rect.height - 14),
                                    decoration: BoxDecoration(
                                      color: flow.color,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          flow.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _kBankNavy,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11,
                                            height: 1.15,
                                          ),
                                        ),
                                        Text(
                                          _formatBaht(flow.amount),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isSelected
                                                ? flow.color
                                                : _kBankSlate,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 10.5,
                                            height: 1.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          // ── Selection Detail Strip ──
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: selectedFlow != null
                ? _SelectedFlowBanner(
                    key: ValueKey('detail_${selectedFlow.label}'),
                    flow: selectedFlow,
                    percentOfIncome: safeIncome > 0
                        ? (selectedFlow.amount / safeIncome) * 100
                        : 0,
                    onClear: () => _toggleSelection(null),
                  )
                : _OverviewFlowBanner(
                    key: const ValueKey('detail_overview'),
                    totalIncome: safeIncome,
                    totalOutflow: totalOutflow,
                    streamCount: flows.length,
                  ),
          ),
        ],
      ],
    );
  }
}

class _SelectedFlowBanner extends StatelessWidget {
  final CashflowFlow flow;
  final double percentOfIncome;
  final VoidCallback onClear;

  const _SelectedFlowBanner({
    super.key,
    required this.flow,
    required this.percentOfIncome,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: flow.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: flow.color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: flow.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: const TextStyle(fontSize: 12, color: _kBankNavy),
                children: [
                  TextSpan(
                    text: '${flow.label}: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: _formatBaht(flow.amount),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: flow.color,
                    ),
                  ),
                  TextSpan(
                    text: ' (${percentOfIncome.toStringAsFixed(1)}% of income)',
                    style: const TextStyle(
                      color: _kBankSlate,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onClear,
            child: const Icon(
              Icons.close_rounded,
              size: 16,
              color: _kBankSlate,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewFlowBanner extends StatelessWidget {
  final double totalIncome;
  final double totalOutflow;
  final int streamCount;

  const _OverviewFlowBanner({
    super.key,
    required this.totalIncome,
    required this.totalOutflow,
    required this.streamCount,
  });

  @override
  Widget build(BuildContext context) {
    final unallocated = totalIncome - totalOutflow;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _kBankSurfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBankBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 14,
            color: _kBankPrimary,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              unallocated > 1
                  ? '$streamCount active streams  •  ${_formatBaht(unallocated)} unallocated'
                  : '$streamCount active streams  •  ${_formatBaht(totalOutflow)} total',
              style: const TextStyle(
                color: _kBankSlate,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _RibbonSegment {
  final double srcX;
  final double srcTop;
  final double srcBottom;
  final double dstX;
  final double dstTop;
  final double dstBottom;

  const _RibbonSegment({
    required this.srcX,
    required this.srcTop,
    required this.srcBottom,
    required this.dstX,
    required this.dstTop,
    required this.dstBottom,
  });

  double get srcMidY => (srcTop + srcBottom) / 2;
  double get dstMidY => (dstTop + dstBottom) / 2;
  double get thickness => math.min(srcBottom - srcTop, dstBottom - dstTop);
}

class _SankeyGeometry {
  static const double outerMargin = 10.0;

  final double sourceTop;
  final double sourceHeight;
  final List<Rect> targetNodeRects;
  final List<_RibbonSegment> ribbons;

  const _SankeyGeometry({
    required this.sourceTop,
    required this.sourceHeight,
    required this.targetNodeRects,
    required this.ribbons,
  });

  factory _SankeyGeometry.compute({
    required Size size,
    required List<CashflowFlow> flows,
    required double leftNodeWidth,
    required double rightNodeWidth,
  }) {
    const double verticalPad = 14.0;
    final usableHeight = math.max(80.0, size.height - verticalPad * 2);

    // Left income pill spans ~76% of usable height centered vertically.
    final sourceHeight = math.min(usableHeight, math.max(96.0, usableHeight * 0.78));
    final sourceTop = (size.height - sourceHeight) / 2;
    const ribbonInset = 8.0;
    final sourceBandTop = sourceTop + ribbonInset;
    final sourceBandHeight = math.max(24.0, sourceHeight - ribbonInset * 2);

    final totalFlow = flows.fold<double>(0.0, (sum, f) => sum + f.amount);
    final safeTotal = totalFlow > 0 ? totalFlow : 1.0;

    // Right category nodes distributed evenly with crisp spacing.
    final nodeGap = flows.length > 1 ? 8.0 : 0.0;
    final totalGaps = nodeGap * (flows.length - 1);
    final nodeHeight =
        ((usableHeight - totalGaps) / flows.length).clamp(32.0, 48.0);
    final totalNodesHeight = nodeHeight * flows.length + totalGaps;
    final nodesStartY = (size.height - totalNodesHeight) / 2;

    final srcX = outerMargin + leftNodeWidth - 2;
    final dstX = size.width - outerMargin - rightNodeWidth + 2;

    final targetRects = <Rect>[];
    final ribbons = <_RibbonSegment>[];

    double srcCursor = sourceBandTop;
    for (int i = 0; i < flows.length; i++) {
      final weight = flows[i].amount / safeTotal;
      final srcSliceH = math.max(6.0, sourceBandHeight * weight);
      final srcBottom = math.min(sourceBandTop + sourceBandHeight, srcCursor + srcSliceH);

      final nodeTop = nodesStartY + i * (nodeHeight + nodeGap);
      final rect = Rect.fromLTWH(
        size.width - outerMargin - rightNodeWidth,
        nodeTop,
        rightNodeWidth,
        nodeHeight,
      );
      targetRects.add(rect);

      // Proportional ribbon landing height inside right-side node
      final maxLanding = nodeHeight - 10.0;
      final dstSliceH = (maxLanding * (0.32 + 0.68 * weight)).clamp(6.0, maxLanding);
      final dstTop = rect.center.dy - dstSliceH / 2;
      final dstBottom = rect.center.dy + dstSliceH / 2;

      ribbons.add(
        _RibbonSegment(
          srcX: srcX,
          srcTop: srcCursor,
          srcBottom: srcBottom,
          dstX: dstX,
          dstTop: dstTop,
          dstBottom: dstBottom,
        ),
      );
      srcCursor = srcBottom;
    }

    return _SankeyGeometry(
      sourceTop: sourceTop,
      sourceHeight: sourceHeight,
      targetNodeRects: targetRects,
      ribbons: ribbons,
    );
  }
}

class _CashflowSankeyPainter extends CustomPainter {
  final _SankeyGeometry geometry;
  final List<CashflowFlow> flows;
  final int? selectedIndex;
  final double pulsePhase;

  const _CashflowSankeyPainter({
    required this.geometry,
    required this.flows,
    required this.selectedIndex,
    required this.pulsePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw unselected ribbons first, then the selected ribbon on top so its glow pops.
    final order = <int>[
      for (int i = 0; i < flows.length; i++)
        if (i != selectedIndex) i,
      if (selectedIndex != null && selectedIndex! < flows.length) selectedIndex!,
    ];

    for (final i in order) {
      final flow = flows[i];
      final seg = geometry.ribbons[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      final dx = seg.dstX - seg.srcX;
      final c1x = seg.srcX + dx * 0.46;
      final c2x = seg.dstX - dx * 0.46;

      final ribbonPath = Path()
        ..moveTo(seg.srcX, seg.srcTop)
        ..cubicTo(c1x, seg.srcTop, c2x, seg.dstTop, seg.dstX, seg.dstTop)
        ..lineTo(seg.dstX, seg.dstBottom)
        ..cubicTo(c2x, seg.dstBottom, c1x, seg.srcBottom, seg.srcX, seg.srcBottom)
        ..close();

      final startAlpha = isSelected
          ? 0.50
          : isDimmed
              ? 0.08
              : 0.30;
      final endAlpha = isSelected
          ? 0.62
          : isDimmed
              ? 0.10
              : 0.40;

      // Translucent horizontal gradient ribbon fill
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            _kBankPrimary.withValues(alpha: startAlpha),
            flow.color.withValues(alpha: endAlpha),
          ],
        ).createShader(Rect.fromLTRB(seg.srcX, 0, seg.dstX, size.height));
      canvas.drawPath(ribbonPath, fillPaint);

      // Subtle glowing outline on top & bottom ribbon edges
      final edgePath = Path()
        ..moveTo(seg.srcX, seg.srcTop)
        ..cubicTo(c1x, seg.srcTop, c2x, seg.dstTop, seg.dstX, seg.dstTop)
        ..moveTo(seg.srcX, seg.srcBottom)
        ..cubicTo(c1x, seg.srcBottom, c2x, seg.dstBottom, seg.dstX, seg.dstBottom);

      canvas.drawPath(
        edgePath,
        Paint()
          ..color = flow.color.withValues(
            alpha: isSelected
                ? 0.72
                : isDimmed
                    ? 0.12
                    : 0.35,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 1.5 : 0.9,
      );

      // Animated light pulses traveling smoothly along each Bezier centerline
      if (!isDimmed || isSelected) {
        final p0 = Offset(seg.srcX, seg.srcMidY);
        final p1 = Offset(c1x, seg.srcMidY);
        final p2 = Offset(c2x, seg.dstMidY);
        final p3 = Offset(seg.dstX, seg.dstMidY);

        for (int pulseIdx = 0; pulseIdx < 2; pulseIdx++) {
          final stagger = (i * 0.19 + pulseIdx * 0.5) % 1.0;
          final t = (pulsePhase + stagger) % 1.0;

          // Fade smoothly in at source and out at destination
          final edgeFade = math.sin(t * math.pi).clamp(0.0, 1.0);
          final pos = _evalCubic(p0, p1, p2, p3, t);
          final trailT = (t - 0.045).clamp(0.0, 1.0);
          final trailPos = _evalCubic(p0, p1, p2, p3, trailT);

          final pulseColor = Color.lerp(_kBankPrimary, flow.color, t) ?? flow.color;
          final glowRadius = (seg.thickness * 0.42).clamp(4.0, 8.5) *
              (isSelected ? 1.2 : 1.0);

          // Soft trailing light streak
          canvas.drawLine(
            trailPos,
            pos,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.65 * edgeFade)
              ..strokeWidth = (glowRadius * 0.55).clamp(2.0, 4.0)
              ..strokeCap = StrokeCap.round
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
          );

          // Outer colored halo
          canvas.drawCircle(
            pos,
            glowRadius,
            Paint()
              ..color = pulseColor.withValues(
                alpha: (isSelected ? 0.55 : 0.38) * edgeFade,
              )
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
          );

          // Luminous white core
          canvas.drawCircle(
            pos,
            (glowRadius * 0.38).clamp(1.8, 3.2),
            Paint()..color = Colors.white.withValues(alpha: 0.92 * edgeFade),
          );
        }
      }
    }
  }

  Offset _evalCubic(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1.0 - t;
    final tt = t * t;
    final uu = u * u;
    final uuu = uu * u;
    final ttt = tt * t;
    return Offset(
      uuu * p0.dx + 3 * uu * t * p1.dx + 3 * u * tt * p2.dx + ttt * p3.dx,
      uuu * p0.dy + 3 * uu * t * p1.dy + 3 * u * tt * p2.dy + ttt * p3.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _CashflowSankeyPainter oldDelegate) {
    return oldDelegate.pulsePhase != pulsePhase ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.flows != flows;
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
