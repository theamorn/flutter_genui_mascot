import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/main.dart';
import 'package:gen_ui/services/gemini_service.dart';
import 'package:gen_ui/three_d/holo_lanyard/holo_reward_lanyard_card.dart';
import 'package:gen_ui/three_d/island/island_scene.dart';
import 'package:gen_ui/three_d/island/savings_banner.dart';
import 'package:gen_ui/three_d/island/scene_app.dart';
import 'package:gen_ui/widgets/charts/cashflow_sankey_chart.dart';

/// Minimal valid 1x1 transparent PNG bytes for headless widget tests.
final Uint8List _kSamplePngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  group('IslandSceneScreen presentation hooks (Review Focus #4)', () {
    test('resolveInitialIslandQuality honors explicit initialQuality over savings default', () {
      const savings = SavingsIslandData(
        goalName: 'PHUKET TRIP',
        savedAmount: 12000,
        targetAmount: 20000,
      );

      expect(
        resolveInitialIslandQuality(
          initialQuality: IslandQuality.normal,
          savingsData: savings,
          envQuality: '',
        ),
        IslandQuality.normal,
      );
      expect(
        resolveInitialIslandQuality(
          initialQuality: null,
          savingsData: savings,
          envQuality: '',
        ),
        IslandQuality.superUltraRealistic,
      );
      expect(
        resolveInitialIslandQuality(
          initialQuality: null,
          savingsData: null,
          envQuality: '',
        ),
        isNull,
      );
      expect(
        resolveInitialIslandQuality(
          initialQuality: null,
          savingsData: savings,
          envQuality: 'ultra',
        ),
        IslandQuality.ultra,
      );
    });

    test('shouldAutoCelebrateOnOpen suppresses arrival auto-fireworks in presentationMode', () {
      const fullGoal = SavingsIslandData(
        goalName: 'PHUKET TRIP',
        savedAmount: 20000,
        targetAmount: 20000,
      );
      const midGoal = SavingsIslandData(
        goalName: 'PHUKET TRIP',
        savedAmount: 12000,
        targetAmount: 20000,
      );

      expect(
        shouldAutoCelebrateOnOpen(
          presentationMode: true,
          autoCelebrateOnOpen: true,
          savingsData: fullGoal,
        ),
        isFalse,
      );
      expect(
        shouldAutoCelebrateOnOpen(
          presentationMode: false,
          autoCelebrateOnOpen: false,
          savingsData: fullGoal,
        ),
        isTrue,
      );
      expect(
        shouldAutoCelebrateOnOpen(
          presentationMode: false,
          autoCelebrateOnOpen: true,
          savingsData: midGoal,
        ),
        isTrue,
      );
      expect(
        shouldAutoCelebrateOnOpen(
          presentationMode: false,
          autoCelebrateOnOpen: false,
          savingsData: midGoal,
        ),
        isFalse,
      );
    });

    test('IslandSceneScreen constructor accepts presentation parameters without breaking defaults', () {
      final fireworksTrigger = ValueNotifier<int>(0);
      addTearDown(fireworksTrigger.dispose);

      final screen = IslandSceneScreen(
        savingsData: const SavingsIslandData(
          goalName: 'PHUKET TRIP',
          savedAmount: 20000,
          targetAmount: 20000,
        ),
        showBackButton: false,
        initialQuality: IslandQuality.superUltraRealistic,
        initialTimeOfDay: 17.4,
        presentationMode: true,
        ambientOrbit: true,
        fireworksTrigger: fireworksTrigger,
      );

      expect(screen.initialQuality, IslandQuality.superUltraRealistic);
      expect(screen.initialTimeOfDay, 17.4);
      expect(screen.presentationMode, isTrue);
      expect(screen.ambientOrbit, isTrue);
      expect(screen.fireworksTrigger, same(fireworksTrigger));

      // Mobile default remains non-presentation, null explicit quality.
      const mobileDefault = IslandSceneScreen(
        savingsData: SavingsIslandData(),
      );
      expect(mobileDefault.presentationMode, isFalse);
      expect(mobileDefault.ambientOrbit, isFalse);
      expect(mobileDefault.initialQuality, isNull);
    });
  });

  group('Catalog presentation hooks', () {
    testWidgets('public DailyBalanceCard renders and decrements daily limit on minus tap', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailyBalanceCard(
                initialLimit: 500,
                leftForDinner: 330,
                expenses: <Map<String, Object?>>[
                  {'name': 'Sinouk Coffee', 'amount': 85},
                  {'name': 'Lunch', 'amount': 85},
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('฿500'), findsOneWidget);
      expect(find.text('฿330'), findsOneWidget);
      expect(find.text('ON BUDGET'), findsOneWidget);

      await tester.tap(find.byKey(const Key('daily_limit_minus_btn')));
      await tester.pumpAndSettle();

      expect(find.text('฿450'), findsOneWidget);
      expect(find.text('฿280'), findsOneWidget);
    });

    testWidgets('MascotSlipCard invokes onCustomSelfiePick and syncs updated initialSelfieBytes', (tester) async {
      var pickCount = 0;
      final selfieNotifier = ValueNotifier<Uint8List?>(null);
      addTearDown(selfieNotifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder<Uint8List?>(
                valueListenable: selfieNotifier,
                builder: (context, selfie, _) {
                  return MascotSlipCard(
                    initialShopName: 'Sinouk Coffee',
                    initialAmount: 85,
                    initialCategory: 'Coffee',
                    initialSelfieBytes: selfie,
                    geminiService: GeminiMascotService(
                      customImageGenerator: ({
                        required category,
                        required shopName,
                        required mascotAssetPath,
                        selfieBytes,
                        required useV1Prompt,
                      }) async =>
                          _kSamplePngBytes,
                    ),
                    onCustomSelfiePick: (ctx) async {
                      pickCount++;
                      return _kSamplePngBytes;
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Snap Selfie'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('snap_selfie_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('snap_selfie_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(pickCount, 1);
      expect(find.text('Retake'), findsOneWidget);

      // Verify parent update of initialSelfieBytes also syncs cleanly.
      final secondBytes = Uint8List.fromList(_kSamplePngBytes);
      selfieNotifier.value = secondBytes;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Retake'), findsOneWidget);
    });
  });

  group('ChatScreen & HoloRewardLanyardCard presentation hooks', () {
    testWidgets('ChatScreen supports offlineMode, externalPromptTrigger, and externalResetTrigger', (tester) async {
      final promptTrigger = ValueNotifier<String?>(null);
      final resetTrigger = ValueNotifier<int>(0);
      addTearDown(() {
        promptTrigger.dispose();
        resetTrigger.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ChatScreen(
            offlineMode: true,
            externalPromptTrigger: promptTrigger,
            externalResetTrigger: resetTrigger,
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Personal Finance Assistant'), findsWidgets);

      // Fire external prompt in offline mode -> renders CashflowSankeyChart locally.
      promptTrigger.value = 'Show my monthly salary cashflow';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Show my monthly salary cashflow'), findsOneWidget);
      expect(find.byType(CashflowSankeyChart), findsOneWidget);

      // Fire external reset -> restores clean greeting timeline.
      resetTrigger.value++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Show my monthly salary cashflow'), findsNothing);
      expect(find.byType(CashflowSankeyChart), findsNothing);
    });

    testWidgets('HoloRewardLanyardCard accepts optional claimTrigger', (tester) async {
      final claimTrigger = ValueNotifier<int>(0);
      addTearDown(claimTrigger.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HoloRewardLanyardCard(
                rewardAmount: 2000,
                claimTrigger: claimTrigger,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('SAVINGS GOAL UNLOCKED'), findsOneWidget);
      claimTrigger.value++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('SAVINGS BONUS CLAIMED!'), findsOneWidget);
    });
  });
}
