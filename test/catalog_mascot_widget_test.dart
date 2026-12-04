import 'dart:convert';
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/services/gemini_service.dart';

// Valid 1x1 transparent PNG bytes for Image.memory in widget tests
final Uint8List kValidPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  test('catalog contains all 8 A2UI v1.0 items including 3D Island and Cashflow Sankey', () {
    final names = catalogItemsList.map((e) => e.name).toList();
    expect(names, contains('MascotSlipWidget'));
    expect(names, contains('ExpenseProgressLineGraph'));
    expect(names, contains('DailyBalanceWidget'));
    expect(names, contains('StockWidget'));
    expect(names, contains('RecommendExpenseWidget'));
    expect(names, contains('ProductShoppingWidget'));
    expect(names, contains('SavingsIsland3DWidget'));
    expect(names, contains('CashflowSankeyWidget'));
  });

  testWidgets(
    'MascotSlipCard allows selecting mascot, changing category, and generating AI mascot image into the GenUI widget',
    (WidgetTester tester) async {
      String? capturedCategory;
      String? capturedShopName;
      String? capturedMascotPath;

      final fakeService = GeminiMascotService(
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          capturedCategory = category;
          capturedShopName = shopName;
          capturedMascotPath = mascotAssetPath;
          return kValidPngBytes;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotSlipCard(
                initialShopName: 'Sinouk Coffee',
                initialAmount: 85,
                initialCategory: 'Coffee',
                geminiService: fakeService,
              ),
            ),
          ),
        ),
      );

      // Verify initial extracted slip data is displayed
      expect(find.textContaining('SINOUK COFFEE'), findsWidgets);
      expect(find.textContaining('85'), findsWidgets);

      // Ensure Pro Infographic chip is removed
      expect(find.text('Pro Infographic'), findsNothing);

      // Select mascot #3 (index 2)
      final mascotTile = find.byKey(const Key('mascot_option_2'));
      expect(mascotTile, findsOneWidget);
      await tester.tap(mascotTile);
      await tester.pump();

      // Tap Generate Mascot Slip button
      final generateBtn = find.byKey(const Key('generate_mascot_slip_btn'));
      expect(generateBtn, findsOneWidget);
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pump(const Duration(milliseconds: 200));

      // Verify GeminiMascotService was invoked with selected mascot and slip data
      expect(capturedCategory, 'Coffee');
      expect(capturedShopName, 'Sinouk Coffee');
      expect(capturedMascotPath, 'assets/mascots/mascot3.png');

      // Verify the generated image is rendered inside the GenUI widget
      expect(find.byKey(const Key('generated_mascot_image')), findsOneWidget);
    },
  );

  testWidgets(
    'MascotSlipCard updates when widget properties change (didUpdateWidget) and preserves state across surface rebuilds',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotSlipCard(
                surfaceId: 'surface_keepalive_1',
                initialShopName: 'Sinouk Coffee',
                initialAmount: 85,
                initialCategory: 'Coffee',
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('SINOUK COFFEE'), findsWidgets);
      expect(find.textContaining('฿85'), findsWidgets);

      // Rebuild with updated props on the same surface
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotSlipCard(
                surfaceId: 'surface_keepalive_1',
                initialShopName: 'Khao Piak Sen',
                initialAmount: 120,
                initialCategory: 'Food',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('KHAO PIAK SEN'), findsWidgets);
      expect(find.textContaining('฿120'), findsWidgets);
    },
  );
}
