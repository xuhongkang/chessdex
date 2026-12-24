import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/ui/widgets/scout_dialog.dart';
import 'package:chessdex/i18n/game_text.dart';
import 'package:chessdex/board/piece_tracker.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/history/famous_dialogue.dart';
import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/i18n/opening_names.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/chess_clock.dart';
import 'package:chessdex/ui/widgets/coach_panel.dart';
import 'package:chessdex/ui/widgets/mini_board.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/widgets/move_marks.dart';
import 'package:chessdex/ui/widgets/opponent_widgets.dart';
import 'package:chessdex/ui/widgets/settings_dialog.dart';

enum PlaybackShelf {
  mine,
  famous,
  link;

  String get label => switch (this) {
    mine => tr('Mine'),
    famous => tr('Famous'),
    link => tr('Link'),
  };
}

/// What the game panel shows beside the board.
enum PlaybackTab {
  moves,
  about,
  share;

  String get label => switch (this) {
    moves => tr('Moves'),
    about => tr('About'),
    share => tr('Share'),
  };
}

/// Replays games played in this app, games shared with you as links, and
/// the famous games that ship with it.
class PlaybackScreen extends StatefulWidget {
  const PlaybackScreen({
    super.key,
    this.link,
    this.id,
    this.famous,
    this.history,
    this.emit,
  });

  /// Where step sounds go; defaults to [FeedbackSystem.instance].
  final void Function(FeedbackIntent)? emit;

  /// A shared link (or PGN) to open straight away.
  final String? link;

  /// A game from history.
  final String? id;

  /// A [FamousGame.id].
  final String? famous;

  /// Defaults to [GameHistory.instance].
  final GameHistory? history;

  @override
  State<PlaybackScreen> createState() => _PlaybackScreenState();
}

class _PlaybackScreenState extends State<PlaybackScreen> {
  static const _step = Duration(milliseconds: 900);

  GameHistory get _history => widget.history ?? GameHistory.instance;

  PlaybackShelf _shelf = PlaybackShelf.mine;
  PlaybackTab _tab = PlaybackTab.moves;
  GameRecord? _game;
  FamousGame? _famous;
  List<String> _positions = const [];
  int _ply = 0;
  bool _flipped = false;

  /// Who watches a famous game with you.
  CoachId _watcher = CoachId.lookup(AppSettings.instance.coach) ?? CoachId.lee;
  Timer? _timer;
  String? _linkError;
  final _linkField = TextEditingController();
  final _focus = FocusNode(debugLabel: 'playback');

  @override
  void initState() {
    super.initState();
    _history.addListener(_onHistory);
    FamousDialogue.instance.addListener(_onDialogue);
    _openFromRoute();
    if (!FamousDialogue.instance.loaded) {
      _dialogueLoading = true;
      unawaited(
        FamousDialogue.instance.load().whenComplete(() {
          if (mounted) setState(() => _dialogueLoading = false);
        }),
      );
    }
  }

  bool _dialogueLoading = false;

  void _onDialogue() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(PlaybackScreen old) {
    super.didUpdateWidget(old);
    if (old.link != widget.link ||
        old.id != widget.id ||
        old.famous != widget.famous) {
      _openFromRoute();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _history.removeListener(_onHistory);
    FamousDialogue.instance.removeListener(_onDialogue);
    _linkField.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onHistory() {
    if (mounted) setState(() {});
  }

  void _openFromRoute() {
    if (widget.link case final link? when link.isNotEmpty) {
      _shelf = PlaybackShelf.link;
      _linkField.text = link;
      _openLink(link);
      return;
    }
    if (widget.famous case final id?) {
      if (famousById(id) case final f?) {
        _shelf = PlaybackShelf.famous;
        _openFamous(f);
        return;
      }
    }
    if (widget.id case final id?) {
      if (_history.byId(id) case final g?) {
        _open(g);
        return;
      }
    }
    final latest = _history.games.firstOrNull;
    if (latest != null) {
      _open(latest);
    } else {
      _shelf = PlaybackShelf.famous;
      _openFamous(famousGames.first);
    }
  }

  void _open(GameRecord game, {FamousGame? famous, bool fromStart = false}) {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _game = game;
      _famous = famous;
      _positions = game.positions();
      _ply = fromStart || famous != null ? 0 : _positions.length - 1;
      _flipped = game.playerWhite == false;
      _linkError = null;
    });
  }

  void _openFamous(FamousGame f) => _open(f.record, famous: f);

