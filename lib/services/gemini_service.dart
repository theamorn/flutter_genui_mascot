import 'dart:convert';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Supported expense categories across both ai_mascot and flutter_genui.
const List<String> kExpenseCategories = <String>[
  'Food',
  'Coffee',
  'Shopping',
  'Bill',
  'Entertainment',
  'Invest',
  'Travel',
  'Health',
];

/// Available base mascot assets from ai_mascot.
const List<String> kMascotAssets = <String>[
  'assets/mascots/mascot1.png',
  'assets/mascots/mascot2.png',
  'assets/mascots/mascot3.png',
  'assets/mascots/mascot4.png',
  'assets/mascots/mascot5.png',
];

/// Structured result extracted by Gemini Vision from a payment slip or food photo.
class ReceiptExtractionResult {
  final String shopName;
  final double amount;
  final String category;
  final String summary;

  const ReceiptExtractionResult({
    required this.shopName,
    required this.amount,
    required this.category,
    required this.summary,
  });

  static String normalizeCategory(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Food';
    final lower = raw.trim().toLowerCase();
    for (final cat in kExpenseCategories) {
      if (cat.toLowerCase() == lower || lower.contains(cat.toLowerCase())) {
        return cat;
      }
    }
    if (lower.contains('cafe') ||
        lower.contains('latte') ||
        lower.contains('espresso') ||
        lower.contains('tea') ||
        lower.contains('drink')) {
      return 'Coffee';
    }
    if (lower.contains('flight') ||
        lower.contains('hotel') ||
        lower.contains('taxi') ||
        lower.contains('grab') ||
        lower.contains('mrt') ||
        lower.contains('bts') ||
        lower.contains('bus') ||
        lower.contains('transport')) {
      return 'Travel';
    }
    if (lower.contains('market') ||
        lower.contains('mall') ||
        lower.contains('store') ||
        lower.contains('buy')) {
      return 'Shopping';
    }
    if (lower.contains('movie') ||
        lower.contains('game') ||
        lower.contains('concert')) {
      return 'Entertainment';
    }
    if (lower.contains('electric') ||
        lower.contains('water') ||
        lower.contains('internet') ||
        lower.contains('utility')) {
      return 'Bill';
    }
    if (lower.contains('stock') || lower.contains('crypto')) {
      return 'Invest';
    }
    if (lower.contains('hospital') ||
        lower.contains('pharmacy') ||
        lower.contains('clinic')) {
      return 'Health';
    }
    return 'Food';
  }

  factory ReceiptExtractionResult.fromJson(Map<String, Object?> json) {
    final shop = (json['shopName'] ?? json['shop_name'] ?? 'Local Merchant')
        .toString()
        .trim();
    final rawAmount = json['amount'];
    double parsedAmount = 100.0;
    if (rawAmount is num) {
      parsedAmount = rawAmount.toDouble();
    } else if (rawAmount is String) {
      final cleaned = rawAmount.replaceAll(RegExp(r'[^0-9.]'), '');
      parsedAmount = double.tryParse(cleaned) ?? 100.0;
    }
    final category = normalizeCategory(json['category']?.toString());
    final summary =
        (json['summary'] ?? '$category expense at $shop').toString().trim();

    return ReceiptExtractionResult(
      shopName: shop.isEmpty ? 'Local Merchant' : shop,
      amount: parsedAmount,
      category: category,
      summary: summary,
    );
  }

  factory ReceiptExtractionResult.fromRawResponse(String rawText) {
    final trimmed = rawText.trim();
    // Extract JSON block if fenced or embedded
    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(trimmed);
    if (jsonMatch != null) {
      try {
        final decoded = jsonDecode(jsonMatch.group(0)!);
        if (decoded is Map<String, Object?>) {
          return ReceiptExtractionResult.fromJson(decoded);
        }
      } catch (_) {
        // Fall through to heuristic extraction
      }
    }

    // Heuristic fallback from plain text
    final amountMatch = RegExp(r'(\d+(?:,\d{3})*(?:\.\d+)?)').firstMatch(trimmed);
    final amount = amountMatch != null
        ? (double.tryParse(amountMatch.group(1)!.replaceAll(',', '')) ?? 100.0)
        : 100.0;
    final atMatch = RegExp(
      r'(?:at|from)\s+([A-Za-z0-9\s]+?)(?:\s+(?:on|for|with|to)\b|,|$)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    final shopName = atMatch != null
        ? atMatch.group(1)!.trim()
        : (trimmed.isNotEmpty && trimmed.length < 40 ? trimmed : 'Sinouk Coffee');
    final category = normalizeCategory(trimmed);

    return ReceiptExtractionResult(
      shopName: shopName,
      amount: amount,
      category: category,
      summary: trimmed.isNotEmpty
          ? trimmed
          : '$category expense at $shopName ($amount)',
    );
  }
}

/// Prompt generator upgraded from ai_mascot/lib/services/gemini_service.dart
class MascotPromptGenerator {
  static const Map<String, String> _categoryVibes = <String, String>{
    'Food': 'culinary, dining, or street-food vibe',
    'Coffee': 'cafe, specialty drink, or bakery vibe',
    'Shopping': 'retail therapy, fashion, or unboxing vibe',
    'Bill': 'organized utility, digital payment, or adulting achievement vibe',
    'Entertainment': 'music, gaming, cinema, or night-out party vibe',
    'Invest': 'wealth-building, market momentum, or smart growth vibe',
    'Travel': 'journey, exploration, transit, or vacation adventure vibe',
    'Health': 'fitness, self-care, medical, or wellness vitality vibe',
  };

