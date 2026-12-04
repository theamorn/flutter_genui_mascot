import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_deck/flutter_deck.dart';

import '../deck_config.dart';
import '../deck_theme.dart';

/// Mounts its 3D GPU [builder] ONLY when [slideNumber] (1-based) is the
/// currently active slide in [FlutterDeckRouter]. Immediately unmounts the
/// outgoing 3D subtree on slide transition so at most one slide allocates
/// Impeller / `flutter_scene` GPU targets at any instant.
class ActiveSlideGpuGate extends StatelessWidget {
  const ActiveSlideGpuGate({
    super.key,
    required this.slideNumber,
    required this.builder,
    this.inactiveBuilder,
  });

  final int slideNumber;
  final WidgetBuilder builder;
  final WidgetBuilder? inactiveBuilder;

  @override
  Widget build(BuildContext context) {
    final router = context.flutterDeck.router;
    return ListenableBuilder(
      listenable: router,
      builder: (context, _) {
        final isActive = router.currentSlideIndex + 1 == slideNumber;
        if (isActive) {
          return builder(context);
        }
        return inactiveBuilder?.call(context) ??
            const ColoredBox(color: DevFestColors.stageBg);
      },
    );
  }
}

/// Prevents slide-deck keyboard shortcuts (`ArrowLeft`, `ArrowRight`, `Space`,
/// `PageUp`, `PageDown`, `KeyM`, `KeyN`, `Period`) from firing while any
/// [EditableText] descendant has keyboard focus.
///
/// Returns [KeyEventResult.skipRemainingHandlers] so Flutter skips ancestor
/// `FlutterDeckControlsListener` shortcuts while still allowing platform text
/// input (macOS IME, spaces, cursor movement) to work normally.
class DeckKeyboardGuard extends StatelessWidget {
  const DeckKeyboardGuard({
    super.key,
    required this.child,
  });

  final Widget child;

  static final Set<LogicalKeyboardKey> _guardedKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.keyM,
    LogicalKeyboardKey.keyN,
    LogicalKeyboardKey.period,
  };

  /// Returns `true` when the currently focused widget is an [EditableText]
  /// (or sits inside one).
  static bool isEditingTextFocused() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (!isEditingTextFocused()) {
          return KeyEventResult.ignored;
        }
        if (_guardedKeys.contains(event.logicalKey)) {
          return KeyEventResult.skipRemainingHandlers;
        }
        return KeyEventResult.ignored;
      },
      child: kIsWeb ? child : DefaultTextEditingShortcuts(child: child),
    );
  }
}

/// Hidden rehearsal speaker-notes overlay toggled by pressing `N` (ignored
/// while editing text) and also exposing a 1-click Live AI / Offline Safe
/// toggle for stage safety.
class DeckRehearsalNotesOverlay extends StatefulWidget {
  const DeckRehearsalNotesOverlay({
    super.key,
    required this.child,
    this.initiallyVisible = false,
  });

  final Widget child;
  final bool initiallyVisible;

  @override
  State<DeckRehearsalNotesOverlay> createState() =>
      _DeckRehearsalNotesOverlayState();
}

class _DeckRehearsalNotesOverlayState extends State<DeckRehearsalNotesOverlay> {
  late bool _visible = widget.initiallyVisible;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (DeckKeyboardGuard.isEditingTextFocused()) return false;

    if (event.logicalKey == LogicalKeyboardKey.keyN) {
      if (mounted) {
        setState(() => _visible = !_visible);
      }
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape && _visible) {
      if (mounted) {
        setState(() => _visible = false);
      }
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final deck = context.flutterDeck;
    final router = deck.router;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_visible)
          ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              router,
              DeckStageMode.isOffline,
            ]),
            builder: (context, _) {
              final slideNum = router.currentSlideIndex + 1;
              final config = router.currentSlideConfiguration;
              final title = config.title ?? config.route;
              final notes = config.speakerNotes;
              final offline = DeckStageMode.offline;

              return Positioned(
                left: 48,
                right: 48,
                bottom: 24,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    key: const Key('rehearsal_notes_drawer'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xF00F172A),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DevFestColors.halftoneYellow,
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'SLIDE ${slideNum.toString().padLeft(2, '0')} / $kTotalSlides · $title',
                                style: devFestMonoStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: DevFestColors.halftoneYellow,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            InkWell(
                              key: const Key('rehearsal_offline_toggle'),
                              onTap: DeckStageMode.toggleOffline,
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: offline
                                      ? DevFestColors.pastelYellow
                                      : DevFestColors.pastelGreen,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: DevFestColors.black02,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  offline
                                      ? '⚡ Offline Safe Mode'
                                      : '🌐 Live AI Mode',
                                  style: devFestMonoStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: DevFestColors.black02,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              key: const Key('rehearsal_notes_close_btn'),
                              onTap: () => setState(() => _visible = false),
                              borderRadius: BorderRadius.circular(999),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          notes.isEmpty ? 'No speaker notes for this slide.' : notes,
                          style: devFestDisplayStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFF8FAFC),
                            height: 1.45,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Registers [DeckRehearsalNotesOverlay] inside [FlutterDeckApp.plugins] so it
/// automatically receives [FlutterDeckProvider] context.
class DeckRehearsalNotesPlugin extends FlutterDeckPlugin {
  const DeckRehearsalNotesPlugin();

  @override
  Widget wrap(BuildContext context, Widget child) {
    return Builder(
      builder: (_) => DeckRehearsalNotesOverlay(child: child),
    );
  }
}
