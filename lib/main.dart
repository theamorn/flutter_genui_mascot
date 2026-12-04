import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:a2ui_agent/a2ui_agent.dart';
import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:firebase_ai/firebase_ai.dart' as fbai;
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'catalog.dart';
import 'firebase_options.dart';
import 'pages/selfie_camera_page.dart';
import 'services/gemini_service.dart';
import 'three_d/holo_lanyard/holo_reward_lanyard_card.dart';

String _formatDisplayDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final day = date.day.toString().padLeft(2, '0');
  return '$day ${months[date.month - 1]} ${date.year}';
}

String _formatDisplayTime(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

typedef CustomLlmStreamCallback = Stream<String> Function(String promptText);

/// Optional Firebase App Check debug token supplied at build/run time via
/// `--dart-define=APP_CHECK_DEBUG_TOKEN=...` or `--dart-define-from-file=.env.local.json`.
/// Never hardcode real Firebase App Check debug tokens in source control.
const String kAppCheckDebugToken = String.fromEnvironment(
  'APP_CHECK_DEBUG_TOKEN',
  defaultValue: '',
);

/// Returns a trimmed non-empty App Check debug token, or `null` so Firebase
/// generates an ephemeral local debug token when none was supplied.
String? resolveAppCheckDebugToken([String raw = kAppCheckDebugToken]) {
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final debugToken = resolveAppCheckDebugToken();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(
        debugToken: debugToken,
      ),
      providerApple: AppleDebugProvider(
        debugToken: debugToken,
      ),
    );
  } catch (e) {
    debugPrint('Firebase initialization warning: $e');
  }

  runApp(const SmartAssistantApp());
}

class SmartAssistantApp extends StatelessWidget {
  final GeminiMascotService? geminiService;
  final CustomLlmStreamCallback? customLlmStream;

  const SmartAssistantApp({
    super.key,
    this.geminiService,
    this.customLlmStream,
  });

  @override
  Widget build(BuildContext context) {
    if (geminiService != null) {
      activeGeminiService = geminiService!;
    }
    return MaterialApp(
      title: 'SmartBank AI',
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F7FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: kBankPrimary,
          brightness: Brightness.light,
          primary: kBankPrimary,
          secondary: kBankEmerald,
          surface: Colors.white,
        ),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: kBankNavy),
        ),
        useMaterial3: true,
      ),
      home: ChatScreen(
        geminiService: geminiService ?? activeGeminiService,
        customLlmStream: customLlmStream,
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}

/// A web source citation returned by Gemini Grounding with Google Search.
class GroundingSource {
  final String title;
  final String uri;

  const GroundingSource({
    required this.title,
    required this.uri,
  });
}

/// Builds the Firebase AI [fbai.Tool] list for chat sessions.
/// Returns `[fbai.Tool.googleSearch()]` when [enableGoogleSearch] is true so
/// Gemini can fetch real-time web information (exchange rates, live prices,
/// latest releases, news, weather, etc.).
List<fbai.Tool>? buildChatGroundingTools({bool enableGoogleSearch = true}) {
  if (!enableGoogleSearch) return null;
  return <fbai.Tool>[fbai.Tool.googleSearch()];
}

/// Extracts deduplicated web citations from Gemini [fbai.GroundingChunk]s.
List<GroundingSource> extractGroundingSources(
  Iterable<fbai.GroundingChunk> chunks,
) {
  final seenUris = <String>{};
  final sources = <GroundingSource>[];
  for (final chunk in chunks) {
    final web = chunk.web;
    if (web == null) continue;
    final uri = web.uri?.trim() ?? '';
    if (uri.isEmpty || !seenUris.add(uri)) continue;
    final rawTitle = web.title?.trim();
    final rawDomain = web.domain?.trim();
    final parsedHost = Uri.tryParse(uri)?.host.trim();
    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : (rawDomain != null && rawDomain.isNotEmpty)
            ? rawDomain
            : (parsedHost != null && parsedHost.isNotEmpty)
                ? parsedHost
                : 'Source';
    sources.add(GroundingSource(title: title, uri: uri));
  }
  return sources;
}