  static String generatePrompt({
    required String category,
    required String shopName,
    bool hasSelfie = true,
  }) {
    final categoryVibe =
        _categoryVibes[category] ?? 'everyday lifestyle activity vibe';

    if (!hasSelfie) {
      return '''
Create a new mascot illustration using the [first mascot image] as the base character.

1. Art Style & Core Identity:
- Derive the exact art style, color palette, shading, and fundamental body shape/identity directly from the [first mascot image].
2. Dynamic Theme & Creativity ("$shopName" — $category):
- Capture a $categoryVibe tailored specifically to "$shopName".
- Infer what kind of product, dish, drink, or service "$shopName" is known for, and invent a fresh, playful action pose and unique thematic props/accessories around that specific merchant so every generation feels one-of-a-kind.
3. Background:
- Isolate the character on a clean, pure white background.
''';
    }

    return '''
Create a new mascot illustration by blending the [first mascot image] and the [second human image].

1. Art Style & Core Body (from the [first mascot image]):
- Derive the art style, rendering technique, color palette, and fundamental chibi body shape directly from the [first mascot image].
2. Human Likeness (from the [second human image]):
- Incorporate the distinct visual characteristics of the person in the [second human image]—their facial features, expression, hairstyle, glasses/accessories, and attire—so the resulting mascot clearly resembles that human while strictly keeping the artistic style and core body of the first mascot.
3. Dynamic Theme & Uniqueness ("$shopName" — $category):
- Give the character a spontaneous, expressive posture and creative props inspired specifically by "$shopName" ($category — $categoryVibe).
- Infer the signature items, atmosphere, or activity associated with "$shopName" rather than repeating generic props, making the scene uniquely tailored to this purchase.
4. Background:
- The background of the final image must be pure white.
''';
  }

  static String generatePromptV1({
    required String category,
    required String shopName,
    bool hasSelfie = false,
  }) {
    final categoryVibe =
        _categoryVibes[category] ?? 'everyday lifestyle activity vibe';

    return '''
Create a high-resolution, print-quality die-cut digital sticker.

1. Character & Style:
- Keep the exact character design and illustration style of the provided mascot image${hasSelfie ? ', blended with the hairstyle, facial expression, and accessories of the person in the second human image' : ''}.
2. Dynamic Theme & Pose ($category — "$shopName"):
- Invent a fun, expressive pose and unique props specifically inspired by "$shopName" ($categoryVibe).
3. Die-Cut Sticker Finish:
- Isolate the character on a plain pure white background with a thick, crisp white die-cut sticker border suitable for printing and cutting out.
''';
  }
}

typedef CustomMascotImageGenerator = Future<Uint8List?> Function({
  required String category,
  required String shopName,
  required String mascotAssetPath,
  Uint8List? selfieBytes,
  required bool useV1Prompt,
});

typedef CustomReceiptExtractor = Future<ReceiptExtractionResult> Function(
  Uint8List imageBytes, {
  String? userHint,
});

/// Sniffs the image MIME type from file header magic bytes so photos picked
/// from macOS Finder or iOS Photos (PNG, WebP, GIF, HEIC, JPEG) always declare
/// an accurate `InlineDataPart` MIME type to Gemini.
String detectImageMimeType(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    if (brand == 'heic' ||
        brand == 'heix' ||
        brand == 'hevc' ||
        brand == 'hevx' ||
        brand == 'mif1' ||
        brand == 'msf1') {
      return 'image/heic';
    }
  }
  return 'image/jpeg';
}

/// On ad-hoc signed macOS builds (`CODE_SIGN_IDENTITY = "-"`), App Check's
/// default token cache writes to macOS Data Protection Keychain and throws
/// `errSecMissingEntitlement (-34018)`. Requesting limited-use App Check tokens
/// exchanges the debug token cleanly without writing to Data Protection Keychain.
bool shouldUseLimitedUseAppCheckTokens({
  TargetPlatform? platform,
  bool isWeb = kIsWeb,
}) {
  if (isWeb) return false;
  return (platform ?? defaultTargetPlatform) == TargetPlatform.macOS;
}

/// Unified Firebase AI Logic service for both slip OCR extraction and Mascot image generation.
class GeminiMascotService {
  static const String chatModelName = 'gemini-4-hydrogen';
  static const String imageModelName = 'gemini-nano-banana-2.1';

  final CustomMascotImageGenerator? customImageGenerator;
  final CustomReceiptExtractor? customReceiptExtractor;

  const GeminiMascotService({
    this.customImageGenerator,
    this.customReceiptExtractor,
  });