  void _openLink(String text) {
    final game = GameRecord.fromShared(text);
    if (game == null) {
      setState(
        () => _linkError = tr(
          "That doesn't look like a ChessDex link or PGN. Check that the "
          'whole link was copied.',
        ),
      );
      return;
    }
    unawaited(_history.save(game));
    _open(game, fromStart: true);
  }

  // -------------------------------------------------------------- stepping

  void _go(int ply) {
    if (_positions.isEmpty) return;
    final next = ply.clamp(0, _positions.length - 1);
    if (next == _ply) return;
    _playStep(_ply, next);
    setState(() => _ply = next);
  }

  /// One step plays that move's sound, as in live play (a step back plays
  /// the move being taken back); a jump plays a plain move.
  void _playStep(int from, int to) {
    final game = _game;
    if (game == null) return;
    final emit = widget.emit ?? FeedbackSystem.instance.emit;
    if ((to - from).abs() != 1) {
      emit(FeedbackIntent.move);
      return;
    }
    final i = to > from ? from : to;
    final before = ch.Chess();
    if (!before.load(_positions[i])) return;
    final after = ch.Chess();
    final gives =
        to > from &&
        after.load(_positions[to]) &&
        after.in_check &&
        !after.in_checkmate;
    emit(moveSound(boardPlacement(before), game.uci[i], gives: gives));
  }

