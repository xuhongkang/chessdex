import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/ui/widgets/scout_dialog.dart';
import 'package:chessdex/i18n/game_text.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/board/chess_board.dart';
import 'package:chessdex/board/notation_input.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/objectives/safety_check.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_dex.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/coach_panel.dart';
import 'package:chessdex/ui/widgets/objective_cards.dart';
import 'package:chessdex/ui/widgets/objective_lesson.dart';
import 'package:chessdex/ui/widgets/chess_clock.dart';
import 'package:chessdex/ui/widgets/material_strip.dart';
import 'package:chessdex/ui/widgets/move_ticker.dart';
import 'package:chessdex/ui/widgets/opponent_widgets.dart';
import 'package:chessdex/ui/widgets/opening_cards_panel.dart';
import 'package:chessdex/ui/widgets/post_game_overlay.dart';
import 'package:chessdex/ui/widgets/searching_overlay.dart';
import 'package:chessdex/ui/widgets/settings_dialog.dart';

/// In-game HUD: board stage plus a sidebar (wide) or tab deck (narrow).
///
/// Keys: type a move in notation · Esc cancel / deselect / clear marks ·
/// 1–9 play book move · M music · V sound.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

enum _Confirm { draw, resign }

class _GameScreenState extends ConsumerState<GameScreen> {
  GameSession? _bound;
  GameFeedbackWatcher? _watcher;
  _Confirm? _armed;
  Timer? _disarm;
  int _tab = 0;

  /// Notation being typed on the board; null when not typing.
  String? _typed;

  /// Enter found more than one move: digits now pick between them.
  bool _asked = false;
  String? _typedNote;

  /// Post-game overlay hidden to look at the final position.
  final _keys = FocusNode(debugLabel: 'game-keys');

  @override
  void dispose() {
    if (_bound?.askSafety == _askSafety) _bound?.askSafety = null;
    _watcher?.dispose();
    _disarm?.cancel();
    _keys.dispose();
    super.dispose();
  }

  void _bind(GameSession session) {
    if (_bound == session) return;
    if (_bound?.askSafety == _askSafety) _bound?.askSafety = null;
    _watcher?.dispose();
    _bound = session;
    _watcher = GameFeedbackWatcher(session);
    session.askSafety = _askSafety;
  }

  /// The Fundamentals move check: what the move allows, before it goes out.
  Future<SafetyAnswer> _askSafety(SafetyCheck check) async {
    if (!mounted) return SafetyAnswer.play;
    final answer = await showPxDialog<SafetyAnswer>(
      context: context,
      builder: (context) => _SafetyDialog(check: check),
    );
    return answer ?? SafetyAnswer.back;
  }

  void _openSettings(GameSession session) {
    showSettings(
      context,
      store: ref.read(objectivesStoreProvider),
      objectives: session.objectives,
      inGame: true,
    );
  }

