import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/three_d/holo_lanyard/lanyard_physics.dart';
import 'package:gen_ui/three_d/island/savings_banner.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';
import 'package:gen_ui/widgets/charts/expense_burn_rate_chart.dart';
import 'package:gen_ui/widgets/charts/stock_portfolio_chart.dart';
import 'package:vector_math/vector_math.dart' as vm;

Widget _wrapSurface(SurfaceModel<ComponentImplementation> surface) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: A2uiSurface(surface: surface),
      ),
    ),
  );
}

void main() {
  test('SavingsIslandData computes mood, percentage, and banner copy', () {
    const high = SavingsIslandData(
      goalName: 'Phuket Trip',
      savedAmount: 16000,
      targetAmount: 20000,
      message: 'CONGRATZ! 🎉',
    );
    expect(high.percent, 80);
    expect(high.moodTimeOfDay, 17.2);
    expect(high.headlineText, 'SAVING ฿16,000 / ฿20,000');

    const mid = SavingsIslandData(
      goalName: 'Tokyo',
      savedAmount: 10000,
      targetAmount: 20000,
    );
    expect(mid.moodTimeOfDay, 10.5);

    const low = SavingsIslandData(
      goalName: 'Emergency',
      savedAmount: 2000,
      targetAmount: 20000,
    );
    expect(low.moodTimeOfDay, 18.4);
  });

  test('LanyardWorld simulates Verlet swing physics deterministically', () {
    final world = LanyardWorld(width: 320, height: 260);
    final startX = world.pose.center.x;
    world.applyCardVelocityImpulse(vm.Vector2(900, -120));
    for (var i = 0; i < 12; i++) {
      world.step(1 / 60);
    }
    expect(world.pose.center.x, isNot(closeTo(startX, 1.0)));
  });

  testWidgets('A2UI v1.0 renders SavingsIsland3DWidget preview card', (
    tester,
  ) async {
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [storyCatalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
    );
    addTearDown(processor.model.dispose);

    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'island_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'SavingsIsland3DWidget',
              'goalName': 'PHUKET TRIP',
              'savedAmount': 12000,
              'targetAmount': 20000,
              'message': 'CONGRATZ! 🎉',
            },
          ],
        },
      },
    ]);

    await tester.pumpWidget(_wrapSurface(processor.model.getSurface('island_1')!));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('savings_island_inline_3d')), findsOneWidget);
    expect(find.textContaining('PHUKET TRIP'), findsWidgets);
    expect(find.text('SAVING ฿12,000 / ฿20,000'), findsOneWidget);
    expect(find.textContaining('CONGRATZ! 🎉'), findsOneWidget);
    expect(find.byKey(const Key('explore_3d_island_btn')), findsOneWidget);
  });

  testWidgets('A2UI v1.0 renders ProductShoppingWidget with 3D fallback & dispatches buy_now', (
    tester,
  ) async {
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [storyCatalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
    );
    addTearDown(processor.model.dispose);

    final actions = <A2uiRendererAction>[];
    final sub = processor.model.onAction.subscribe(actions.add);
    addTearDown(sub.unsubscribe);

    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'shop_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'ProductShoppingWidget',
              'productId': 'nimbus_one',
              'name': 'Nimbus One Studio',
              'price': 8990,
              'specs': ['Spatial Audio', '38h Battery'],
              'url': 'https://store.google.com',
            },
          ],
        },
      },
    ]);

    await tester.pumpWidget(_wrapSurface(processor.model.getSurface('shop_1')!));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('NIMBUS ONE STUDIO'), findsOneWidget);
    expect(find.text('฿8990'), findsOneWidget);

    await tester.tap(find.byKey(const Key('authorize_purchase_btn')));
    await tester.pump();

    expect(actions, hasLength(1));
    expect(actions.single.name, 'buy_now');
    expect(actions.single.context['url'], 'https://store.google.com');
  });

  testWidgets('A2UI v1.0 renders RecommendExpenseWidget with Flame HoloRewardLanyardCard', (
    tester,
  ) async {
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [storyCatalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
    );
    addTearDown(processor.model.dispose);

    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'reward_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'RecommendExpenseWidget',
              'rewardAvailable': 2000,
              'title': 'SAVINGS BONUS',
              'promoCode': 'SAVE2000',
            },
          ],
        },
      },
    ]);

    await tester.pumpWidget(_wrapSurface(processor.model.getSurface('reward_1')!));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('SAVINGS GOAL UNLOCKED'), findsOneWidget);
    expect(find.byKey(const Key('holo_lanyard_impulse_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('holo_lanyard_impulse_btn')));
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('A2UI v1.0 renders DailyBalanceWidget, ExpenseProgressLineGraph, StockWidget, and CashflowSankeyWidget', (
    tester,
  ) async {
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [storyCatalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
    );
    addTearDown(processor.model.dispose);

    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'daily_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'DailyBalanceWidget',
              'dailyLimit': 500,
              'leftForDinner': 330,
              'expenses': [
                {'name': 'Coffee', 'amount': 85},
                {'name': 'Lunch', 'amount': 85},
              ],
            },
          ],
        },
      },
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'burn_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'ExpenseProgressLineGraph',
              'progressPercentage': 0.65,
              'daysLeft': 10,
              'monthlyBudget': 15000,
            },
          ],
        },
      },
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'stock_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'StockWidget',
              'stocks': [
                {'name': 'Google', 'ticker': 'GOOG', 'dropPercent': -1.4, 'value': 1500},
                {'name': 'Apple', 'ticker': 'AAPL', 'dropPercent': 0.8, 'value': 1500},
              ],
              'reassuranceMessage': 'Balanced tech portfolio.',
            },
          ],
        },
      },
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': 'sankey_1',
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'CashflowSankeyWidget',
              'totalIncome': 30000,
              'flows': [
                {'label': 'Savings', 'amount': 12000, 'colorHex': '#059669'},
                {'label': 'Housing', 'amount': 8500, 'colorHex': '#1D4ED8'},
              ],
            },
          ],
        },
      },
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                A2uiSurface(surface: processor.model.getSurface('daily_1')!),
                A2uiSurface(surface: processor.model.getSurface('burn_1')!),
                A2uiSurface(surface: processor.model.getSurface('stock_1')!),
                A2uiSurface(surface: processor.model.getSurface('sankey_1')!),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('daily_balance_gauge_banner')), findsOneWidget);
    expect(find.byType(ExpenseBurnRateChart), findsOneWidget);
    expect(find.byType(PortfolioAllocationDonut), findsOneWidget);
    expect(find.byType(StockSparkline), findsNWidgets(2));
    expect(find.byType(CashflowSankeyChart), findsOneWidget);

    // Stepper changes daily limit and updates radial gauge cleanly.
    await tester.tap(find.byKey(const Key('daily_limit_minus_btn')));
    await tester.pump();
    expect(find.text('฿450'), findsOneWidget);
  });
}
