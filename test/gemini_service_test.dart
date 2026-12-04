import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/services/gemini_service.dart';

void main() {
  group('ReceiptExtractionResult', () {
    test('parses valid JSON response and normalizes category', () {
      const raw = '''
```json
{
  "shopName": "Sinouk Coffee Vientiane",
  "amount": 65,
  "category": "coffee",
  "summary": "Iced Latte at Sinouk Coffee"
}
```
''';
      final result = ReceiptExtractionResult.fromRawResponse(raw);
      expect(result.shopName, 'Sinouk Coffee Vientiane');
      expect(result.amount, 65.0);
      expect(result.category, 'Coffee');
      expect(result.summary, contains('Sinouk Coffee'));
    });

    test('falls back gracefully when JSON is malformed', () {
      const raw = 'Spent 120 Baht at Khao Piak Sen shop';
      final result = ReceiptExtractionResult.fromRawResponse(raw);
      expect(result.shopName, isNotEmpty);
      expect(result.amount, 120.0);
      expect(result.category, 'Food');
    });
  });

  group('MascotPromptGenerator', () {
    test('uses gemini-nano-banana-2.1 as the image model', () {
      expect(GeminiMascotService.imageModelName, 'gemini-nano-banana-2.1');
    });

    test(
      'generates dynamic prompt without hardcoded repetitive food props',
      () {
        final prompt = MascotPromptGenerator.generatePrompt(
          category: 'Food',
          shopName: 'Pizza Company Vientiane',
          hasSelfie: true,
        );
        expect(prompt, contains('Food'));
        expect(prompt, contains('Pizza Company Vientiane'));
        expect(prompt, contains('second human image'));
        // Must NOT hardcode 'bowl of noodles' so each shop gets unique imagery
        expect(prompt.toLowerCase(), isNot(contains('bowl of noodles')));
      },
    );

    test('generates V1 sticker prompt', () {
      final prompt = MascotPromptGenerator.generatePromptV1(
        category: 'Travel',
        shopName: 'Patuxai Vientiane',
      );
      expect(prompt, contains('Travel'));
      expect(prompt, contains('Patuxai Vientiane'));
      expect(prompt, contains('die-cut'));
    });
  });

  group('GeminiMascotService with injected generator', () {
    test('returns generated image bytes from custom generator', () async {
      final expectedBytes = Uint8List.fromList([137, 80, 78, 71]);
      final service = GeminiMascotService(
        customImageGenerator: ({
          required category,
          required shopName,
          required mascotAssetPath,
          selfieBytes,
          required useV1Prompt,
        }) async {
          expect(category, 'Coffee');
          expect(shopName, 'Sinouk Coffee');
          expect(mascotAssetPath, 'assets/mascots/mascot2.png');
          expect(useV1Prompt, isFalse);
          return expectedBytes;
        },
      );

      final result = await service.generateMascotSlipImage(
        category: 'Coffee',
        shopName: 'Sinouk Coffee',
        mascotAssetPath: 'assets/mascots/mascot2.png',
      );
      expect(result, equals(expectedBytes));
    });
  });
}