  Future<void> _toLobby(GameSession session, {required bool practice}) async {
    if (session.gameInProgress) {
      final leave = await showPxDialog<bool>(
        context: context,
        builder: (context) => PxDialogFrame(
          title: tr('Leave this game?'),
          accent: AppColors.danger,
          actions: [
            PxButton(
              title: tr('Stay'),
              dense: true,
              expand: false,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            PxButton(
              key: const ValueKey('leave-resign'),
              title: tr('Resign & leave'),
              primary: true,
              dense: true,
              expand: false,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
          child: Text(
            practice
                ? tr(
                    'Going back to the lobby resigns this practice game. '
                    'It counts as a loss in your history.',
                  )
                : tr(
                    'Going back to the lobby resigns this game on the site. '
                    'Your opponent gets the win.',
                  ),
            style: pxDialogBody(),
          ),
        ),
      );
      if (leave != true || !mounted) return;
      await session.resignAndLeave();
    } else {
      await session.returnToLobby();
    }
    if (mounted) context.go('/lobby');
  }

  /// The finished game, opened in Playback from its first move.
  Future<void> _toReplay(GameSession session) async {
    final id = session.record?.id;
    await session.returnToLobby();
    if (!mounted) return;
    context.go(id == null ? '/replay' : '/replay?id=$id');
  }

  /// Finds who was just played from the player's public games, then
  /// offers their ghost in practice. Only reachable once the game is over.
  Future<void> _scoutOpponent(GameSession session) async {
    final site = session.adapter.platform;
    final me = session.profile?.username;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(tr('Looking up your opponent'))),
    );
    final name = me == null
        ? null
        : await ScoutService.instance.identifyOpponent(
            site,
            me,
            List.of(session.uciMoves),
          );
    messenger.hideCurrentSnackBar();
    if (!mounted) return;
    final ghost = await showScoutDialog(context, site: site, name: name);
    if (ghost == null || !mounted) return;
    await session.returnToLobby();
    await ref.read(appControllerProvider).sparWith(ghost);
    if (mounted) context.go('/lobby');
  }

  /// Two-step confirm for irreversible actions (unless turned off).
  void _confirm(_Confirm what, Future<void> Function() action) {
    if (_armed == what || !AppSettings.instance.confirmActions) {
      _disarm?.cancel();
      setState(() => _armed = null);
      unawaited(action());
      return;
    }
    _disarm?.cancel();
    setState(() => _armed = what);
    _disarm = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _armed = null);
    });
  }

  void _setTyped(String? text, {String? note}) => setState(() {
    _typed = (text == null || text.isEmpty) ? null : text;
    _asked = false;
    _typedNote = note;
  });

  List<TypedMove> _typedMoves(GameSession session) {
    final t = _typed;
    return t == null ? const [] : resolveTyped(session.chess.fen, t);
  }

  void _playTyped(GameSession session, TypedMove move) {
    _setTyped(null);
    unawaited(session.playUci(move.uci));
  }

  void _submitTyped(GameSession session) {
    if (!session.isPlayerToMove) {
      setState(() => _typedNote = tr('Wait for your move'));
      return;
    }
    final moves = _typedMoves(session);
    if (moves.length == 1) return _playTyped(session, moves.single);
    setState(() {
      _asked = moves.length > 1;
      _typedNote = moves.isEmpty
          ? tr('No legal move matches {move}', {'move': _typed})
          : null;
    });
  }

  KeyEventResult _onTypingKey(GameSession session, KeyEvent e) {
    final key = e.logicalKey;
    final typed = _typed!;
    if (key == LogicalKeyboardKey.escape) {
      _setTyped(null);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _submitTyped(session);
    } else if (key == LogicalKeyboardKey.backspace) {
      _setTyped(typed.substring(0, typed.length - 1));
    } else if (int.tryParse(e.character ?? '') case final n? when _asked) {
      final moves = _typedMoves(session);
      if (n >= 1 && n <= moves.length) _playTyped(session, moves[n - 1]);
    } else if (e.character case final c?
        when c.length == 1 && c.trim().isNotEmpty && typed.length < 10) {
      _setTyped(typed + c);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _onKey(GameSession session, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_typed != null) return _onTypingKey(session, e);
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      final sel = session.selectedSquare;
      if (session.premove != null) {
        session.cancelPremove();
      } else if (sel != null) {
        session.onSquareTap(sel);
      } else {
        session.clearAnnotations();
      }
      return KeyEventResult.handled;
    }
    if (key == PxKeys.music) {
      FeedbackSystem.instance.settings.toggleMusic();
      return KeyEventResult.handled;
    }
    if (key == PxKeys.sound) {
      FeedbackSystem.instance.settings.toggleMute();
      return KeyEventResult.handled;
    }
    final digit = int.tryParse(e.character ?? '');
    if (digit != null && digit >= 1 && digit <= 9) {
      final cards = session.openingCards;
      if (digit <= cards.length && session.isPlayerToMove) {
        unawaited(session.playOpeningCard(cards[digit - 1]));
      }
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c != null &&
        session.isPlayerToMove &&
        RegExp(r'^[a-hKQRBNOkqrnoP0]$').hasMatch(c)) {
      _setTyped(c);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(appControllerProvider);
    final session = controller.session;
    if (session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }
    _bind(session);
    final practice = controller.platform?.isPractice == true;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final over = session.gameResult != null;
        if (session.phase == SessionPhase.searching) {
          Future<void> cancel() async {
            await session.cancelSearch();
            if (context.mounted) context.go('/lobby');
          }

          return PxScaffold(
            dex: DexSize.full,
            onBack: () => unawaited(cancel()),
            child: SearchingOverlay(
              timeLabel: session.selectedTimeControl?.label,
              onCancel: cancel,
            ),
          );
        }

        return Focus(
          focusNode: _keys,
          autofocus: true,
          onKeyEvent: (_, e) => _onKey(session, e),
          // Right-click anywhere off the board clears arrows and highlights;
          // the board's own right-click handler wins on the board.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onSecondaryTap: session.clearAnnotations,
            child: PxScaffold(
              dex: DexSize.slim,
              keyboard: false,
              showMute: false,
              top: _Hud(
                session: session,
                practice: practice,
                armed: _armed,
                onDraw: () =>
                    _confirm(_Confirm.draw, session.adapter.offerDraw),
                onResign: () =>
                    _confirm(_Confirm.resign, session.adapter.resign),
                onLobby: () => _toLobby(session, practice: practice),
                onSettings: () => _openSettings(session),
              ),
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, c) {
                      final wide = c.maxWidth >= 980 && c.maxHeight >= 560;
                      final entry = switch (_typed) {
                        final typed? when !over => _MoveEntry(
                          typed: typed,
                          moves: _typedMoves(session),
                          asked: _asked,
                          note: _typedNote,
                          onPick: (m) => _playTyped(session, m),
                        ),
                        _ => null,
                      };
                      return wide
                          ? _WideLayout(
                              session: session,
                              practice: practice,
                              entry: entry,
                            )
                          : _NarrowLayout(
                              session: session,
                              practice: practice,
                              tab: _tab,
                              onTab: (i) => setState(() => _tab = i),
                              entry: entry,
                            );
                    },
                  ),
                  if (over)
                    Positioned.fill(
                      child: PostGameOverlay(
                        session: session,
                        onPlayAgain: () => unawaited(session.play()),
                        onReplay: () => _toReplay(session),
                        onLobby: () => _toLobby(session, practice: practice),
                        onScout: practice
                            ? null
                            : () => _scoutOpponent(session),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The move being typed, what it matches, and the choice when it could be
/// more than one move. Lives beside or under the board, never on it.
class _MoveEntry extends StatelessWidget {
  const _MoveEntry({
    required this.typed,
    required this.moves,
    required this.asked,
    required this.note,
    required this.onPick,
  });

  final String typed;
  final List<TypedMove> moves;
  final bool asked;
  final String? note;
  final ValueChanged<TypedMove> onPick;

  @override
  Widget build(BuildContext context) {
    final (status, color) = switch (moves.length) {
      _ when note != null => (note!, AppColors.danger),
      0 => (tr('Keep typing'), AppColors.textSecondary),
      1 => (
        tr('Enter plays {san}', {'san': Notation.san(moves.single.san)}),
        AppColors.accentGreen,
      ),
      _ => (
        asked ? tr('Which one? Press a number') : tr('Which one?'),
        AppColors.accent,
      ),
    };
    return PxBox(
      key: const ValueKey('move-entry'),
      fill: PixelPalette.ink,
      edge: AppColors.accent,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('MOVE'), style: AppType.label(color: AppColors.accent)),
                const SizedBox(width: 12),
                Text(
                  '${typed}_',
                  key: const ValueKey('move-entry-text'),
                  style: AppType.display(size: 16),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              status,
              key: const ValueKey('move-entry-status'),
              style: AppType.bodyPrimary(size: AppType.minBody, color: color),
            ),
            if (moves.length > 1 && note == null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < moves.length; i++)
                    PxButton(
                      key: ValueKey('move-choice-${moves[i].san}'),
                      title: '${i + 1}  ${Notation.san(moves[i].san)}',
                      keepCase: true,
                      dense: true,
                      expand: false,
                      onPressed: () => onPick(moves[i]),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              tr('ENTER PLAY   ESC CANCEL'),
              style: AppType.label(color: AppColors.border),
            ),
          ],
        ),
      ),
    );
  }
}

