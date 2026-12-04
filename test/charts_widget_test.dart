// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';
import 'package:gen_ui/widgets/charts/expense_burn_rate_chart.dart';
import 'package:gen_ui/widgets/charts/stock_portfolio_chart.dart';

Widget _wrapMobile(Widget child, {double width = 340}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('ExpenseBurnRateChart', () {
    testWidgets('renders smoothly on mobile width and updates on drag & tap scrub',
        (tester) async {
      await tester.pumpWidget(
        _wrapMobile(
          const ExpenseBurnRateChart(
            initialProgress: 0.65,
            initialDaysLeft: 10,
            monthlyBudget: 15000,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Expense Burn Rate'), findsOneWidget);
      expect(find.text('Day 20'), findsOneWidget);
      expect(find.text('฿9,750 / ฿15,000'), findsWidgets);
      expect(find.textContaining('10 days left'), findsOneWidget);

      // Tap near left side of scrubber to inspect an early day
      final scrubber = find.byKey(const ValueKey('expense_burn_rate_scrubber'));
      expect(scrubber, findsOneWidget);
      final rect = tester.getRect(scrubber);

      await tester.tapAt(Offset(rect.left + 48, rect.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('Day 20'), findsNothing);

      // Horizontal drag across the scrubber toward the right edge (projected days)
      await tester.dragFrom(
        Offset(rect.left + 50, rect.center.dy),
        Offset(rect.width - 70, 0),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('(Proj.)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('handles emerald, amber, and crimson spend regimes & updates',
        (tester) async {
      // Emerald (< 50%)
      await tester.pumpWidget(
        _wrapMobile(
          const ExpenseBurnRateChart(
            initialProgress: 0.30,
            initialDaysLeft: 12,
            monthlyBudget: 15000,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('surplus'), findsOneWidget);

      // Crimson (> 80%) via widget prop update
      await tester.pumpWidget(
        _wrapMobile(
          const ExpenseBurnRateChart(
            initialProgress: 0.92,
            initialDaysLeft: 15,
            monthlyBudget: 15000,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('over'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('StockSparkline & PortfolioAllocationDonut', () {
    testWidgets('StockSparkline renders positive, negative, and edge-case inputs',
        (tester) async {
      await tester.pumpWidget(
        _wrapMobile(
          const Column(
            children: [
              StockSparkline(
                points: [100, 104, 102, 109, 114, 118],
                isPositive: true,
              ),
              StockSparkline(
                points: [120, 118, 119, 112, 108, 101],
                isPositive: false,
                width: 84,
                height: 36,
              ),
              StockSparkline(points: [50, 50, 50], isPositive: true),
              StockSparkline(points: [42], isPositive: true),
              StockSparkline(points: [], isPositive: false),
            ],
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.byType(StockSparkline), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('PortfolioAllocationDonut supports legend & canvas tap selection',
        (tester) async {
      const slices = [
        PortfolioSlice(
          name: 'Alphabet',
          ticker: 'GOOG',
          value: 2000,
          changePercent: 2.4,
          color: Color(0xFF1D4ED8),
        ),
        PortfolioSlice(
          name: 'Apple',
          ticker: 'AAPL',
          value: 1500,
          changePercent: -0.8,
          color: Color(0xFF059669),
        ),
        PortfolioSlice(
          name: 'NVIDIA',
          ticker: 'NVDA',
          value: 1500,
          changePercent: 5.1,
          color: Color(0xFF7C3AED),
        ),
      ];

      await tester.pumpWidget(
        _wrapMobile(const PortfolioAllocationDonut(slices: slices)),
      );
      await tester.pumpAndSettle();

      // Default total view
      expect(find.text('PORTFOLIO'), findsOneWidget);
      expect(find.text('\$5,000'), findsOneWidget);

      // Tap legend pill for GOOG
      await tester.tap(find.byKey(const ValueKey('portfolio_legend_GOOG')));
      await tester.pumpAndSettle();

      expect(find.text('\$2,000'), findsOneWidget);
      expect(find.text('40.0% share'), findsOneWidget);
      expect(find.text('+2.4%'), findsOneWidget);

      // Tap same legend pill again to deselect back to total
      await tester.tap(find.byKey(const ValueKey('portfolio_legend_GOOG')));
      await tester.pumpAndSettle();
      expect(find.text('PORTFOLIO'), findsOneWidget);

      // Tap directly on the donut arc (top-right quadrant hits first slice)
      final donutRect =
          tester.getRect(find.byKey(const ValueKey('portfolio_donut_canvas')));
      await tester.tapAt(
        Offset(donutRect.center.dx + 45, donutRect.center.dy - 45),
      );
      await tester.pumpAndSettle();
      expect(find.text('40.0% share'), findsOneWidget);

      // Tap center hole to clear selection
      await tester.tapAt(donutRect.center);
      await tester.pumpAndSettle();
      expect(find.text('PORTFOLIO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PortfolioAllocationDonut handles empty slices gracefully',
        (tester) async {
      await tester.pumpWidget(
        _wrapMobile(const PortfolioAllocationDonut(slices: [])),
      );
      await tester.pumpAndSettle();
      expect(find.text('No portfolio holdings to display'), findsOneWidget);
    });
  });

  group('CashflowSankeyChart', () {
    const sampleFlows = [
      CashflowFlow(
        label: 'Bills',
        amount: 12000,
        color: Color(0xFF1D4ED8),
      ),
      CashflowFlow(
        label: 'Food & Coffee',
        amount: 6000,
        color: Color(0xFFD97706),
      ),
      CashflowFlow(
        label: 'Invest',
        amount: 7500,
        color: Color(0xFF7C3AED),
      ),
      CashflowFlow(
        label: 'Savings',
        amount: 4500,
        color: Color(0xFF059669),
      ),
    ];

    testWidgets('renders, animates pulses stably, and supports node tap highlight',
        (tester) async {
      await tester.pumpWidget(
        _wrapMobile(
          const CashflowSankeyChart(
            totalIncome: 30000,
            flows: sampleFlows,
          ),
        ),
      );

      // Pump across multiple animation frames to verify continuous pulse stability
      for (int frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 350));
      }

      expect(find.text('Cashflow Stream'), findsOneWidget);
      expect(find.text('฿30,000'), findsOneWidget);
      expect(find.text('Bills'), findsOneWidget);
      expect(find.text('Food & Coffee'), findsOneWidget);
      expect(find.text('Invest'), findsOneWidget);
      expect(find.text('Savings'), findsOneWidget);
      expect(find.text('100% routed'), findsOneWidget);

      // Tap "Bills" node -> shows exact amount & % of income
      await tester.tap(find.byKey(const ValueKey('cashflow_node_Bills')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('Bills: ฿12,000 (40.0% of income)'),
        ),
        findsOneWidget,
      );

      // Tap "Savings" node -> switches highlight
      await tester.tap(find.byKey(const ValueKey('cashflow_node_Savings')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('Savings: ฿4,500 (15.0% of income)'),
        ),
        findsOneWidget,
      );

      // Tap Income node -> clears selection back to overview
      await tester.tap(find.byKey(const ValueKey('cashflow_income_node')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('4 active streams'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('handles empty flows gracefully', (tester) async {
      await tester.pumpWidget(
        _wrapMobile(
          const CashflowSankeyChart(
            totalIncome: 30000,
            flows: [],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('No cashflow streams available'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
