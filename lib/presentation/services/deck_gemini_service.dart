import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../services/gemini_service.dart';
import '../deck_config.dart';

const String kFallbackSinoukSlipAsset =
    'assets/slides/fallback_sinouk_slip.png';
const String kSampleStageSelfieAsset =
    'assets/slides/sample_stage_selfie.png';

/// Loads the bundled calm Kawaii Manga stage selfie PNG for 1-click macOS demos.
Future<Uint8List> loadStageSampleSelfieBytes({AssetBundle? bundle}) async {
  final effectiveBundle = bundle ?? rootBundle;
  final data = await effectiveBundle.load(kSampleStageSelfieAsset);
  return data.buffer.asUint8List();
}

/// Stage-safe [GeminiMascotService] wrapper with instant offline mode and a
/// 60-second live timeout (enough headroom for `gemini-nano-banana-2.1`'s
/// ~25-35s multimodal image generation) that cleanly falls back to the bundled
/// Sinouk Coffee Kawaii Manga slip artwork if conference Wi-Fi stalls or Gemini
/// errors.
class DeckGeminiMascotService extends GeminiMascotService {
  const DeckGeminiMascotService({
    this.timeout = const Duration(seconds: 60),
    this.isOfflineOverride,
    this.fallbackAssetPath = kFallbackSinoukSlipAsset,
    this.fallbackLoader,
    super.customImageGenerator,
    super.customReceiptExtractor,
  });

  final Duration timeout;
  final bool? isOfflineOverride;
  final String fallbackAssetPath;
  final Future<Uint8List> Function()? fallbackLoader;

  bool get _isOffline => isOfflineOverride ?? DeckStageMode.offline;

  Future<Uint8List> _loadFallbackBytes() async {
    if (fallbackLoader != null) {
      return fallbackLoader!();
    }
    final data = await rootBundle.load(fallbackAssetPath);
    return data.buffer.asUint8List();
  }

  @override
  Future<Uint8List?> generateMascotSlipImage({
    required String category,
    required String shopName,
    required String mascotAssetPath,
    Uint8List? selfieBytes,
    bool useV1Prompt = false,
  }) async {
    if (_isOffline) {
      return _loadFallbackBytes();
    }

    try {
      final result = await super
          .generateMascotSlipImage(
            category: category,
            shopName: shopName,
            mascotAssetPath: mascotAssetPath,
            selfieBytes: selfieBytes,
            useV1Prompt: useV1Prompt,
          )
          .timeout(timeout);
      if (result != null && result.isNotEmpty) {
        return result;
      }
    } catch (error) {
      debugPrint(
        'DeckGeminiMascotService falling back to $fallbackAssetPath ($error)',
      );
    }

    return _loadFallbackBytes();
  }
}