/// One-row HUD: status readout + action keys.
class _Hud extends StatelessWidget {
  const _Hud({
    required this.session,
    required this.practice,
    required this.armed,
    required this.onDraw,
    required this.onResign,
    required this.onLobby,
    required this.onSettings,
  });

  final GameSession session;
  final bool practice;
  final _Confirm? armed;
  final VoidCallback onDraw;
  final VoidCallback onResign;
  final VoidCallback onLobby;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final result = session.gameResult;
    final error = session.errorMessage;
    final (status, color) = result != null
        ? (GameText.result(result), AppColors.accent)
        : error != null
        ? (error, AppColors.danger)
        : session.isPlayerToMove
        ? (tr('YOUR MOVE'), AppColors.accentGreen)
        : session.premove != null
        ? (tr('PREMOVE SET'), AppColors.accentBlue)
        : (practice && session.opponentThinking
              ? (tr('THINKING'), AppColors.textSecondary)
              : (tr('OPPONENT'), AppColors.textSecondary));
    final opp = session.opponentVoice.opponent;
    final mode = practice
        ? (opp == null
              ? tr('PRACTICE · {level}', {
                  'level': session.practiceDifficulty.label.toUpperCase(),
                })
              : tr('PRACTICE · {tier} TIER', {
                  'tier': opp.tier.label.toUpperCase(),
                }))
        : tr('LIVE');
    final over = result != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: PixelPalette.ink,
        border: Border(
          bottom: BorderSide(
            color: AppColors.surfaceElevated,
            width: Px.border,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 560;
          final gap = SizedBox(width: narrow ? 4 : 8);
          final readout = [
            PxIconButton(
              icon: PxIcons.home,
              tooltip: tr('Lobby'),
              onPressed: onLobby,
              active: over,
            ),
            SizedBox(width: narrow ? 8 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    mode,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(),
                  ),
                  const SizedBox(height: 4),
                  PxBlink(
                    enabled: over,
                    child: Text(
                      status.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.display(size: 16, color: color, height: 1),
                    ),
                  ),
                ],
              ),
            ),
          ];
          final keys = [
            if (!practice) ...[
              PxIconButton(
                icon: PxIcons.handshake,
                tooltip: tr('Offer draw'),
                label: armed == _Confirm.draw ? tr('SURE?') : null,
                active: armed == _Confirm.draw,
                accent: AppColors.accentBlue,
                enabled: !over,
                onPressed: onDraw,
              ),
              gap,
            ],
            PxIconButton(
              icon: PxIcons.flag,
              tooltip: tr('Resign'),
              label: armed == _Confirm.resign ? tr('SURE?') : null,
              active: armed == _Confirm.resign,
              accent: AppColors.danger,
              enabled: !over,
              onPressed: onResign,
            ),
            gap,
            if (!narrow) ...[const PxUpdateButton(), gap],
            const PxLanguageButton(),
            gap,
            const PxMusicButton(),
            gap,
            const PxMuteButton(),
            gap,
            PxIconButton(
              icon: PxIcons.gear,
              tooltip: tr('Settings'),
              onPressed: onSettings,
            ),
          ];
          final crease = DexCreaseGap.of(context);
          final row = crease > 0
              ? Row(
                  children: [
                    Expanded(child: Row(children: readout)),
                    SizedBox(width: crease),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: keys,
                      ),
                    ),
                  ],
                )
              : Row(children: [...readout, ...keys]);
          return narrow ? PxDenseIcons(child: row) : row;
        },
      ),
    );
  }
}