  void _togglePlay() {
    if (_timer != null) {
      setState(() {
        _timer?.cancel();
        _timer = null;
      });
      return;
    }
    if (_ply >= _positions.length - 1) _ply = 0;
    setState(() {
      _timer = Timer.periodic(_step, (_) {
        if (_ply >= _positions.length - 1) {
          setState(() {
            _timer?.cancel();
            _timer = null;
          });
        } else {
          _go(_ply + 1);
        }
      });
    });
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft) {
      _go(_ply - 1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _go(_ply + 1);
    } else if (k == LogicalKeyboardKey.home ||
        k == LogicalKeyboardKey.arrowUp) {
      _go(0);
    } else if (k == LogicalKeyboardKey.end ||
        k == LogicalKeyboardKey.arrowDown) {
      _go(_positions.length - 1);
    } else if (k == LogicalKeyboardKey.space) {
      _togglePlay();
    } else if (k == LogicalKeyboardKey.keyF) {
      setState(() => _flipped = !_flipped);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------- sharing

  Future<void> _copy(String text, String note) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return PxScaffold(
      dex: DexSize.slim,
      top: PxTopBar(
        title: tr('Playback'),
        onBack: () => context.go('/'),
        actions: const [SettingsButton()],
      ),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 980) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: c.maxWidth >= 1400 ? 360 : 300,
                      child: _library(),
                    ),
                    const SizedBox(width: 16),
                    Expanded(child: _viewer(wide: true)),
                  ],
                );
              }
              return _NarrowPlayback(
                viewer: _viewer(wide: false),
                library: _library(),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _library() {
    return PxPanel(
      title: tr('Library'),
      accent: PixelPalette.cyan,
      expandChild: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final s in PlaybackShelf.values) ...[
                if (s.index > 0) const SizedBox(width: 6),
                Expanded(
                  child: PxChip(
                    key: ValueKey('shelf-${s.name}'),
                    label: s.label,
                    accent: PixelPalette.cyan,
                    selected: s == _shelf,
                    onPressed: () => setState(() => _shelf = s),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: switch (_shelf) {
              PlaybackShelf.mine => _historyList(),
              PlaybackShelf.famous => _famousList(),
              PlaybackShelf.link => _linkBox(),
            },
          ),
        ],
      ),
    );
  }

  Widget _historyList() {
    final games = _history.games;
    if (games.isEmpty && !_history.loaded) {
      return PxLoader(label: tr('Loading your games'));
    }
    if (games.isEmpty) {
      return Text(
        tr(
          'Games you finish in ChessDex land here, along with games people '
          'share with you. Only games played in this app are kept.',
        ),
        style: _dimOf(context),
      );
    }
    return ListView.separated(
      key: const ValueKey('history-list'),
      itemCount: games.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        final g = games[i];
        return PxButton(
          key: ValueKey('history-${g.id}'),
          title: g.title,
          subtitle: [
            if (g.source == GameSource.shared) tr('Shared'),
            _outcome(g),
            trn(g.moveCount, '{n} move', '{n} moves'),
            _date(g.playedAt),
          ].join(' · '),
          dense: true,
          selected: _game?.id == g.id,
          accent: g.source == GameSource.shared
              ? PixelPalette.cyan
              : AppColors.accent,
          onPressed: () => _open(g),
        );
      },
    );
  }

  Widget _famousList() {
    return ListView.separated(
      key: const ValueKey('famous-list'),
      itemCount: famousGames.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        final f = famousGames[i];
        return PxButton(
          key: ValueKey('famous-${f.id}'),
          title: f.title,
          subtitle: '${f.event} · ${f.year}',
          dense: true,
          selected: _famous?.id == f.id,
          accent: AppColors.accentHot,
          onPressed: () => _openFamous(f),
        );
      },
    );
  }

  Widget _linkBox() {
    return ListView(
      children: [
        Text(
          tr(
            'Paste a ChessDex link someone sent you (or any PGN) to watch the '
            'game. It is saved to your games.',
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 10),
        PxTextField(
          key: const ValueKey('link-field'),
          controller: _linkField,
          label: 'chessdex://replay/',
          textInputAction: TextInputAction.go,
          onSubmitted: _openLink,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PxButton(
                title: tr('Paste'),
                dense: true,
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  final text = data?.text;
                  if (text == null || text.isEmpty) return;
                  _linkField.text = text;
                  _openLink(text);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PxButton(
                key: const ValueKey('open-link'),
                title: tr('Open link'),
                dense: true,
                primary: true,
                accent: PixelPalette.cyan,
                onPressed: () => _openLink(_linkField.text),
              ),
            ),
          ],
        ),
        if (_linkError case final error?) ...[
          const SizedBox(height: 8),
          Text(error, style: _dimOf(context).copyWith(color: AppColors.danger)),
        ],
      ],
    );
  }

  Widget _viewer({required bool wide}) {
    final game = _game;
    if (game == null) return const SizedBox.shrink();
    final last = _ply == 0 ? null : game.uci[_ply - 1];
    final (grade, tactic) = _marksAt(game, _ply);
    final board = MiniBoard(
      key: const ValueKey('playback-board'),
      fen: _positions[_ply],
      lastMove: last,
      flipped: _flipped,
      grade: grade,
      tactic: tactic,
    );
    final stage = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _strip(game, white: _flipped),
        const SizedBox(height: 6),
        board,
        const SizedBox(height: 6),
        _strip(game, white: !_flipped),
        const SizedBox(height: 8),
        _controls(),
      ],
    );
    final coach = _coachPanel(game);
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (coach != null) ...[coach, const SizedBox(height: 12)],
        Expanded(child: _gamePanel(game)),
      ],
    );
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: stage,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: coach == null ? 520 : (_bothSpeak(game) ? 820 : 680),
            child: side,
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        // Room under and over the board for the two player strips and the
        // controls.
        final boardSide = (c.maxHeight - 150).clamp(240.0, c.maxWidth * 0.58);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: boardSide, child: stage),
            const SizedBox(width: 16),
            Expanded(child: side),
          ],
        );
      },
    );
  }

  /// One player's strip beside the board: who they are, whose move it is,
  /// and their clock at this point of the game.
  Widget _strip(GameRecord game, {required bool white}) {
    final clocks = game.clocksAt(_ply);
    final atEnd = _ply == _positions.length - 1;
    final toMove = !atEnd && _ply.isEven == white;
    final mine = game.playerWhite == white;
    final mover = _ply > 0 && _ply.isOdd == white;
    final before = game.clocksAt(_ply - 1);
    String? spent;
    if (mover && clocks != null && before != null) {
      final a = clockSeconds(white ? before.white : before.black);
      final b = clockSeconds(white ? clocks.white : clocks.black);
      if (a != null && b != null && a - b >= 1) spent = _duration(a - b);
    }
    return _PlayerStrip(
      key: ValueKey('pb-strip-${white ? 'w' : 'b'}'),
      name: GameText.name(white ? game.white : game.black),
      white: white,
      toMove: toMove,
      mine: mine,
      clock: clocks == null ? null : (white ? clocks.white : clocks.black),
      spent: spent,
    );
  }

  static String _duration(double seconds) {
    final s = seconds.round();
    return s < 60
        ? tr('{seconds}s', {'seconds': s})
        : tr('{minutes}m {seconds}s', {
            'minutes': s ~/ 60,
            'seconds': (s % 60).toString().padLeft(2, '0'),
          });
  }

  /// The stored grade and tactic of the move that reached [ply]; nothing
  /// for games saved without them, or when grades are switched off.
  (MoveGrade?, TacticKind?) _marksAt(GameRecord game, int ply) {
    if (ply == 0 || !AppSettings.instance.moveGrades) return (null, null);
    final i = ply - 1;
    return (
      i < game.grades.length ? game.grades[i] : null,
      i < game.tactics.length ? game.tactics[i] : null,
    );
  }

  Widget _controls() {
    final end = _positions.length - 1;
    final playing = _timer != null;
    Widget button(String key, PxIcons icon, String tip, VoidCallback? on) =>
        PxIconButton(
          key: ValueKey(key),
          icon: icon,
          tooltip: tip,
          accent: PixelPalette.cyan,
          active: key == 'pb-play',
          enabled: on != null,
          onPressed: on,
        );
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        button(
          'pb-first',
          PxIcons.first,
          tr('Start (Home)'),
          _ply > 0 ? () => _go(0) : null,
        ),
        const SizedBox(width: 6),
        button(
          'pb-prev',
          PxIcons.stepBack,
          tr('Back (Left)'),
          _ply > 0 ? () => _go(_ply - 1) : null,
        ),
        const SizedBox(width: 6),
        button(
          'pb-play',
          playing ? PxIcons.pause : PxIcons.play,
          playing ? tr('Pause (Space)') : tr('Play (Space)'),
          _togglePlay,
        ),
        const SizedBox(width: 6),
        button(
          'pb-next',
          PxIcons.stepForward,
          tr('Forward (Right)'),
          _ply < end ? () => _go(_ply + 1) : null,
        ),
        const SizedBox(width: 6),
        button(
          'pb-last',
          PxIcons.last,
          tr('End (End)'),
          _ply < end ? () => _go(end) : null,
        ),
        const SizedBox(width: 6),
        button(
          'pb-flip',
          PxIcons.flip,
          tr('Flip board (F)'),
          () => setState(() => _flipped = !_flipped),
        ),
        const SizedBox(width: 10),
        Text(
          '$_ply/$end',
          key: const ValueKey('pb-ply'),
          style: AppType.label(),
        ),
      ],
    );
    return MediaQuery.sizeOf(context).width < 600
        ? PxDenseIcons(child: row)
        : row;
  }

  /// The game itself: what it was, then its moves, its story, or ways to
  /// pass it on, one at a time.
  Widget _gamePanel(GameRecord game) {
    final famous = _famous;
    final notes = _lines(game).length;
    return PxPanel(
      title: famous?.title ?? tr('Game'),
      accent: famous != null ? AppColors.accentHot : AppColors.accent,
      expandChild: true,
      child: Column(
        key: const ValueKey('playback-details'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(game.title, style: AppType.display(size: 16, height: 1.2)),
          const SizedBox(height: 4),
          Text(
            [
              if (game.event != null) GameText.event(game.event!),
              if (famous != null) '${famous.year}' else _date(game.playedAt),
              '${game.result}  ${GameText.result(game.resultText ?? '')}'
                  .trim(),
            ].join(' · '),
            style: _dimOf(context),
          ),
          if (game.opening != null) ...[
            const SizedBox(height: 2),
            Text(OpeningNames.display(game.opening!), style: AppType.label()),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              for (final t in PlaybackTab.values) ...[
                if (t.index > 0) const SizedBox(width: 6),
                Expanded(
                  child: PxChip(
                    key: ValueKey('pb-tab-${t.name}'),
                    label: t == PlaybackTab.moves && notes > 0
                        ? trn(notes, '{tab} · {n} note', '{tab} · {n} notes', {
                            'tab': t.label,
                          })
                        : t.label,
                    accent: famous != null
                        ? AppColors.accentHot
                        : AppColors.accent,
                    selected: t == _tab,
                    onPressed: () => setState(() => _tab = t),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: switch (_tab) {
              PlaybackTab.moves => ListView(
                key: const ValueKey('pb-moves'),
                children: [_notation(game)],
              ),
              PlaybackTab.about => _about(game),
              PlaybackTab.share => _share(game),
            },
          ),
        ],
      ),
    );
  }

  Widget _about(GameRecord game) {
    final famous = _famous;
    final coach = CoachId.values
        .where((c) => c.title == game.coach)
        .firstOrNull;
    final review = game.review;
    final parts = <Widget>[
      if (famous != null) ...[
        Text(famous.summary, style: _bodyOf(context)),
        const SizedBox(height: 10),
        PxHeader(tr('About this game'), accent: AppColors.accentHot),
        const SizedBox(height: 4),
        Text(famous.why, style: _bodyOf(context)),
      ],
      if (review != null) ...[
        if (famous != null) const SizedBox(height: 12),
        PxHeader(tr('Takeaway'), accent: coach?.accent ?? AppColors.accent),
        const SizedBox(height: 6),
        PxBox(
          fill: AppColors.surface,
          edge: coach?.accent ?? AppColors.border,
          shadowDepth: 0,
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (coach != null) ...[
                CoachPortrait(coach: coach, size: 40),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  review,
                  key: const ValueKey('playback-review'),
                  style: _bodyOf(context),
                ),
              ),
            ],
          ),
        ),
      ],
      if (game.clocks.isNotEmpty) ...[
        const SizedBox(height: 12),
        PxHeader(tr('Time'), accent: PixelPalette.cyan),
        const SizedBox(height: 6),
        Text(_timeSummary(game), style: _bodyOf(context)),
      ],
    ];
    if (parts.isEmpty) {
      return Text(
        tr(
          'Nothing more was written about this game. Its moves and any lines '
          'said during it are under Moves.',
        ),
        style: _dimOf(context),
      );
    }
    return ListView(key: const ValueKey('pb-about'), children: parts);
  }

  /// Where each side's clock started and ended.
  static String _timeSummary(GameRecord game) {
    final first = game.clocks.first;
    final last = game.clocks.last;
    String side(String name, String a, String b) => tr(
      '{name}: {start} at the start, {end} at the end.',
      {'name': name, 'start': formatChessClock(a), 'end': formatChessClock(b)},
    );
    return [
      side(GameText.name(game.white), first.white, last.white),
      side(GameText.name(game.black), first.black, last.black),
    ].join('\n');
  }

  /// The site a saved game was played on, and who the opponent was if the
  /// record knows (ghost games do; online games learn it from the site).
  static (ChessPlatform, String?)? _scoutable(GameRecord game) {
    final event = game.event ?? '';
    const ghostEvent = 'Practice · Ghost · ';
    for (final site in ChessPlatform.values) {
      if (site.isPractice) continue;
      if (event == site.displayName) return (site, null);
      if (event == '$ghostEvent${site.displayName}') {
        final them = game.playerWhite == false ? game.white : game.black;
        return (site, them.replaceAll(' (ghost)', ''));
      }
    }
    return null;
  }

  Future<void> _scout(GameRecord game) async {
    final (site, known) = _scoutable(game)!;
    var name = known;
    if (name == null && game.playerWhite != null) {
      final me = game.playerWhite! ? game.white : game.black;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('Looking up your opponent'))));
      name = await ScoutService.instance.identifyOpponent(site, me, game.uci);
    }
    if (!mounted) return;
    final ghost = await showScoutDialog(context, site: site, name: name);
    if (ghost == null || !mounted) return;
    final controller = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(appControllerProvider);
    await controller.sparWith(ghost);
    if (mounted) context.go('/lobby');
  }

  Widget _share(GameRecord game) {
    return ListView(
      key: const ValueKey('pb-share'),
      children: [
        if (game.source != GameSource.famous) ...[
          PxButton(
            key: const ValueKey('share-link'),
            title: tr('Copy share link'),
            subtitle: tr('Anyone with ChessDex can open it'),
            primary: true,
            accent: PixelPalette.cyan,
            trailing: const PxIcon(
              PxIcons.link,
              size: 16,
              color: PixelPalette.ink,
            ),
            onPressed: () => _copy(
              game.shareLink(),
              tr('Link copied. Send it to anyone with ChessDex.'),
            ),
          ),
          const SizedBox(height: 8),
        ],
        PxButton(
          key: const ValueKey('copy-pgn'),
          title: tr('Copy PGN'),
          subtitle: tr('For any chess program'),
          dense: true,
          onPressed: () => _copy(game.toPgn(), tr('PGN copied.')),
        ),
        if (game.source == GameSource.local && _scoutable(game) != null) ...[
          const SizedBox(height: 8),
          PxButton(
            key: const ValueKey('scout-opponent'),
            title: tr('Spar with their ghost'),
            subtitle: tr(
              'Scout their public games, then play them in practice',
            ),
            dense: true,
            accent: AppColors.accentBlue,
            trailing: const PxIcon(
              PxIcons.ghost,
              size: 14,
              color: AppColors.accentBlue,
            ),
            onPressed: () => _scout(game),
          ),
        ],
        if (game.source != GameSource.famous) ...[
          const SizedBox(height: 16),
          PxButton(
            key: const ValueKey('remove-game'),
            title: tr('Remove from my games'),
            dense: true,
            accent: AppColors.danger,
            onPressed: () async {
              await _history.remove(game.id);
              if (!mounted) return;
              setState(() => _game = null);
              _openFromRoute();
            },
          ),
        ],
      ],
    );
  }

  // ----------------------------------------------------------------- coach

  /// The coach whose lines play along: the game's own, or the one picked to
  /// watch a famous game with.
  CoachId? _speakerFor(GameRecord game) =>
      _famous != null ? _watcher : CoachId.lookup(game.coach);

  PracticeOpponent? _opponentFor(GameRecord game) =>
      _famous != null ? null : PracticeOpponent.lookup(game.opponent);

  /// What was said along the game. Waiting lines ("Give me a second")
  /// belong to the live game only; older saves that kept them drop them.
  List<SpokenLine> _lines(GameRecord game) {
    if (_famous case final f?) {
      return FamousDialogue.instance.lines(f.id, _watcher);
    }
    final waits = _opponentFor(game)?.lines(CoachCue.thinking).toSet() ?? {};
    return [
      for (final l in game.dialogue)
        if (l.speaker != Speaker.opponent || !waits.contains(l.text)) l,
    ];
  }

  /// The game has a coach panel and an opponent panel.
  bool _bothSpeak(GameRecord game) =>
      _famous == null &&
      _speakerFor(game) != null &&
      _opponentFor(game) != null &&
      _lines(game).any((l) => l.speaker == Speaker.opponent) &&
      _lines(game).any((l) => l.speaker == Speaker.coach);

  /// The coach's panel, then the opponent's under it when one spoke.
  Widget? _coachPanel(GameRecord game) {
    final coach = _speakerFor(game);
    final opp = _opponentFor(game);
    final lines = _lines(game);
    final famous = _famous;
    if (lines.isEmpty && famous == null) return null;
    if (coach == null && opp == null) return null;
    if (famous != null && _dialogueLoading) {
      final accent = coach?.accent ?? AppColors.accent;
      return PxPanel(
        key: const ValueKey('playback-coach'),
        title: tr('Coach'),
        accent: accent,
        child: PxLoader(label: tr('Loading commentary'), accent: accent),
      );
    }
    bool fromOpponent(SpokenLine l) =>
        l.speaker == Speaker.opponent && opp != null;
    final coachLines = [
      for (final l in lines)
        if (!fromOpponent(l)) l,
    ];
    final oppLines = [
      for (final l in lines)
        if (fromOpponent(l)) l,
    ];
    final picker = famous == null
        ? null
        : FamousDialogue.instance.coachesFor(famous.id);
    final showCoach =
        coach != null && (famous != null || coachLines.isNotEmpty);
    final showOpp = opp != null && oppLines.isNotEmpty;
    if (!showCoach && !showOpp) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCoach)
          PxPanel(
            key: const ValueKey('playback-coach'),
            title: tr('Coach'),
            accent: coach.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (picker != null && picker.isNotEmpty) ...[
                  Text(tr('Watch with'), style: AppType.label()),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final c in picker)
                        Tooltip(
                          message: c.shownName,
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: ValueKey('watch-${c.name}'),
                              onTap: () => setState(() => _watcher = c),
                              child: Opacity(
                                opacity: c == _watcher ? 1 : 0.55,
                                child: CoachPortrait(coach: c, size: 28),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                _speech(
                  id: 'coach',
                  portrait: CoachPortrait(coach: coach, size: 44),
                  name: coach.shownName,
                  accent: coach.accent,
                  lines: coachLines,
                ),
              ],
            ),
          ),
        if (showCoach && showOpp) const SizedBox(height: 12),
        if (showOpp)
          PxPanel(
            key: const ValueKey('playback-opponent'),
            title: tr('Opponent'),
            accent: opp.accent,
            child: _speech(
              id: 'opponent',
              portrait: OpponentPortrait(opponent: opp, size: 44),
              name: opp.shownName,
              accent: opp.accent,
              lines: oppLines,
            ),
          ),
      ],
    );
  }

  /// A portrait and the latest of [lines] said by now, typed out a letter
  /// at a time like in a live game.
  Widget _speech({
    required String id,
    required Widget portrait,
    required String name,
    required Color accent,
    required List<SpokenLine> lines,
  }) {
    final said = lines.where((l) => l.ply <= _ply).lastOrNull;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        portrait,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name.toUpperCase(), style: AppType.label(color: accent)),
              const SizedBox(height: 4),
              if (said == null)
                Text(
                  lines.isEmpty
                      ? tr('No lines for this game yet.')
                      : tr('Step forward and {name} will chime in.', {
                          'name': name,
                        }),
                  key: ValueKey('playback-$id-waiting'),
                  style: _dimOf(context),
                )
              else
                PxTypewriter(
                  key: ValueKey(
                    'playback-$id-line-${said.ply}-${said.text.hashCode}',
                  ),
                  text: said.text,
                  style: _bodyOf(context),
                  charsPerSecond: 60,
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// The moves with each spoken line set right under the move it is about,
  /// like an annotated game on a blog: a run of moves, a note, then the
  /// moves pick up again ("12… Nf6").
  Widget _notation(GameRecord game) {
    final lines = _lines(game);
    final byPly = <int, List<(int, SpokenLine)>>{};
    for (final (i, l) in lines.indexed) {
      byPly.putIfAbsent(l.ply, () => []).add((i, l));
    }
    final current = lines.where((l) => l.ply <= _ply).lastOrNull;
    final coach = _speakerFor(game);
    final opp = _opponentFor(game);

    Widget chip(int i) => _MoveChip(
      key: ValueKey('ply-${i + 1}'),
      san: game.san[i],
      grade: i < game.grades.length ? game.grades[i] : null,
      selected: _ply == i + 1,
      onTap: () => _go(i + 1),
    );

    Widget note(int i, SpokenLine l) {
      final byOpponent = l.speaker == Speaker.opponent && opp != null;
      return _Note(
        key: ValueKey('coach-line-$i'),
        line: l,
        portrait: byOpponent
            ? OpponentPortrait(opponent: opp, size: 22)
            : coach != null
            ? CoachPortrait(coach: coach, size: 22)
            : null,
        name: byOpponent ? opp.shownName : null,
        accent: byOpponent
            ? opp.accent
            : coach?.accent ?? opp?.accent ?? AppColors.accent,
        reached: l.ply <= _ply,
        current: identical(l, current),
        onTap: () => _go(l.ply),
      );
    }

    final blocks = <Widget>[
      for (final (i, l) in byPly[0] ?? const <(int, SpokenLine)>[]) note(i, l),
    ];
    var run = <Widget>[];
    void flush() {
      if (run.isEmpty) return;
      blocks.add(Wrap(spacing: 8, runSpacing: 4, children: run));
      run = <Widget>[];
    }

    for (var i = 0; i < game.san.length; i++) {
      final white = i.isEven;
      if (white || run.isEmpty) {
        run.add(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${i ~/ 2 + 1}${white ? '.' : '…'}', style: AppType.label()),
              const SizedBox(width: 2),
              chip(i),
              if (white && i + 1 < game.san.length && !byPly.containsKey(i + 1))
                chip(i + 1),
            ],
          ),
        );
        if (white && i + 1 < game.san.length && !byPly.containsKey(i + 1)) {
          i++;
        }
      } else {
        run.add(chip(i));
      }
      if (byPly[i + 1] case final notes?) {
        flush();
        for (final (n, l) in notes) {
          blocks.add(note(n, l));
        }
      }
    }
    run.add(
      Padding(
        padding: const EdgeInsets.only(left: 6, top: 3),
        child: Text(game.result, style: AppType.label(color: AppColors.accent)),
      ),
    );
    flush();
    return Column(
      key: const ValueKey('playback-notation'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in blocks)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: b),
      ],
    );
  }

  static String _outcome(GameRecord g) {
    final white = g.playerWhite;
    if (g.result == '1/2-1/2') return tr('Draw');
    if (white == null || g.result == '*') return g.result;
    final won = (g.result == '1-0') == white;
    return won ? tr('Won') : tr('Lost');
  }

  static String _date(DateTime d) {
    final args = {'day': d.day, 'year': d.year};
    return switch (d.month) {
      1 => tr('Jan {day}, {year}', args),
      2 => tr('Feb {day}, {year}', args),
      3 => tr('Mar {day}, {year}', args),
      4 => tr('Apr {day}, {year}', args),
      5 => tr('May {day}, {year}', args),
      6 => tr('Jun {day}, {year}', args),
      7 => tr('Jul {day}, {year}', args),
      8 => tr('Aug {day}, {year}', args),
      9 => tr('Sep {day}, {year}', args),
      10 => tr('Oct {day}, {year}', args),
      11 => tr('Nov {day}, {year}', args),
      _ => tr('Dec {day}, {year}', args),
    };
  }
}