/// Extracts clickable Google Search suggestion chips from `searchEntryPoint`
/// HTML (`<a href="...">label</a>`) as required by Firebase AI Logic's
/// Grounding with Google Search display guidelines, falling back to
/// `webSearchQueries` when HTML chips are absent.
List<GroundingSource> extractSearchSuggestions({
  String? renderedContent,
  Iterable<String> webSearchQueries = const <String>[],
}) {
  final seen = <String>{};
  final chips = <GroundingSource>[];

  if (renderedContent != null && renderedContent.isNotEmpty) {
    final anchorRegex = RegExp(
      r'''<a\b[^>]*\bhref=["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );
    final tagStripper = RegExp(r'<[^>]+>');
    for (final match in anchorRegex.allMatches(renderedContent)) {
      final rawHref = (match.group(1) ?? '')
          .replaceAll('&amp;', '&')
          .trim();
      final rawLabel = (match.group(2) ?? '')
          .replaceAll(tagStripper, '')
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'")
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (rawHref.isEmpty || rawLabel.isEmpty) continue;
      if (seen.add(rawLabel.toLowerCase())) {
        chips.add(GroundingSource(title: rawLabel, uri: rawHref));
      }
    }
  }

  if (chips.isEmpty) {
    for (final query in webSearchQueries) {
      final trimmed = query.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) continue;
      final url = Uri.https('www.google.com', '/search', {'q': trimmed});
      chips.add(GroundingSource(title: trimmed, uri: url.toString()));
    }
  }

  return chips;
}

/// Represents a chat timeline item (User text/image, AI text, or A2UI surface).
class TimelineItem {
  final bool isUser;
  String? text;
  final String? surfaceId;
  final Uint8List? imageBytes;
  final List<GroundingSource> groundingSources;
  final List<GroundingSource> searchSuggestions;

  TimelineItem({
    required this.isUser,
    this.text,
    this.surfaceId,
    this.imageBytes,
    this.groundingSources = const <GroundingSource>[],
    this.searchSuggestions = const <GroundingSource>[],
  });
}

class ChatScreen extends StatefulWidget {
  final GeminiMascotService geminiService;
  final CustomLlmStreamCallback? customLlmStream;
  final ValueListenable<String?>? externalPromptTrigger;
  final ValueListenable<int>? externalResetTrigger;
  final bool offlineMode;
  final bool enableGoogleSearchGrounding;
  final Duration llmTimeout;
  final Future<Uint8List?> Function(BuildContext context)? onCustomSlipPick;

  const ChatScreen({
    super.key,
    this.geminiService = const GeminiMascotService(),
    this.customLlmStream,
    this.externalPromptTrigger,
    this.externalResetTrigger,
    this.offlineMode = false,
    this.enableGoogleSearchGrounding = true,
    this.llmTimeout = const Duration(seconds: 45),
    this.onCustomSlipPick,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final MessageProcessor<ComponentImplementation> _processor;
  late final DirectJsonParser _a2uiParser;
  late final String _systemPrompt;
  fbai.ChatSession? _firebaseChatSession;

  Subscription? _surfaceCreatedSub;
  Subscription? _surfaceDeletedSub;
  Subscription? _actionSub;
  Subscription? _errorSub;

  final List<TimelineItem> _timeline = <TimelineItem>[];
  bool _isWaiting = false;
  int _surfaceCounter = 0;
  int _resetGeneration = 0;

  double _lastScrollPixels = 0.0;
  DateTime _lastScrollTime = DateTime.now();

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onTimelineScroll);

    final now = DateTime.now();
    final today = _formatDisplayDate(now);
    final currentTime = _formatDisplayTime(now);

    final a2uiPromptSpec = DirectJsonPromptGenerator([storyCatalog]).generate();
    _systemPrompt = '''
You are Bank's friendly, insightful Personal Finance Assistant.
Help the user with ANY personal finance question — budgeting, daily spending decisions, affordability checks, saving faster for goals, cashflow optimization, investments, and logging expenses.

Style & behavior:
- Talk naturally like a trusted personal money coach. Never talk about "SmartBank AI", "A2UI", or tell the user to "tap buttons" unless they ask how the app works.
- Always answer the user's question directly using their real personal financial numbers in <Information> below, and keep replies concise, warm, and actionable.
- When an interactive visual card/chart/3D view makes your answer clearer or more useful, include the most relevant component from `$kStoryCatalogId`:
  - Logging an expense, buying food/coffee/items, or scanning a receipt/slip -> `MascotSlipWidget` (`shopName`, `amount`, `category`).
  - Monthly spending trend, burn rate, or budget pacing -> `ExpenseProgressLineGraph` (`progressPercentage`, `daysLeft`).
  - Today's balance, daily spending limit, or remaining dinner budget -> `DailyBalanceWidget` (`dailyLimit`, `leftForDinner`, `expenses`).
  - Stocks, investments, Google/Apple holdings, or portfolio check -> `StockWidget` (`stocks`, `reassuranceMessage`).
  - Budget rewards, savings bonus, voucher, or holo reward pass -> `RecommendExpenseWidget` (`rewardAvailable`, `title`, `promoCode`).
  - Shopping, buying a gadget, or checking out headphones -> `ProductShoppingWidget` (`productId`, `name`, `price`, `specs`, `url`).
  - Savings goal progress, Phuket trip fund, or 3D savings island -> `SavingsIsland3DWidget` (`goalName`, `savedAmount`, `targetAmount`, `message`).
  - Salary allocation, monthly cashflow, or where income goes -> `CashflowSankeyWidget` (`totalIncome`, `flows`).
- For general personal finance advice, affordability questions, greetings, or open-ended money chats where no card is needed -> reply naturally in helpful text ONLY (no forced widget).
- You have live Google Search grounding enabled: whenever the user asks for up-to-date or real-time facts (such as today's exchange rates, live stock prices, current news, weather, or latest SDK releases), use Google Search to answer with the latest verified information instead of saying you lack real-time access.

<Information>
Today: $today
Current time: $currentTime
Name: Amorn (Bank)
Monthly Salary: 30,000 Baht
Monthly Budget Cap: 15,000 Baht (Currently spent: 12,000 Baht — 10 days left)
Daily Spending Target: 500 Baht (Spent today: 170 Baht — 330 Baht left for dinner)
Savings Goal: Phuket Trip — saved 12,000 Baht out of 20,000 Baht (60%)
Transactions Today:
  - Coffee: 50 Baht
  - Lunch: 80 Baht
  - MRT to work: 40 Baht
Investments:
  - Google (GOOG): 10 shares at 150 USD
  - Apple (AAPL): 5 shares at 300 USD
</Information>

$a2uiPromptSpec
''';

    _processor = MessageProcessor<ComponentImplementation>(
      catalogs: [storyCatalog],
      defaultVersion: A2uiProtocolVersion.v1_0,
      validationConfig: null,
    );
    _a2uiParser = DirectJsonParser([storyCatalog]);

    _surfaceCreatedSub = _processor.model.onSurfaceCreated.subscribe((surface) {
      if (!mounted) return;
      setState(() {
        final alreadyExists = _timeline.any(
          (item) => item.surfaceId == surface.id,
        );
        if (!alreadyExists) {
          _timeline.add(TimelineItem(isUser: false, surfaceId: surface.id));
        }
      });
      _scrollToBottom();
    });

    _surfaceDeletedSub = _processor.model.onSurfaceDeleted.subscribe((id) {
      if (!mounted) return;
      setState(() {
        _timeline.removeWhere((item) => item.surfaceId == id);
      });
    });

    _actionSub = _processor.model.onAction.subscribe(_handleA2uiAction);
    _errorSub = _processor.model.onError.subscribe((err) {
      debugPrint('A2UI surface error: ${err.code} ${err.message}');
    });

    _timeline.add(
      TimelineItem(
        isUser: false,
        text:
            'Hi Bank! I\'m your Personal Finance Assistant. Ask me anything about your spending, daily budget, savings goals, cashflow, or investments—or snap a receipt anytime.',
      ),
    );

    widget.externalPromptTrigger?.addListener(_onExternalPromptTrigger);
    widget.externalResetTrigger?.addListener(_onExternalResetTrigger);
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
      oldWidget.externalPromptTrigger,
      widget.externalPromptTrigger,
    )) {
      oldWidget.externalPromptTrigger?.removeListener(_onExternalPromptTrigger);
      widget.externalPromptTrigger?.addListener(_onExternalPromptTrigger);
    }
    if (!identical(
      oldWidget.externalResetTrigger,
      widget.externalResetTrigger,
    )) {
      oldWidget.externalResetTrigger?.removeListener(_onExternalResetTrigger);
      widget.externalResetTrigger?.addListener(_onExternalResetTrigger);
    }
  }

  void _onExternalPromptTrigger() {
    final prompt = widget.externalPromptTrigger?.value?.trim();
    if (prompt == null || prompt.isEmpty || !mounted) return;
    unawaited(_sendMessage(prompt));
  }

  void _onExternalResetTrigger() {
    if (!mounted) return;
    _resetGeneration++;
    final surfaceIds = _processor.model.allSurfaces
        .map((s) => s.id)
        .toList(growable: false);
    for (final id in surfaceIds) {
      try {
        _processor.processMessages([
          {
            'version': '1.0',
            'deleteSurface': {'surfaceId': id},
          },
        ]);
      } catch (_) {
        // Ignore cleanup errors on already-removed surfaces.
      }
    }
    _firebaseChatSession = null;
    setState(() {
      _isWaiting = false;
      _timeline
        ..clear()
        ..add(
          TimelineItem(
            isUser: false,
            text:
                'Hi Bank! I\'m your Personal Finance Assistant. Ask me anything about your spending, daily budget, savings goals, cashflow, or investments—or snap a receipt anytime.',
          ),
        );
    });
  }

  void _onTimelineScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final now = DateTime.now();
    final dt = now.difference(_lastScrollTime).inMicroseconds / 1e6;
    final delta = pos.pixels - _lastScrollPixels;
    _lastScrollPixels = pos.pixels;
    _lastScrollTime = now;
    if (dt <= 0.0005 || delta.abs() < 0.05) return;

    final maxExtent = pos.maxScrollExtent > 0 ? pos.maxScrollExtent : 1.0;
    final progress = ((pos.pixels / maxExtent) * 2.0 - 1.0).clamp(-1.0, 1.0);
    final velocity = (delta / dt).clamp(-2600.0, 2600.0);
    chatTimelineScrollNotifier.value = (
      progress: progress,
      velocity: velocity,
    );
  }

  void _handleA2uiAction(A2uiRendererAction action) {
    if (action.name == 'buy_now') {
      final url = action.context['url']?.toString() ?? '';
      if (url.isNotEmpty) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
      }
    }
  }

  fbai.ChatSession _getOrCreateFirebaseChat() {
    if (_firebaseChatSession != null) return _firebaseChatSession!;
    final model = fbai.FirebaseAI.googleAI(
      useLimitedUseAppCheckTokens: shouldUseLimitedUseAppCheckTokens(),
    ).generativeModel(
      model: GeminiMascotService.chatModelName,
      systemInstruction: fbai.Content.system(_systemPrompt),
      tools: buildChatGroundingTools(
        enableGoogleSearch: widget.enableGoogleSearchGrounding,
      ),
    );
    _firebaseChatSession = model.startChat();
    return _firebaseChatSession!;
  }

  /// Extracts conversational prose + A2UI messages from `<a2ui-json>` blocks
  /// (using `a2ui_agent`'s [DirectJsonParser]) as well as legacy fenced
  /// ```` ```json ```` blocks, normalizing to A2UI v1.0 and deduplicating any
  /// colliding surface IDs so every turn renders a fresh timeline card.
  ({String text, List<Map<String, Object?>> messages}) _extractA2uiTurn(
    String rawOutput,
    Set<String> existingSurfaceIds,
    int turnId,
  ) {
    final rawMessages = <Map<String, Object?>>[];
    final proseParts = <String>[];

    // 1. Primary path: official <a2ui-json> blocks via a2ui_agent DirectJsonParser.
    if (_a2uiParser.hasFormatContent(rawOutput)) {
      for (final part in _a2uiParser.unwrap(rawOutput)) {
        switch (part) {
          case TextPart(:final String text):
            final trimmed = text.trim();
            if (trimmed.isNotEmpty) proseParts.add(trimmed);
          case RawA2uiPart(:final String a2uiRaw):
            _decodeJsonChunkInto(a2uiRaw, rawMessages);
        }
      }
    } else {
      // 2. Fallback parser for fenced ```json blocks (backwards compatible).
      final fenceRegex = RegExp(
        r'```(?:json)?\s*([\s\S]*?)```',
        multiLine: true,
      );
      var lastIndex = 0;
      for (final match in fenceRegex.allMatches(rawOutput)) {
        final before = rawOutput.substring(lastIndex, match.start).trim();
        if (before.isNotEmpty) proseParts.add(before);
        _decodeJsonChunkInto(match.group(1) ?? '', rawMessages);
        lastIndex = match.end;
      }
      final after = rawOutput.substring(lastIndex).trim();
      if (after.isNotEmpty) proseParts.add(after);

      // 3. Raw JSON fallback if the LLM emitted bare JSON without tags/fences.
      if (rawMessages.isEmpty &&
          (rawOutput.contains('"createSurface"') ||
              rawOutput.contains('"updateComponents"'))) {
        final jsonMatch = RegExp(r'(\[[\s\S]*\]|\{[\s\S]*\})').firstMatch(rawOutput);
        if (jsonMatch != null) {
          _decodeJsonChunkInto(jsonMatch.group(0)!, rawMessages);
          if (rawMessages.isNotEmpty) {
            proseParts
              ..clear()
              ..add(rawOutput.substring(0, jsonMatch.start).trim());
          }
        }
      }
    }

    final normalized = _normalizeAndDeduplicate(
      rawMessages,
      existingSurfaceIds,
      turnId,
    );
    return (text: proseParts.join('\n').trim(), messages: normalized);
  }

  void _decodeJsonChunkInto(
    String chunk,
    List<Map<String, Object?>> out,
  ) {
    final trimmed = chunk.trim();
    if (trimmed.isEmpty) return;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) {
            out.add(item.cast<String, Object?>());
          }
        }
      } else if (decoded is Map) {
        out.add(decoded.cast<String, Object?>());
      }
    } catch (_) {
      // Ignore malformed non-A2UI code blocks.
    }
  }

  List<Map<String, Object?>> _normalizeAndDeduplicate(
    List<Map<String, Object?>> rawMessages,
    Set<String> existingSurfaceIds,
    int turnId,
  ) {
    final remapped = <String, String>{};
    final createdInBatch = <String>{};
    final normalized = <Map<String, Object?>>[];

    String mapId(String id) {
      if (!existingSurfaceIds.contains(id)) return id;
      return remapped.putIfAbsent(id, () => '${id}_t$turnId');
    }

    for (final raw in rawMessages) {
      final msg = Map<String, Object?>.of(raw);
      msg['version'] = '1.0';

      if (msg['createSurface'] is Map) {
        final body = Map<String, Object?>.of(
          (msg['createSurface']! as Map).cast<String, Object?>(),
        );
        final origId = body['surfaceId']?.toString() ?? 'surface_$turnId';
        final newId = mapId(origId);
        body['surfaceId'] = newId;
        body['catalogId'] = kStoryCatalogId;
        createdInBatch.add(newId);
        msg['createSurface'] = body;
        normalized.add(msg);
      } else if (msg['updateComponents'] is Map) {
        final body = Map<String, Object?>.of(
          (msg['updateComponents']! as Map).cast<String, Object?>(),
        );
        final origId = body['surfaceId']?.toString() ?? 'surface_$turnId';
        final newId = mapId(origId);
        body['surfaceId'] = newId;
        if (!createdInBatch.contains(newId) &&
            !existingSurfaceIds.contains(newId)) {
          createdInBatch.add(newId);
          normalized.add({
            'version': '1.0',
            'createSurface': {
              'surfaceId': newId,
              'catalogId': kStoryCatalogId,
            },
          });
        }
        msg['updateComponents'] = body;
        normalized.add(msg);
      } else if (msg['updateDataModel'] is Map) {
        final body = Map<String, Object?>.of(
          (msg['updateDataModel']! as Map).cast<String, Object?>(),
        );
        final origId = body['surfaceId']?.toString();
        if (origId != null) body['surfaceId'] = mapId(origId);
        msg['updateDataModel'] = body;
        normalized.add(msg);
      } else if (msg['deleteSurface'] is Map) {
        normalized.add(msg);
      }
    }
    return normalized;
  }

  Future<void> _sendMessage([String? overrideText]) async {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _isWaiting) return;

    if (overrideText == null) {
      _textController.clear();
    }

    final generation = _resetGeneration;
    setState(() {
      _isWaiting = true;
      _timeline.add(TimelineItem(isUser: true, text: text));
    });
    _scrollToBottom();

    try {
      await _processUserPrompt(text, generation);
    } finally {
      if (mounted && generation == _resetGeneration) {
        setState(() => _isWaiting = false);
      }
    }
  }

  Future<void> _collectStreamInto(
    Stream<String> stream,
    StringBuffer buffer,
    int generation,
  ) async {
    await for (final chunk in stream) {
      if (!mounted || generation != _resetGeneration) return;
      if (chunk.isNotEmpty) {
        buffer.write(chunk);
      }
    }
  }

  Future<String?> _collectFirebaseStreamInto(
    Stream<fbai.GenerateContentResponse> stream,
    StringBuffer buffer,
    List<fbai.GroundingChunk> groundingChunks,
    List<String> webSearchQueries,
    int generation,
  ) async {
    String? searchEntryPointHtml;
    await for (final response in stream) {
      if (!mounted || generation != _resetGeneration) return null;
      final chunk = response.text ?? '';
      if (chunk.isNotEmpty) {
        buffer.write(chunk);
      }
      for (final candidate in response.candidates) {
        final metadata = candidate.groundingMetadata;
        if (metadata != null) {
          if (metadata.groundingChunks.isNotEmpty) {
            groundingChunks.addAll(metadata.groundingChunks);
          }
          if (metadata.webSearchQueries.isNotEmpty) {
            webSearchQueries.addAll(metadata.webSearchQueries);
          }
          final html = metadata.searchEntryPoint?.renderedContent;
          if (html != null && html.isNotEmpty) {
            searchEntryPointHtml = html;
          }
        }
      }
    }
    return searchEntryPointHtml;
  }

  Future<void> _processUserPrompt(String promptText, int generation) async {
    _surfaceCounter++;
    final turnId = _surfaceCounter;
    final existingSurfaceIds =
        _processor.model.allSurfaces.map((s) => s.id).toSet();
    final surfacesBefore = existingSurfaceIds.length;
    final fullOutput = StringBuffer();
    final rawGroundingChunks = <fbai.GroundingChunk>[];
    final rawSearchQueries = <String>[];
    String? searchEntryPointHtml;

    if (widget.customLlmStream != null) {
      try {
        await _collectStreamInto(
          widget.customLlmStream!(promptText),
          fullOutput,
          generation,
        ).timeout(widget.llmTimeout);
      } catch (e) {
        debugPrint('Custom LLM stream error/timeout ($e), using fallback');
      }
    } else if (!widget.offlineMode) {
      try {
        final chat = _getOrCreateFirebaseChat();
        final stream = chat.sendMessageStream(fbai.Content.text(promptText));
        searchEntryPointHtml = await _collectFirebaseStreamInto(
          stream,
          fullOutput,
          rawGroundingChunks,
          rawSearchQueries,
          generation,
        ).timeout(widget.llmTimeout);
      } catch (e) {
        if (!mounted || generation != _resetGeneration) return;
        debugPrint(
          'FirebaseAI googleAI chat error/timeout ($e), trying agentPlatform...',
        );
        fullOutput.clear();
        rawGroundingChunks.clear();
        rawSearchQueries.clear();
        searchEntryPointHtml = null;
        try {
          final vertexChat = fbai.FirebaseAI.agentPlatform(
            location: 'global',
            useLimitedUseAppCheckTokens: shouldUseLimitedUseAppCheckTokens(),
          )
              .generativeModel(
                model: GeminiMascotService.chatModelName,
                systemInstruction: fbai.Content.system(_systemPrompt),
                tools: buildChatGroundingTools(
                  enableGoogleSearch: widget.enableGoogleSearchGrounding,
                ),
              )
              .startChat();
          final stream =
              vertexChat.sendMessageStream(fbai.Content.text(promptText));
          searchEntryPointHtml = await _collectFirebaseStreamInto(
            stream,
            fullOutput,
            rawGroundingChunks,
            rawSearchQueries,
            generation,
          ).timeout(widget.llmTimeout);
        } catch (innerErr) {
          debugPrint(
            'FirebaseAI agentPlatform chat error/timeout ($innerErr), using fallback',
          );
        }
      }
    }

    if (!mounted || generation != _resetGeneration) return;

    final groundingSources = extractGroundingSources(rawGroundingChunks);
    final searchSuggestions = extractSearchSuggestions(
      renderedContent: searchEntryPointHtml,
      webSearchQueries: rawSearchQueries,
    );
    final rawResponse = fullOutput.toString();
    var addedProse = false;
    if (rawResponse.isNotEmpty) {
      final parsed = _extractA2uiTurn(
        rawResponse,
        existingSurfaceIds,
        turnId,
      );
      if (parsed.text.isNotEmpty && mounted) {
        addedProse = true;
        setState(() {
          _timeline.add(
            TimelineItem(
              isUser: false,
              text: parsed.text,
              groundingSources: groundingSources,
              searchSuggestions: searchSuggestions,
            ),
          );
        });
      }
      if (parsed.messages.isNotEmpty) {
        try {
          _processor.processMessages(parsed.messages);
        } catch (e) {
          debugPrint('A2UI message processing error ($e), using fallback');
        }
      }
    }

    // If no A2UI surface was rendered, match intent to the relevant UI widget
    // (or reply conversationally if the user was just chatting).
    final surfacesAfter = _processor.model.allSurfaces.length;
    if (surfacesAfter == surfacesBefore) {
      final fallback = _buildFallbackA2uiTurn(promptText);
      if (fallback.messages.isNotEmpty) {
        if (!addedProse && mounted) {
          setState(() {
            _timeline.add(TimelineItem(isUser: false, text: fallback.intro));
          });
        }
        _processor.processMessages(fallback.messages);
      } else if (!addedProse && mounted) {
        setState(() {
          _timeline.add(TimelineItem(isUser: false, text: fallback.intro));
        });
      }
    }
  }

  ({String intro, List<Map<String, Object?>> messages}) _buildFallbackA2uiTurn(
    String promptText,
  ) {
    final lower = promptText.toLowerCase();

    // Check Holo Reward / Lanyard BEFORE "saving" so "holographic savings bonus
    // reward lanyard" always renders RecommendExpenseWidget!
    if (lower.contains('reward') ||
        lower.contains('award') ||
        lower.contains('bonus') ||
        lower.contains('lanyard') ||
        lower.contains('holo') ||
        lower.contains('voucher') ||
        lower.contains('promo') ||
        lower.contains('badge')) {
      return _singleSurfaceTurn(
        intro:
            'You unlocked a holographic bonus pass! Drag, flick, or scroll to swing the lanyard badge and tap to claim:',
        component: _defaultComponentFor('RecommendExpenseWidget'),
      );
    }
    if (lower.contains('cashflow') ||
        lower.contains('sankey') ||
        lower.contains('salary') ||
        lower.contains('breakdown') ||
        lower.contains('income') ||
        lower.contains('money go')) {
      return _singleSurfaceTurn(
        intro:
            'Here is your monthly salary cashflow stream — tap any bucket to inspect its share:',
        component: _defaultComponentFor('CashflowSankeyWidget'),
      );
    }
    if (lower.contains('island') ||
        lower.contains('phuket') ||
        lower.contains('vacation') ||
        lower.contains('trip') ||
        lower.contains('saving') ||
        lower.contains('goal')) {
      return _singleSurfaceTurn(
        intro:
            'Here is your live 3D Ultra Savings Island! Drag the slider past 75% to fire the Bomb + ฿X Sky Fireworks:',
        component: _defaultComponentFor('SavingsIsland3DWidget'),
      );
    }
    if (lower.contains('headphone') ||
        lower.contains('nimbus') ||
        lower.contains('shop') ||
        lower.contains('gadget') ||
        lower.contains('product') ||
        lower.contains('recommend') ||
        lower.contains('buy')) {
      return _singleSurfaceTurn(
        intro:
            'Spin the interactive 3D Nimbus One headphones below before authorizing your purchase:',
        component: _defaultComponentFor('ProductShoppingWidget'),
      );
    }
    if (lower.contains('stock') ||
        lower.contains('portfolio') ||
        lower.contains('invest') ||
        lower.contains('google') ||
        lower.contains('apple') ||
        lower.contains('share') ||
        lower.contains('market')) {
      return _singleSurfaceTurn(
        intro: 'Here is your live asset portfolio breakdown:',
        component: _defaultComponentFor('StockWidget'),
      );
    }
    if (lower.contains('progress') ||
        lower.contains('month') ||
        lower.contains('burn') ||
        lower.contains('forecast') ||
        lower.contains('trend') ||
        lower.contains('chart') ||
        lower.contains('graph')) {
      return _singleSurfaceTurn(
        intro: 'Here is your monthly expense burn-rate & forecast chart:',
        component: _defaultComponentFor('ExpenseProgressLineGraph'),
      );
    }
    if (lower.contains('daily') ||
        lower.contains('dinner') ||
        lower.contains('balance') ||
        lower.contains('quota') ||
        lower.contains('budget') ||
        lower.contains('today')) {
      return _singleSurfaceTurn(
        intro:
            'Here is your Daily HUD Balance check-in — adjust your daily limit below:',
        component: _defaultComponentFor('DailyBalanceWidget'),
      );
    }

    final looksLikeExpense = lower.contains('slip') ||
        lower.contains('receipt') ||
        lower.contains('spent') ||
        lower.contains('spend') ||
        lower.contains('paid') ||
        lower.contains('baht') ||
        lower.contains('฿') ||
        lower.contains('coffee') ||
        lower.contains('latte') ||
        lower.contains('food') ||
        lower.contains('lunch') ||
        lower.contains('khao') ||
        lower.contains('mascot') ||
        lower.contains('selfie') ||
        lower.contains('expense') ||
        RegExp(r'\b\d+(?:,\d{3})*(?:\.\d+)?\b').hasMatch(lower);

    if (looksLikeExpense) {
      final extracted = ReceiptExtractionResult.fromRawResponse(promptText);
      return _singleSurfaceTurn(
        intro:
            'Extracted slip for ${extracted.shopName} (฿${extracted.amount.toStringAsFixed(0)} • ${extracted.category}). Pick your mascot & snap a selfie below!',
        component: {
          'id': 'root',
          'component': 'MascotSlipWidget',
          'shopName': extracted.shopName,
          'amount': extracted.amount,
          'category': extracted.category,
        },
      );
    }

    // Conversational personal finance fallback when offline/chatting casually
    // — answers using Bank's real personal finance snapshot without forcing a slip!
    return (
      intro:
          'Hey Bank! Here\'s a quick pulse on your personal finances today:\n'
          '• Today\'s budget: ฿330 left for dinner (spent ฿170 of your ฿500 target)\n'
          '• Monthly pace: ฿12,000 / ฿15,000 spent with 10 days to go\n'
          '• Phuket Trip fund: ฿12,000 / ฿20,000 saved (60%)\n'
          '• Portfolio: GOOG & AAPL (\$3,000 total)\n\n'
          'What would you like to check, plan, or log next?',
      messages: const <Map<String, Object?>>[],
    );
  }

  ({String intro, List<Map<String, Object?>> messages}) _singleSurfaceTurn({
    required String intro,
    required Map<String, Object?> component,
  }) {
    _surfaceCounter++;
    final surfaceId = 'hud_surface_$_surfaceCounter';
    return (
      intro: intro,
      messages: [
        {
          'version': '1.0',
          'createSurface': {
            'surfaceId': surfaceId,
            'catalogId': kStoryCatalogId,
            'components': [component],
          },
        },
      ],
    );
  }

  Map<String, Object?> _defaultComponentFor(String componentName) {
    switch (componentName) {
      case 'CashflowSankeyWidget':
        return {
          'id': 'root',
          'component': 'CashflowSankeyWidget',
          'totalIncome': 30000,
          'flows': [
            {'label': 'Savings', 'amount': 12000, 'colorHex': '#059669'},
            {'label': 'Housing', 'amount': 8500, 'colorHex': '#1D4ED8'},
            {'label': 'Food & Coffee', 'amount': 5500, 'colorHex': '#D97706'},
            {'label': 'Invest', 'amount': 4000, 'colorHex': '#7C3AED'},
          ],
        };
      case 'SavingsIsland3DWidget':
        return {
          'id': 'root',
          'component': 'SavingsIsland3DWidget',
          'goalName': 'PHUKET TRIP',
          'savedAmount': 12000,
          'targetAmount': 20000,
          'message': 'CONGRATZ! 🎉',
        };
      case 'ProductShoppingWidget':
        return {
          'id': 'root',
          'component': 'ProductShoppingWidget',
          'productId': 'nimbus_one',
          'name': 'Nimbus One Studio',
          'price': 8990,
          'specs': [
            'Spatial Audio + Adaptive ANC',
            'Spun Anodized Aluminium & Chrome Yoke',
            '38h Battery Life · USB-C Lossless',
          ],
          'url': 'https://store.google.com',
        };
      case 'ExpenseProgressLineGraph':
        return {
          'id': 'root',
          'component': 'ExpenseProgressLineGraph',
          'progressPercentage': 0.65,
          'daysLeft': 10,
          'monthlyBudget': 15000,
        };
      case 'DailyBalanceWidget':
        return {
          'id': 'root',
          'component': 'DailyBalanceWidget',
          'dailyLimit': 500,
          'leftForDinner': 330,
          'expenses': [
            {'name': 'Sinouk Coffee', 'amount': 85},
            {'name': 'Lunch', 'amount': 85},
          ],
        };
      case 'StockWidget':
        return {
          'id': 'root',
          'component': 'StockWidget',
          'stocks': [
            {
              'name': 'Google',
              'ticker': 'GOOG',
              'dropPercent': -1.4,
              'value': 1500,
            },
            {
              'name': 'Apple',
              'ticker': 'AAPL',
              'dropPercent': 0.8,
              'value': 1500,
            },
          ],
          'reassuranceMessage':
              'Tech holdings remain resilient; stay focused on long-term targets.',
        };
      case 'RecommendExpenseWidget':
        return {
          'id': 'root',
          'component': 'RecommendExpenseWidget',
          'rewardAvailable': 2000,
          'title': 'HOLO BONUS PASS',
          'promoCode': 'SAVE2000',
        };
      default:
        return {
          'id': 'root',
          'component': 'MascotSlipWidget',
          'shopName': 'Sinouk Coffee Vientiane',
          'amount': 85,
          'category': 'Coffee',
        };
    }
  }

  Future<void> _scanPaymentSlip() async {
    final Uint8List? slipBytes = widget.onCustomSlipPick != null
        ? await widget.onCustomSlipPick!(context)
        : await Navigator.of(context).push<Uint8List>(
            MaterialPageRoute(
              builder: (_) => const SelfieCameraPage(
                preferFrontCamera: false,
                title: 'Snap Photo of Payment Slip',
              ),
            ),
          );

    if (slipBytes == null || !mounted) return;

    final userHint = _textController.text.trim();
    _textController.clear();

    setState(() {
      _timeline.add(
        TimelineItem(
          isUser: true,
          text: userHint.isNotEmpty
              ? 'Uploaded Payment Slip: "$userHint"'
              : 'Uploaded Payment Slip Photo for AI Extraction',
          imageBytes: slipBytes,
        ),
      );
      _timeline.add(
        TimelineItem(
          isUser: false,
          text:
              '🔍 Reading slip with Gemini Vision (extracting shop name, amount, and guessing category)...',
        ),
      );
    });
    _scrollToBottom();

    final ReceiptExtractionResult extracted = await widget.geminiService
        .extractReceiptFromImage(slipBytes, userHint: userHint);

    if (!mounted) return;

    _surfaceCounter++;
    final surfaceId = 'slip_scan_$_surfaceCounter';
    setState(() {
      _timeline.add(
        TimelineItem(
          isUser: false,
          text:
              '✅ Extracted slip from ${extracted.shopName} (฿${extracted.amount.toStringAsFixed(0)} • ${extracted.category}). Pick your mascot & snap a selfie below!',
        ),
      );
    });
    _processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {
          'surfaceId': surfaceId,
          'catalogId': kStoryCatalogId,
          'components': [
            {
              'id': 'root',
              'component': 'MascotSlipWidget',
              'shopName': extracted.shopName,
              'amount': extracted.amount,
              'category': extracted.category,
            },
          ],
        },
      },
    ]);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if ((target - _scrollController.offset).abs() < 1.0) return;
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _showCatalogDialog(BuildContext context) async {
    final picked = await showDialog<ComponentImplementation>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('A2UI v1.0 Banking Widgets', style: hudTitleStyle),
          content: SizedBox(
            width: double.maxFinite,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView.builder(
                key: const Key('catalog_menu_list'),
                shrinkWrap: true,
                itemCount: catalogItemsList.length,
                itemBuilder: (context, index) {
                  final item = catalogItemsList[index];
                  return ListTile(
                    key: Key('catalog_menu_item_${item.name}'),
                    dense: true,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kBankPrimarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.widgets_rounded,
                        color: kBankPrimary,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      item.name,
                      style: const TextStyle(
                        color: kBankNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: kBankPrimary,
                      size: 18,
                    ),
                    onTap: () => Navigator.of(dialogContext).pop(item),
                  );
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Close',
                style: TextStyle(
                  color: kBankPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
    if (picked != null && mounted) {
      _showSingleCatalogPreview(picked);
    }
  }

  void _showSingleCatalogPreview(ComponentImplementation item) {
    // Spawn the selected A2UI widget live into the chat timeline with full
    // realistic sample data so 3D, Flame lanyard, sliders, and charts all run
    // interactively at full width!
    final turn = _singleSurfaceTurn(
      intro: 'Showing ${item.name}:',
      component: _defaultComponentFor(item.name),
    );
    if (mounted) {
      setState(() {
        _timeline.add(TimelineItem(isUser: false, text: turn.intro));
      });
    }
    _processor.processMessages(turn.messages);
    _scrollToBottom();
  }

  @override
  void dispose() {
    widget.externalPromptTrigger?.removeListener(_onExternalPromptTrigger);
    widget.externalResetTrigger?.removeListener(_onExternalResetTrigger);
    _scrollController.removeListener(_onTimelineScroll);
    _surfaceCreatedSub?.unsubscribe();
    _surfaceDeletedSub?.unsubscribe();
    _actionSub?.unsubscribe();
    _errorSub?.unsubscribe();
    _processor.model.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: kBankPrimary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.account_balance_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personal Finance AI',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: kBankNavy,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    'Your Personal Money & Goal Assistant',
                    style: TextStyle(
                      fontSize: 11,
                      color: kBankSlate,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('catalog_preview_btn'),
            icon: const Icon(Icons.grid_view_rounded, color: kBankPrimary),
            onPressed: () => _showCatalogDialog(context),
            tooltip: 'Catalog Widgets',
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: kBankBorder, height: 1.0),
        ),
      ),
      body: Column(
        children: [
          // Timeline of Chat & Generated A2UI Surfaces
          Expanded(
            child: ListView.builder(
              key: const Key('chat_timeline_list'),
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(1400),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: _timeline.length,
              itemBuilder: (context, index) {
                final item = _timeline[index];
                if (item.surfaceId != null) {
                  final surface = _processor.model.getSurface(item.surfaceId!);
                  if (surface == null) return const SizedBox.shrink();
                  return Container(
                    key: ValueKey('timeline_surface_${item.surfaceId}'),
                    margin: const EdgeInsets.only(bottom: 12.0),
                    child: A2uiSurface(
                      key: ObjectKey(surface),
                      surface: surface,
                    ),
                  );
                }
                return MessageBubble(
                  key: ValueKey('timeline_msg_$index'),
                  text: item.text ?? '',
                  isUser: item.isUser,
                  imageBytes: item.imageBytes,
                  groundingSources: item.groundingSources,
                  searchSuggestions: item.searchSuggestions,
                );
              },
            ),
          ),

          // Quick Banking & 3D Action Chips
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: kBankBorder)),
            ),
            child: ListView(
              key: const Key('quick_chips_list'),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_slip'),
                    avatar: const Icon(
                      Icons.document_scanner_rounded,
                      size: 16,
                      color: kBankPrimary,
                    ),
                    label: const Text('Scan Slip Photo'),
                    onPressed: _scanPaymentSlip,
                    backgroundColor: kBankPrimarySoft,
                    side: BorderSide(
                      color: kBankPrimary.withValues(alpha: 0.3),
                    ),
                    labelStyle: const TextStyle(
                      color: kBankPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_island'),
                    label: const Text('🏝️ Savings Island'),
                    onPressed: () => _sendMessage(
                      'Show my 3D Savings Island for Phuket Trip goal',
                    ),
                    backgroundColor: kBankEmeraldSoft,
                    side: BorderSide(
                      color: kBankEmerald.withValues(alpha: 0.35),
                    ),
                    labelStyle: const TextStyle(
                      color: kBankEmerald,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_headphones'),
                    label: const Text('🎧 3D Headphones'),
                    onPressed: () => _sendMessage(
                      'Recommend Nimbus One headphones to buy with 3D preview',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_reward'),
                    label: const Text('🎟️ Holo Reward'),
                    onPressed: () => _sendMessage(
                      'Show my holographic bonus reward lanyard',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_cashflow'),
                    label: const Text('💸 Cashflow Sankey'),
                    onPressed: () => _sendMessage(
                      'Show my monthly salary cashflow breakdown',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_budget'),
                    label: const Text('📊 Daily Balance'),
                    onPressed: () => _sendMessage(
                      'Show my daily balance and remaining dinner budget',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_coffee'),
                    label: const Text('☕ Sinouk Coffee 85฿'),
                    onPressed: () => _sendMessage(
                      'I spent 85 Baht at Sinouk Coffee on iced latte, generate my slip',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    key: const Key('quick_chip_food'),
                    label: const Text('🍜 Khao Piak 120฿'),
                    onPressed: () => _sendMessage(
                      'Spent 120 Baht at Khao Piak Sen Vientiane for lunch, generate slip',
                    ),
                    backgroundColor: kBankSurfaceSubtle,
                    side: const BorderSide(color: kBankBorder),
                    labelStyle: const TextStyle(
                      color: kBankNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Input Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: const BoxDecoration(color: Colors.white),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: kBankPrimarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: kBankPrimary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: IconButton(
                      key: const Key('scan_slip_btn'),
                      icon: const Icon(
                        Icons.camera_alt_rounded,
                        color: kBankPrimary,
                      ),
                      tooltip: 'Take Photo of Payment Slip',
                      onPressed: _scanPaymentSlip,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('chat_input_field'),
                      controller: _textController,
                      style: const TextStyle(
                        color: kBankNavy,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ask anything about your finances, budget, or goals...',
                        hintStyle: const TextStyle(
                          color: kBankSlate,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: kBankSurfaceSubtle,
                        enabledBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: kBankBorder),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: kBankPrimary,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: kBankPrimary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: IconButton(
                      key: const Key('send_message_btn'),
                      icon: _isWaiting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.arrow_upward_rounded,
                              color: Colors.white,
                            ),
                      onPressed: _isWaiting ? null : () => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final Uint8List? imageBytes;
  final List<GroundingSource> groundingSources;
  final List<GroundingSource> searchSuggestions;

  const MessageBubble({
    super.key,
    required this.text,
    required this.isUser,
    this.imageBytes,
    this.groundingSources = const <GroundingSource>[],
    this.searchSuggestions = const <GroundingSource>[],
  });

  void _openSource(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(right: 8, top: 2),
              decoration: BoxDecoration(
                color: kBankPrimarySoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: kBankPrimary.withValues(alpha: 0.2),
                ),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: kBankPrimary,
                size: 16,
              ),
            ),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isUser ? kBankPrimary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                border: isUser ? null : Border.all(color: kBankBorder),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x060F172A),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment:
                    isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (imageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        imageBytes!,
                        width: 150,
                        height: 150,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    text,
                    textAlign: isUser ? TextAlign.right : TextAlign.left,
                    style: TextStyle(
                      color: isUser ? Colors.white : kBankNavy,
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (!isUser &&
                      (groundingSources.isNotEmpty ||
                          searchSuggestions.isNotEmpty)) ...[
                    const SizedBox(height: 10),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.travel_explore_rounded,
                          size: 13,
                          color: kBankPrimary,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Grounded with Google Search',
                          style: TextStyle(
                            color: kBankSlate,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (searchSuggestions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final suggestion in searchSuggestions.take(3))
                            InkWell(
                              onTap: () => _openSource(suggestion.uri),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: kBankSurfaceSubtle,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: kBankBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.search_rounded,
                                      size: 12,
                                      color: kBankNavy,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        suggestion.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: kBankNavy,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (groundingSources.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final source in groundingSources.take(4))
                            InkWell(
                              onTap: () => _openSource(source.uri),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: kBankPrimarySoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: kBankPrimary.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        source.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: kBankPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 11,
                                      color: kBankPrimary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
