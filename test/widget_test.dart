import 'dart:convert';
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/services/gemini_service.dart';

final Uint8List kTestPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  test('AppCheck debug token is not hardcoded and resolves cleanly from dart-define', () {
    expect(kAppCheckDebugToken, isEmpty);
    expect(resolveAppCheckDebugToken(''), isNull);
    expect(resolveAppCheckDebugToken('   '), isNull);
    expect(resolveAppCheckDebugToken('  demo-token-123  '), 'demo-token-123');
  });

  testWidgets(
    'End-to-end A2UI v1.0 flow: prompt in chat -> renders MascotSlipWidget -> generates AI mascot image inside widget',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool imageGenCalled = false;

      final fakeGeminiService = GeminiMascotService(
        customReceiptExtractor: (bytes, {userHint}) async {
          return const ReceiptExtractionResult(
            shopName: 'Sinouk Coffee Vientiane',
            amount: 95,
            category: 'Coffee',
            summary: 'Iced Latte at Sinouk Coffee',
          );
        },
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          imageGenCalled = true;
          return kTestPngBytes;
        },
      );

      await tester.pumpWidget(
        SmartAssistantApp(
          geminiService: fakeGeminiService,
          customLlmStream: (promptText) async* {
            yield '''
Here is your interactive expense slip generator for Sinouk Coffee!
<a2ui-json>
[
  {"version": "1.0", "createSurface": {"surfaceId": "slip_surface_1", "catalogId": "story_catalog", "components": [{"id": "root", "component": "MascotSlipWidget", "shopName": "Sinouk Coffee Vientiane", "amount": 95, "category": "Coffee"}]}}
]
</a2ui-json>
''';
          },
        ),
      );

      await tester.pump();

      final inputField = find.byKey(const Key('chat_input_field'));
      expect(inputField, findsOneWidget);
      await tester.enterText(
        inputField,
        'Spent 95 Baht at Sinouk Coffee on iced latte',
      );
      await tester.tap(find.byKey(const Key('send_message_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('SINOUK COFFEE VIENTIANE'), findsWidgets);
      expect(find.textContaining('฿95'), findsWidgets);

      final mascot1 = find.byKey(const Key('mascot_option_1'));
      await tester.ensureVisible(mascot1);
      await tester.tap(mascot1);
      await tester.pump();

      final generateBtn = find.byKey(const Key('generate_mascot_slip_btn'));
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(imageGenCalled, isTrue);
      expect(find.byKey(const Key('generated_mascot_image')), findsOneWidget);
    },
  );

  testWidgets(
    'Generate other UI then go back to Mascot generator UI (even when LLM reuses surfaceId) -> updates cell properly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int turn = 0;
      bool imageGenCalled = false;

      final fakeGeminiService = GeminiMascotService(
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          imageGenCalled = true;
          return kTestPngBytes;
        },
      );

      await tester.pumpWidget(
        SmartAssistantApp(
          geminiService: fakeGeminiService,
          customLlmStream: (promptText) async* {
            turn++;
            if (turn == 1) {
              // Turn 1: DailyBalanceWidget with legacy fenced JSON + surfaceId "surface_1"
              yield '''
Here is your daily balance:
```json
{"version": "v0.9", "createSurface": {"surfaceId": "surface_1", "catalogId": "story_catalog", "sendDataModel": true}}
```
```json
{"version": "v0.9", "updateComponents": {"surfaceId": "surface_1", "components": [{"id": "root", "component": "DailyBalanceWidget", "dailyLimit": 500, "leftForDinner": 330, "expenses": [{"name": "Coffee", "amount": 85}]}]}}
```
''';
            } else {
              // Turn 2: LLM reuses "surface_1" for MascotSlipWidget!
              yield '''
Here is your Mascot Slip generator:
<a2ui-json>
[
  {"version": "1.0", "createSurface": {"surfaceId": "surface_1", "catalogId": "story_catalog", "components": [{"id": "root", "component": "MascotSlipWidget", "shopName": "Joma Bakery Vientiane", "amount": 150, "category": "Food"}]}}
]
</a2ui-json>
''';
            }
          },
        ),
      );
      await tester.pump();

      final inputField = find.byKey(const Key('chat_input_field'));
      await tester.enterText(inputField, 'Show my daily balance');
      await tester.tap(find.byKey(const Key('send_message_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Daily HUD Check-in'), findsOneWidget);

      await tester.enterText(
        inputField,
        'Spent 150 Baht at Joma Bakery Vientiane, generate slip',
      );
      await tester.tap(find.byKey(const Key('send_message_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('JOMA BAKERY VIENTIANE'), findsWidgets);
      expect(find.textContaining('฿150'), findsWidgets);

      final generateBtn = find.byKey(const Key('generate_mascot_slip_btn'));
      await tester.ensureVisible(generateBtn);
      await tester.pump();
      await tester.tap(generateBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(imageGenCalled, isTrue);
      expect(find.byKey(const Key('generated_mascot_image')), findsOneWidget);
    },
  );
}