/// A spoken line set into the notation under its move.
class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.line,
    required this.portrait,
    required this.accent,
    required this.reached,
    required this.current,
    required this.onTap,
    this.name,
  });

  final SpokenLine line;
  final Widget? portrait;
  final Color accent;

  /// Who said it, when it was not the coach.
  final String? name;

  /// The board has reached this line's move.
  final bool reached;

  /// The latest line said at the current move.
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
          decoration: BoxDecoration(
            color: current
                ? accent.withValues(alpha: 0.16)
                : AppColors.surface.withValues(alpha: 0.6),
            border: Border(
              left: BorderSide(
                color: reached ? accent : AppColors.border,
                width: 3,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (portrait case final p?) ...[
                Opacity(opacity: reached ? 1 : 0.5, child: p),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  name == null ? line.text : '$name: ${line.text}',
                  style: (reached ? _bodyOf(context) : _dimOf(context))
                      .copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoveChip extends StatelessWidget {
  const _MoveChip({
    super.key,
    required this.san,
    required this.grade,
    required this.selected,
    required this.onTap,
  });

  final String san;
  final MoveGrade? grade;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = grade;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          color: selected ? AppColors.accent : Colors.transparent,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Notation.san(san),
                style: AppType.mono(
                  color: selected ? PixelPalette.ink : AppColors.textPrimary,
                ),
              ),
              if (g != null && g != MoveGrade.book) ...[
                const SizedBox(width: 2),
                GradeCoin(g, size: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One side of the replayed game: a piece swatch, the name, the time that
/// side's last move took, and its clock at the shown move.
class _PlayerStrip extends StatelessWidget {
  const _PlayerStrip({
    super.key,
    required this.name,
    required this.white,
    required this.toMove,
    required this.mine,
    this.clock,
    this.spent,
  });

  final String name;
  final bool white;
  final bool toMove;
  final bool mine;
  final String? clock;
  final String? spent;

  @override
  Widget build(BuildContext context) {
    final accent = mine ? AppColors.accent : PixelPalette.cyan;
    final secs = clock == null ? null : clockSeconds(clock!);
    final low = secs != null && secs < 10;
    return PxBox(
      fill: toMove ? AppColors.surfaceElevated : AppColors.surface,
      edge: toMove ? accent : AppColors.border,
      shadowDepth: 0,
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: white ? PixelPalette.white : PixelPalette.ink,
              border: Border.all(color: AppColors.border, width: 2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mine ? tr('{name} (you)', {'name': name}) : name,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: AppType.bodyPrimary(
                size: AppType.minBody,
                weight: FontWeight.w700,
                color: toMove ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          if (spent != null) ...[
            Text(spent!, style: AppType.label()),
            const SizedBox(width: 8),
          ],
          if (clock != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              color: toMove
                  ? (low ? PixelPalette.white : accent)
                  : PixelPalette.ink,
              child: Text(
                formatChessClock(clock!),
                style: AppType.display(
                  size: 15,
                  height: 1,
                  color: low
                      ? PixelPalette.red
                      : (toMove ? PixelPalette.ink : AppColors.textSecondary),
                ),
              ),
            )
          else
            const SizedBox(height: 25),
        ],
      ),
    );
  }
}

TextStyle _bodyOf(BuildContext context) => AppType.bodyPrimary(
  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
  height: 1.25,
);
TextStyle _dimOf(BuildContext context) => AppType.bodySecondary(
  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
  height: 1.25,
);

/// Phone playback: Game and Library stay one tap apart, so the list is
/// not buried under the board.
class _NarrowPlayback extends StatefulWidget {
  const _NarrowPlayback({required this.viewer, required this.library});

  final Widget viewer;
  final Widget library;

  @override
  State<_NarrowPlayback> createState() => _NarrowPlaybackState();
}

class _NarrowPlaybackState extends State<_NarrowPlayback> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PxTabs(
          labels: [tr('Game'), tr('Library')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _tab == 0
              ? ListView(children: [widget.viewer])
              : widget.library,
        ),
      ],
    );
  }
}
