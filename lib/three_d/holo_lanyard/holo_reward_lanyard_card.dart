import 'package:confetti/confetti.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'holo_card_game.dart';

/// Shared scroll signal emitted by the chat timeline's [ScrollController] so
/// any mounted [HoloRewardLanyardCard] physically swings in response to chat
/// scroll velocity.
typedef TimelineScrollSignal = ({double progress, double velocity});

final ValueNotifier<TimelineScrollSignal> chatTimelineScrollNotifier =
    ValueNotifier<TimelineScrollSignal>((progress: 0.0, velocity: 0.0));

/// Interactive Flame 2D Holographic Reward Lanyard widget for GenUI's
/// `RecommendExpenseWidget`.
///
/// Features Verlet strap physics, thin-film rainbow→gold foil shader, drag &
/// fling throwing, tap-to-claim flip + sparkles + confetti, and live swing
/// coupling to the parent chat timeline scroll.
class HoloRewardLanyardCard extends StatefulWidget {
  const HoloRewardLanyardCard({
    super.key,
    required this.rewardAmount,
    this.title = 'SAVINGS BONUS',
    this.promoCode = 'SAVE2000',
    this.height = 264,
    this.scrollFeed,
    this.claimTrigger,
  });

  final double rewardAmount;
  final String title;
  final String promoCode;
  final double height;
  final ValueListenable<TimelineScrollSignal>? scrollFeed;
  final ValueListenable<int>? claimTrigger;

  @override
  State<HoloRewardLanyardCard> createState() => _HoloRewardLanyardCardState();
}

class _HoloRewardLanyardCardState extends State<HoloRewardLanyardCard> {
  late final ConfettiController _confettiController;
  late final HoloCardGame _game;
  ValueListenable<TimelineScrollSignal>? _activeFeed;
  String? _claimedCode;

  String get _formattedAmount {
    final rounded = widget.rewardAmount.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final fromRight = rounded.length - i;
      if (i > 0 && fromRight % 3 == 0) buf.write(',');
      buf.write(rounded[i]);
    }
    return '฿$buf';
  }

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
    _game = HoloCardGame(
      rewardAmount: _formattedAmount,
      title: widget.title,
      promoCode: widget.promoCode,
      onClaim: (code) {
        _confettiController.play();
        if (mounted) {
          setState(() => _claimedCode = code);
        }
      },
    );
    _bindFeed(widget.scrollFeed ?? chatTimelineScrollNotifier);
    widget.claimTrigger?.addListener(_onExternalClaim);
  }

  @override
  void didUpdateWidget(covariant HoloRewardLanyardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextFeed = widget.scrollFeed ?? chatTimelineScrollNotifier;
    if (!identical(nextFeed, _activeFeed)) {
      _activeFeed?.removeListener(_onHostScroll);
      _bindFeed(nextFeed);
    }
    if (!identical(oldWidget.claimTrigger, widget.claimTrigger)) {
      oldWidget.claimTrigger?.removeListener(_onExternalClaim);
      widget.claimTrigger?.addListener(_onExternalClaim);
    }
  }

  void _onExternalClaim() {
    _game.tapBadge();
    if (!_game.claimed && mounted) {
      _confettiController.play();
      setState(() => _claimedCode = widget.promoCode);
    }
  }

  void _bindFeed(ValueListenable<TimelineScrollSignal> feed) {
    _activeFeed = feed;
    feed.addListener(_onHostScroll);
  }

  void _onHostScroll() {
    final signal = _activeFeed?.value;
    if (signal == null) return;
    _game.hostScrolled(signal.progress, signal.velocity);
  }

  @override
  void dispose() {
    widget.claimTrigger?.removeListener(_onExternalClaim);
    _activeFeed?.removeListener(_onHostScroll);
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: HoloCardGame.backdropColor,
                  child: GameWidget<HoloCardGame>(game: _game),
                ),
                // Confetti burst on claim
                Align(
                  alignment: Alignment.topCenter,
                  child: ConfettiWidget(
                    confettiController: _confettiController,
                    blastDirectionality: BlastDirectionality.explosive,
                    shouldLoop: false,
                    colors: const [
                      Color(0xFF1D4ED8),
                      Color(0xFF059669),
                      Color(0xFFF59E0B),
                      Color(0xFF8B5CF6),
                    ],
                    numberOfParticles: 35,
                    gravity: 0.3,
                  ),
                ),
                // Top-left interactive physics pill
                Positioned(
                  top: 10,
                  left: 10,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xB80F172A),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: const Text(
                        'DRAG · FLICK · TAP TO CLAIM',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
                // Claimed status badge
                if (_claimedCode != null)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xE60F172A),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFFFBBF24),
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '🎟️ $_claimedCode CLAIMED · $_formattedAmount',
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
                // Flick impulse button
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: GestureDetector(
                    key: const Key('holo_lanyard_impulse_btn'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _game.hostScrolled(0.5, 750),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xD90F172A),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF60A5FA),
                          width: 1.3,
                        ),
                      ),
                      child: const Text(
                        '⚡ Flick',
                        style: TextStyle(
                          color: Color(0xFF93C5FD),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _claimedCode != null
                        ? 'SAVINGS BONUS CLAIMED!'
                        : 'SAVINGS GOAL UNLOCKED',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF059669),
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your monthly spending is well below target. You have a $_formattedAmount savings bonus available. Drag or tap the holo badge to claim!',
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      height: 1.35,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
