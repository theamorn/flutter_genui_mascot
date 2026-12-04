import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/three_d/island/savings_banner.dart';
import 'package:gen_ui/three_d/island/savings_fireworks.dart';
import 'package:gen_ui/widgets/charts/stock_portfolio_chart.dart';

void main() {
  test('SavingsIslandData detects >75% celebration tier and formats Baht', () {
    const under = SavingsIslandData(
      goalName: 'Phuket Trip',
      savedAmount: 15000,
      targetAmount: 20000,
    );
    expect(under.isCelebrationTier, isFalse);
    expect(under.fireworkNumberText, '฿15,000');

    final over = under.copyWith(savedAmount: 16500);
    expect(over.isCelebrationTier, isTrue);
    expect(over.percent, 83);
    expect(over.fireworkNumberText, '฿16,500');
  });

  testWidgets('sampleFireworkTextPoints extracts normalized 3D glyph targets', (
    tester,
  ) async {
    final points = await tester.runAsync(
      () => sampleFireworkTextPoints('฿16,500', maxPoints: 240),
    );
    expect(points, isNotNull);
    expect(points!, isNotEmpty);
    expect(points.length, lessThanOrEqualTo(240));
    for (final pt in points) {
      expect(pt.x.isFinite, isTrue);
      expect(pt.y.isFinite, isTrue);
      expect(pt.t, inInclusiveRange(0.0, 1.0));
    }
  });

  testWidgets(
    'SavingsIsland3DWidget slider unlocks >75% bomb + ฿X fireworks CTA live',
    (tester) async {
      final processor = MessageProcessor<ComponentImplementation>(
        catalogs: [storyCatalog],
        defaultVersion: A2uiProtocolVersion.v1_0,
      );
      addTearDown(processor.model.dispose);

      processor.processMessages([
        {
          'version': '1.0',
          'createSurface': {
            'surfaceId': 'island_slider_1',
            'catalogId': kStoryCatalogId,
            'components': [
              {
                'id': 'root',
                'component': 'SavingsIsland3DWidget',
                'goalName': 'PHUKET TRIP',
                'savedAmount': 10000,
                'targetAmount': 20000,
                'message': 'GREAT PACE! 🌴',
              },
            ],
          },
        },
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: A2uiSurface(
                surface: processor.model.getSurface('island_slider_1')!,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('card_savings_slider')), findsOneWidget);
      expect(find.text('EXPLORE 3D ISLAND'), findsOneWidget);

      // Drag the slider toward the right (> 75%) to unlock Bomb + ฿X Fireworks!
      final slider = find.byKey(const Key('card_savings_slider'));
      final rect = tester.getRect(slider);
      await tester.tapAt(Offset(rect.left + rect.width * 0.90, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('LAUNCH 3D ISLAND + 🎆 FIREWORKS'), findsOneWidget);
      expect(find.textContaining('>75% unlocked!'), findsOneWidget);
    },
  );

  testWidgets(
    'Chat routing fixes: Holo Reward renders lanyard, casual chat does not force slip, and top-right menu spawns widgets',
    (tester) async {
      await tester.pumpWidget(
        SmartAssistantApp(
          // Simulate empty/offline LLM stream so fallback intent routing is exercised directly.
          customLlmStream: (_) => const Stream<String>.empty(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Casual chat should NOT spawn MascotSlipWidget.
      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'hello there',
      );
      await tester.tap(find.byKey(const Key('send_message_btn')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(MascotSlipCard), findsNothing);
      expect(
        find.textContaining('quick pulse on your personal finances'),
        findsOneWidget,
      );

      // 2. Prompt mentioning "holographic savings bonus reward lanyard" renders Holo Reward (NOT Phuket Trip!).
      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Show my holographic savings bonus reward lanyard',
      );
      await tester.tap(find.byKey(const Key('send_message_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('holo_lanyard_impulse_btn')), findsOneWidget);
      expect(find.textContaining('PHUKET TRIP'), findsNothing);

      // 3. Top-right Banking Widgets menu spawns selected widget into timeline.
      await tester.tap(find.byKey(const Key('catalog_preview_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('A2UI v1.0 Banking Widgets'), findsOneWidget);
      await tester.tap(find.byKey(const Key('catalog_menu_item_StockWidget')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('A2UI v1.0 Banking Widgets'), findsNothing);
      await tester.drag(
        find.byKey(const Key('chat_timeline_list')),
        const Offset(0, -600),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byType(PortfolioAllocationDonut, skipOffstage: false),
        findsOneWidget,
      );
    },
  );
}