  /// Uses Gemini Vision (`firebase_ai`) to read a payment slip or food photo
  /// and extract shopName, amount, and guessed category.
  Future<ReceiptExtractionResult> extractReceiptFromImage(
    Uint8List imageBytes, {
    String? userHint,
  }) async {
    if (customReceiptExtractor != null) {
      return customReceiptExtractor!(imageBytes, userHint: userHint);
    }

    final promptText = '''
Analyze this payment slip, receipt, or item photo.
${userHint != null && userHint.isNotEmpty ? 'User note: $userHint' : ''}
Extract the merchant/shop name, the total amount (as a number), and guess the best category from this list:
[Food, Coffee, Shopping, Bill, Entertainment, Invest, Travel, Health].

Respond ONLY with valid JSON in this exact format:
{
  "shopName": "Merchant or item name",
  "amount": 120,
  "category": "Coffee",
  "summary": "Short 1-sentence description of what was purchased"
}
''';

    final content = [
      Content.multi([
        InlineDataPart(detectImageMimeType(imageBytes), imageBytes),
        TextPart(promptText),
      ]),
    ];

    final useLimitedAppCheck = shouldUseLimitedUseAppCheckTokens();
    try {
      final model = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: useLimitedAppCheck,
      ).generativeModel(
        model: chatModelName,
      );
      final response = await model.generateContent(content);
      if (response.text != null && response.text!.isNotEmpty) {
        return ReceiptExtractionResult.fromRawResponse(response.text!);
      }
    } catch (e) {
      debugPrint('GoogleAI receipt extraction fallback to agentPlatform: $e');
      try {
        final vertexModel = FirebaseAI.agentPlatform(
          location: 'global',
          useLimitedUseAppCheckTokens: useLimitedAppCheck,
        ).generativeModel(
          model: chatModelName,
        );
        final response = await vertexModel.generateContent(content);
        if (response.text != null && response.text!.isNotEmpty) {
          return ReceiptExtractionResult.fromRawResponse(response.text!);
        }
      } catch (innerError) {
        debugPrint('Vertex receipt extraction failed: $innerError');
      }
    }

    return ReceiptExtractionResult.fromRawResponse(
      userHint?.isNotEmpty == true ? userHint! : 'Spent 85 Baht at Sinouk Coffee',
    );
  }

  /// Generates a personalized mascot image using `firebase_ai` (`gemini-nano-banana-2.1`)
  /// by blending the chosen mascot asset, optional user selfie, and the expense's category & shopName.
  Future<Uint8List?> generateMascotSlipImage({
    required String category,
    required String shopName,
    required String mascotAssetPath,
    Uint8List? selfieBytes,
    bool useV1Prompt = false,
  }) async {
    if (customImageGenerator != null) {
      return customImageGenerator!(
        category: category,
        shopName: shopName,
        mascotAssetPath: mascotAssetPath,
        selfieBytes: selfieBytes,
        useV1Prompt: useV1Prompt,
      );
    }

    // Load chosen mascot asset bytes
    final ByteData mascotByteData = await rootBundle.load(mascotAssetPath);
    final Uint8List mascotBytes = mascotByteData.buffer.asUint8List();
    final InlineDataPart imagePartMascot = InlineDataPart(
      detectImageMimeType(mascotBytes),
      mascotBytes,
    );

    final String promptString = useV1Prompt
        ? MascotPromptGenerator.generatePromptV1(
            category: category,
            shopName: shopName,
            hasSelfie: selfieBytes != null,
          )
        : MascotPromptGenerator.generatePrompt(
            category: category,
            shopName: shopName,
            hasSelfie: selfieBytes != null,
          );
    final TextPart promptPart = TextPart(promptString);

    final List<Part> parts = <Part>[imagePartMascot];
    if (selfieBytes != null) {
      parts.add(InlineDataPart(detectImageMimeType(selfieBytes), selfieBytes));
    }
    parts.add(promptPart);

    final List<Content> finalPrompt = [Content.multi(parts)];
    final GenerationConfig genConfig = GenerationConfig(
      temperature: 1.0,
      responseModalities: const [
        ResponseModalities.text,
        ResponseModalities.image,
      ],
    );

    final useLimitedAppCheck = shouldUseLimitedUseAppCheckTokens();
    try {
      final model = FirebaseAI.agentPlatform(
        location: 'global',
        useLimitedUseAppCheckTokens: useLimitedAppCheck,
      ).generativeModel(
        model: imageModelName,
        generationConfig: genConfig,
      );
      final response = await model.generateContent(finalPrompt);
      if (response.inlineDataParts.isNotEmpty) {
        return response.inlineDataParts.first.bytes;
      }
    } catch (e) {
      debugPrint(
        'agentPlatform ($imageModelName) failed ($e), trying googleAI...',
      );
    }

    final fallbackModel = FirebaseAI.googleAI(
      useLimitedUseAppCheckTokens: useLimitedAppCheck,
    ).generativeModel(
      model: imageModelName,
      generationConfig: genConfig,
    );
    final fallbackResponse = await fallbackModel.generateContent(finalPrompt);
    if (fallbackResponse.inlineDataParts.isNotEmpty) {
      return fallbackResponse.inlineDataParts.first.bytes;
    }
    return null;
  }
}