/// Clock specs that follow board orientation (opponent on top).
({String label, String clock, bool active}) _clockFor(
  GameSession s,
  bool practice, {
  required bool top,
}) {
  final playerWhite = s.orientationWhite;
  final white = top ? !playerWhite : playerWhite;
  final color = white ? ch.Color.WHITE : ch.Color.BLACK;
  final turn = s.chess.turn == color;
  if (top) {
    final who = s.opponentVoice.opponent?.shownName ?? 'Stockfish';
    final name = practice
        ? (s.opponentThinking ? tr('{name} · thinking', {'name': who}) : who)
        : (white ? tr('White') : tr('Black'));
    return (
      label: name,
      clock: white ? s.whiteClock : s.blackClock,
      active: turn || s.opponentThinking,
    );
  }
  return (
    label: s.profile?.username ?? tr('You'),
    clock: white ? s.whiteClock : s.blackClock,
    active: turn && !s.opponentThinking,
  );
}

Widget _clock(
  GameSession s,
  bool practice, {
  required bool top,
  bool compact = false,
}) {
  final c = _clockFor(s, practice, top: top);
  return ChessClockBar(
    label: c.label,
    clock: c.clock,
    active: c.active,
    compact: compact,
    accent: top ? AppColors.accentHot : AppColors.accent,
  );
}

