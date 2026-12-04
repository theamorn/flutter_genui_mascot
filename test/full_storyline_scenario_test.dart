import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/services/gemini_service.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';
import 'package:gen_ui/widgets/charts/expense_burn_rate_chart.dart';
import 'package:gen_ui/widgets/charts/stock_portfolio_chart.dart';

/// Valid 1x1 transparent PNG so generated AI mascot images decode cleanly in tests.
final Uint8List _kSamplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Scrolls the chat timeline smoothly to the very bottom so the latest A2UI
/// card is laid out and visible inside the viewport.
Future<void> _scrollTimelineToBottom(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  final scrollable = tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byKey(const Key('chat_timeline_list')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
  await tester.pump(const Duration(milliseconds: 150));
}

/// Ensures a horizontal quick-action chip is scrolled into view before tapping.
Future<void> _tapQuickChip(WidgetTester tester, Key chipKey) async {
  final finder = find.byKey(chipKey);
  final chipsScrollFinder = find
      .descendant(
        of: find.byKey(const Key('quick_chips_list')),
        matching: find.byType(Scrollable),
      )
      .first;
  // Reset horizontal chip bar to start so chips in any order are always found.
  tester.state<ScrollableState>(chipsScrollFinder).position.jumpTo(0);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.scrollUntilVisible(
    finder,
    180,
    scrollable: chipsScrollFinder,
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(finder);
  await _scrollTimelineToBottom(tester);
}

Future<void> _sendChatPrompt(WidgetTester tester, String prompt) async {
  await tester.enterText(find.byKey(const Key('chat_input_field')), prompt);
  await tester.pump();
  await tester.tap(find.byKey(const Key('send_message_btn')));
  await _scrollTimelineToBottom(tester);
}

void main() {
  testWidgets(
    'Full SmartBank AI conversational storyline: tests all 8 A2UI v1.0 widgets, quick chips, chat Q&A, interactive controls, and top-right menu',
    (tester) async {
      // Realistic mobile phone viewport (iPhone portrait dimensions)
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var generatedMascotCalls = 0;
      final fakeGemini = GeminiMascotService(
        customImageGenerator: ({
          required String category,
          required String shopName,
          required String mascotAssetPath,
          Uint8List? selfieBytes,
          required bool useV1Prompt,
        }) async {
          generatedMascotCalls++;
          return _kSamplePng;
        },
      );

      await tester.pumpWidget(
        SmartAssistantApp(
          geminiService: fakeGemini,
          // Exercise deterministic conversational & A2UI v1.0 routing end-to-end.
          customLlmStream: (_) => const Stream<String>.empty(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      // ── Act 1: Friendly greeting -> conversational text ONLY (no forced slip!) ──
      await _sendChatPrompt(tester, 'Hello SmartBank! What can you help me with?');
      expect(find.byType(MascotSlipCard), findsNothing);
      expect(
        find.textContaining('quick pulse on your personal finances'),
        findsOneWidget,
      );

      // ── Act 2: Log an expense via quick chip -> MascotSlipWidget playable flow ──
      await _tapQuickChip(tester, const Key('quick_chip_coffee'));
      expect(find.byType(MascotSlipCard), findsOneWidget);
      expect(find.text('SINOUK COFFEE'), findsOneWidget);
      expect(find.text('฿85'), findsOneWidget);

      // Play inside MascotSlipCard: pick mascot, adjust category, toggle V1, generate AI image
      await tester.ensureVisible(find.byKey(const Key('mascot_option_2')));
      await tester.tap(find.byKey(const Key('mascot_option_2')));
      await tester.pump(const Duration(milliseconds: 80));

      await tester.ensureVisible(find.byKey(const Key('generate_mascot_slip_btn')));
      await tester.tap(find.byKey(const Key('generate_mascot_slip_btn')));
      await tester.pump(const Duration(milliseconds: 200));

      expect(generatedMascotCalls, 1);
      expect(find.byKey(const Key('generated_mascot_image')), findsOneWidget);
      expect(find.byKey(const Key('save_mascot_slip_btn')), findsOneWidget);

      // ── Act 3: Daily Balance quick chip -> Radial Gauge (NO ocean waves!) + stepper ──
      await _tapQuickChip(tester, const Key('quick_chip_budget'));
      expect(find.byKey(const Key('daily_balance_gauge_banner')), findsOneWidget);
      expect(find.byKey(const Key('daily_balance_sea_banner')), findsNothing);
      expect(find.text('฿500'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('daily_limit_plus_btn')));
      await tester.tap(find.byKey(const Key('daily_limit_plus_btn')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('฿550'), findsOneWidget);

      await tester.tap(find.byKey(const Key('daily_limit_minus_btn')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('฿500'), findsOneWidget);

      // ── Act 4: Monthly expense chart via chat -> ExpenseBurnRateChart scrub ──
      await _sendChatPrompt(tester, 'Show my monthly expense progress chart');
      expect(find.byType(ExpenseBurnRateChart), findsOneWidget);
      final scrubber = find.byKey(const Key('expense_burn_rate_scrubber'));
      await tester.ensureVisible(scrubber);
      final scrubRect = tester.getRect(scrubber);
      await tester.tapAt(
        Offset(scrubRect.left + scrubRect.width * 0.72, scrubRect.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 120));

      // ── Act 5: Salary cashflow via quick chip -> CashflowSankeyChart node tap ──
      await _tapQuickChip(tester, const Key('quick_chip_cashflow'));
      expect(find.byType(CashflowSankeyChart), findsOneWidget);
      final savingsNode = find.byKey(const Key('cashflow_node_Savings'));
      await tester.ensureVisible(savingsNode);
      await tester.tap(savingsNode);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const Key('cashflow_income_node')));
      await tester.pump(const Duration(milliseconds: 120));

      // ── Act 6: Top-right Banking Widgets menu -> StockWidget donut & sparklines ──
      await tester.tap(find.byKey(const Key('catalog_preview_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('A2UI v1.0 Banking Widgets'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog_menu_item_StockWidget')));
      await _scrollTimelineToBottom(tester);
      expect(find.text('A2UI v1.0 Banking Widgets'), findsNothing);
      expect(find.byType(PortfolioAllocationDonut), findsOneWidget);
      expect(find.byType(StockSparkline), findsNWidgets(2));

      final googLegend = find.byKey(const Key('portfolio_legend_GOOG'));
      await tester.ensureVisible(googLegend);
      await tester.tap(googLegend);
      await tester.pump(const Duration(milliseconds: 120));

      // ── Act 7: Holo Reward quick chip -> Flame Holo Lanyard (NOT Phuket Trip!) ──
      await _tapQuickChip(tester, const Key('quick_chip_reward'));
      expect(find.byKey(const Key('holo_lanyard_impulse_btn')), findsOneWidget);
      expect(find.textContaining('PHUKET TRIP'), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('holo_lanyard_impulse_btn')));
      await tester.tap(find.byKey(const Key('holo_lanyard_impulse_btn')));
      await tester.pump(const Duration(milliseconds: 120));

      // ── Act 8: 3D Headphones quick chip -> ProductShoppingWidget turntable ──
      await _tapQuickChip(tester, const Key('quick_chip_headphones'));
      expect(find.text('NIMBUS ONE STUDIO'), findsOneWidget);
      expect(find.text('฿8990'), findsOneWidget);
      expect(find.byKey(const Key('authorize_purchase_btn')), findsOneWidget);

      // ── Act 9: 3D Savings Island quick chip -> Inline REALISTIC 3D + >75% Fireworks! ──
      await _tapQuickChip(tester, const Key('quick_chip_island'));
      expect(find.byKey(const Key('savings_island_inline_3d')), findsOneWidget);
      expect(find.text('REALISTIC 3D'), findsOneWidget);
      expect(find.text('SAVING ฿12,000 / ฿20,000'), findsOneWidget);

      // Slide past 75% to unlock & trigger Bomb + ฿X Sky Fireworks!
      final slider = find.byKey(const Key('card_savings_slider'));
      await tester.ensureVisible(slider);
      final sliderRect = tester.getRect(slider);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.90, sliderRect.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('LAUNCH 3D ISLAND + 🎆 FIREWORKS'), findsOneWidget);
      expect(find.textContaining('>75% unlocked!'), findsOneWidget);

      // Tap inline 🎆 celebrate trigger button too
      final inlineBoom = find.byKey(const Key('inline_island_celebrate_btn'));
      await tester.ensureVisible(inlineBoom);
      await tester.tap(inlineBoom);
      await tester.pump(const Duration(milliseconds: 120));
    },
  );

  testWidgets(
    'Top-right Banking Widgets menu spawns every catalog widget cleanly on tap',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SmartAssistantApp(
          customLlmStream: (_) => const Stream<String>.empty(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final expectedByMenuName = <String, Finder>{
        'MascotSlipWidget': find.byType(MascotSlipCard),
        'ExpenseProgressLineGraph': find.byType(ExpenseBurnRateChart),
        'DailyBalanceWidget': find.byKey(const Key('daily_balance_gauge_banner')),
        'StockWidget': find.byType(PortfolioAllocationDonut),
        'RecommendExpenseWidget': find.byKey(const Key('holo_lanyard_impulse_btn')),
        'ProductShoppingWidget': find.byKey(const Key('authorize_purchase_btn')),
        'SavingsIsland3DWidget': find.byKey(const Key('savings_island_inline_3d')),
        'CashflowSankeyWidget': find.byType(CashflowSankeyChart),
      };

      for (final entry in expectedByMenuName.entries) {
        await tester.tap(find.byKey(const Key('catalog_preview_btn')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('A2UI v1.0 Banking Widgets'), findsOneWidget);

        final menuItem = find.byKey(Key('catalog_menu_item_${entry.key}'));
        await tester.scrollUntilVisible(
          menuItem,
          120,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('catalog_menu_list')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(menuItem);
        await _scrollTimelineToBottom(tester);

        expect(find.text('A2UI v1.0 Banking Widgets'), findsNothing);
        expect(
          entry.value,
          findsAtLeastNWidgets(1),
          reason: 'Tapping ${entry.key} in top-right menu should render it live',
        );
      }
    },
  );
}