/// Square board in a thick pixel frame.
class _BoardStage extends StatelessWidget {
  const _BoardStage({required this.session});
  final GameSession session;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const frame = Px.borderThick + Px.unit;
        final side = c.biggest.shortestSide - frame * 2 - Px.drop;
        // Snap to a multiple of 8 so every square is an integer size.
        final board = (side / 8).floorToDouble() * 8;
        if (board <= 0) return const SizedBox.shrink();
        return Center(
          child: PxBox(
            fill: PixelPalette.ink,
            edge: AppColors.surfaceElevated,
            edgeWidth: Px.borderThick,
            padding: const EdgeInsets.all(Px.unit),
            child: SizedBox.square(
              dimension: board,
              child: ChessBoardView(session: session),
            ),
          ),
        );
      },
    );
  }
}

class _WideLayout extends StatelessWidget {
  const _WideLayout({
    required this.session,
    required this.practice,
    this.entry,
  });
  final GameSession session;
  final bool practice;
  final Widget? entry;

  static const double _column = 340;
  static const double _twoColumn = 270;
  static const double _singleColumnMin = 720;

  Widget _bookOrLesson() => session.outOfBook
      ? _LessonBox(session: session)
      : _BookBox(session: session);

  Widget _ticker() => PxBox(
    fill: PixelPalette.ink,
    child: MoveTicker(
      moves: session.sanMoves,
      insights: AppSettings.instance.moveGrades ? session.insights : const {},
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, c) {
          // The board is height-bound; when spare width (or a somewhat
          // smaller board) buys a second column, objectives and book moves
          // both get full height. Two columns are worth a board about a
          // quarter smaller.
          const gap = 12.0;
          final twoWide = c.maxWidth - 16 - (_twoColumn * 2 + gap);
          final twoColumns = twoWide >= c.maxHeight * 0.72;
          final board = twoColumns
              ? (twoWide < c.maxHeight ? twoWide : c.maxHeight)
              : c.maxHeight;
          final columnWidth = twoColumns
              ? ((c.maxWidth - board - 16 - gap) / 2).clamp(_twoColumn, 420.0)
              : (c.maxWidth >= 1400 ? 400.0 : _column);
          // A short single column trades chrome height for panel room.
          final tight = !twoColumns && c.maxHeight < 680;
          final status = [
            _clock(session, practice, top: true, compact: tight),
            _OpponentSlot(session: session, compact: tight),
            const SizedBox(height: 8),
            MaterialStrip(session: session),
            const SizedBox(height: 8),
          ];
          return Row(
            key: ValueKey(
              twoColumns ? 'layout-two-columns' : 'layout-one-column',
            ),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _BoardStage(session: session)),
              const SizedBox(width: 16),
              if (twoColumns) ...[
                SizedBox(
                  width: columnWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...status,
                      Expanded(child: _ObjectivesBox(session: session)),
                      const SizedBox(height: 8),
                      if (entry case final entry?) ...[
                        entry,
                        const SizedBox(height: 8),
                      ],
                      _clock(session, practice, top: false),
                    ],
                  ),
                ),
                const SizedBox(width: gap),
                SizedBox(
                  width: columnWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CoachSlot(session: session, top: true),
                      Expanded(flex: 3, child: _bookOrLesson()),
                      const SizedBox(height: 8),
                      Expanded(
                        flex: session.outOfBook ? 1 : 2,
                        child: _ticker(),
                      ),
                    ],
                  ),
                ),
              ] else
                SizedBox(
                  width: _column,
                  child: _MinHeight(
                    min: _singleColumnMin,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...status,
                        Expanded(
                          flex: 3,
                          child: entry == null
                              ? _ObjectivesBox(session: session)
                              : SingleChildScrollView(child: entry),
                        ),
                        _CoachSlot(session: session, compact: tight),
                        const SizedBox(height: 8),
                        Expanded(flex: 2, child: _bookOrLesson()),
                        const SizedBox(height: 8),
                        SizedBox(height: tight ? 64 : 96, child: _ticker()),
                        const SizedBox(height: 8),
                        _clock(session, practice, top: false, compact: tight),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Fills the height it is given, scrolling instead when that is under [min].
class _MinHeight extends StatelessWidget {
  const _MinHeight({required this.min, required this.child});
  final double min;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => c.maxHeight >= min
        ? child
        : SingleChildScrollView(
            child: SizedBox(height: min, child: child),
          ),
  );
}

/// Objectives and book boxes: their lists bring their own inner padding.
const _panelPad = EdgeInsets.all(6);

class _ObjectivesBox extends StatelessWidget {
  const _ObjectivesBox({required this.session});
  final GameSession session;

  @override
  Widget build(BuildContext context) => PxBox(
    edge: AppColors.accentGreen,
    padding: _panelPad,
    child: GoalsPanel(session: session),
  );
}

class _CoachSlot extends StatelessWidget {
  const _CoachSlot({
    required this.session,
    this.compact = false,
    this.top = false,
  });
  final GameSession session;
  final bool compact;

  /// First in its column: the gap goes below instead of above.
  final bool top;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session.coach,
    builder: (context, _) => session.coach.active
        ? Padding(
            padding: top
                ? const EdgeInsets.only(bottom: 8)
                : const EdgeInsets.only(top: 8),
            child: CoachPanel(
              coach: session.coach,
              compact: compact,
              onShowSquares: (squares) => squares == null
                  ? session.clearKeywordEffect(owner: 'coach')
                  : session.setKeywordEffect(
                      KeywordBoardEffect(
                        mode: KeywordBoardMode.highlight,
                        highlightSquares: squares,
                      ),
                      owner: 'coach',
                    ),
            ),
          )
        : const SizedBox.shrink(),
  );
}

/// The practice opponent across the board: portrait plus their latest line.
class _OpponentSlot extends StatelessWidget {
  const _OpponentSlot({required this.session, this.compact = false});
  final GameSession session;
  final bool compact;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session.opponentVoice,
    builder: (context, _) {
      final voice = session.opponentVoice;
      final o = voice.opponent;
      if (o == null) return const SizedBox.shrink();
      final line = voice.current;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          key: const ValueKey('opponent-slot'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: '${o.shownName} · ${o.role}\n${o.blurb}',
              child: OpponentPortrait(opponent: o, size: compact ? 28 : 40),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topLeft,
                  children: [...previous, ?current],
                ),
                child: line == null
                    ? Text(
                        '${o.shownName.toUpperCase()} · ${o.role}',
                        key: const ValueKey('opponent-idle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(color: o.accent),
                      )
                    : OpponentSpeech(
                        key: ObjectKey(line),
                        opponent: o,
                        text: line.text,
                      ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _BookBox extends StatelessWidget {
  const _BookBox({required this.session});
  final GameSession session;

  @override
  Widget build(BuildContext context) => PxBox(
    padding: _panelPad,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: PxHeader(tr('Book moves'), accent: AppColors.accent),
        ),
        Expanded(child: BookPanel(session: session)),
      ],
    ),
  );
}

class _LessonBox extends StatelessWidget {
  const _LessonBox({required this.session});
  final GameSession session;

  @override
  Widget build(BuildContext context) => PxBox(
    edge: AppColors.accentGreen,
    padding: _panelPad,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: PxHeader(tr('Lesson'), accent: AppColors.accentGreen),
        ),
        Expanded(child: ObjectiveLesson(session: session)),
      ],
    ),
  );
}

class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout({
    required this.session,
    required this.practice,
    required this.tab,
    required this.onTab,
    this.entry,
  });

  final GameSession session;
  final bool practice;
  final int tab;
  final ValueChanged<int> onTab;
  final Widget? entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _clock(session, practice, top: true, compact: true),
          _OpponentSlot(session: session, compact: true),
          const SizedBox(height: 6),
          Expanded(flex: 6, child: _BoardStage(session: session)),
          const SizedBox(height: 6),
          _clock(session, practice, top: false, compact: true),
          const SizedBox(height: 8),
          MaterialStrip(session: session),
          if (session.objectives.actions.firstOrNull case final c?) ...[
            const SizedBox(height: 8),
            if (session.objectives.stateOf(c).due)
              QuickCheckBar(session: session, objective: c)
            else
              ReadFeedbackCard(session: session, objective: c, compact: true),
          ] else
            _CoachSlot(session: session, compact: true),
          const SizedBox(height: 8),
          if (entry case final entry?)
            Expanded(flex: 3, child: SingleChildScrollView(child: entry))
          else ...[
            PxTabs(
              labels: [
                tr('GOALS'),
                if (session.outOfBook) tr('LESSON') else tr('BOOK'),
                tr('MOVES'),
              ],
              index: tab,
              onChanged: onTab,
            ),
            Expanded(
              flex: 3,
              child: PxBox(
                padding: _panelPad,
                child: switch (tab) {
                  1 when session.outOfBook => ObjectiveLesson(session: session),
                  1 => BookPanel(session: session),
                  2 => MoveTicker(
                    moves: session.sanMoves,
                    insights: AppSettings.instance.moveGrades
                        ? session.insights
                        : const {},
                  ),
                  _ => GoalsPanel(
                    session: session,
                    compact: true,
                    showCheck: false,
                  ),
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks "Is it safe?" before a Fundamentals move: their checks, their
/// captures, and what the move leaves to be won.
class _SafetyDialog extends StatelessWidget {
  const _SafetyDialog({required this.check});

  final SafetyCheck check;

  static String _list(List<String> items) {
    if (items.isEmpty) return tr('none');
    const shown = 4;
    if (items.length <= shown) return items.join(', ');
    return tr('{items} and {count} more', {
      'items': items.take(shown).join(', '),
      'count': items.length - shown,
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget line(String head, List<String> items, Color accent) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$head  ',
              style: AppType.label(
                size: AppType.minCaption,
                color: items.isEmpty ? AppColors.textSecondary : accent,
              ),
            ),
            TextSpan(text: _list(items), style: pxDialogBody()),
          ],
        ),
      ),
    );
    return PxDialogFrame(
      key: const ValueKey('safety-check'),
      title: tr('Is it safe?'),
      accent: AppColors.accentGreen,
      maxWidth: 520,
      actions: [
        PxButton(
          key: const ValueKey('safety-back'),
          title: tr('Back'),
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(SafetyAnswer.back),
        ),
        PxButton(
          key: const ValueKey('safety-stop'),
          title: tr('Stop asking'),
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(SafetyAnswer.playAndStop),
        ),
        PxButton(
          key: const ValueKey('safety-play'),
          title: tr('Play {san}', {'san': Notation.san(check.san)}),
          primary: true,
          dense: true,
          expand: false,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(SafetyAnswer.play),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('After {san}, what can they do?', {
              'san': Notation.san(check.san),
            }),
            style: pxDialogBody(),
          ),
          line(tr('CHECKS'), [
            for (final m in check.checks) Notation.san(m),
          ], AppColors.danger),
          line(tr('CAPTURES'), [
            for (final m in check.captures) Notation.san(m),
          ], AppColors.accentHot),
          line(tr('LEFT TO BE WON'), check.loose, AppColors.danger),
          const SizedBox(height: 12),
          Text(
            tr(
              'Stop asking plays the move and turns this check off until '
              'the game ends.',
            ),
            style: AppType.bodySecondary(size: AppType.minBody),
          ),
        ],
      ),
    );
  }
}
