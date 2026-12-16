import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;

import 'package:flutter/gestures.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/board/board_painters.dart';
import 'package:chessdex/board/objective_marks.dart';
import 'package:chessdex/board/piece_tracker.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/move_marks.dart';

/// Layered pixel board:
/// 1. squares + marks (one painter)
/// 2. pieces (sprites that slide between squares)
/// 3. arrows, then the pieces they start from again so each arrow tucks
///    under its piece
/// 4. transient FX (captures, check, promotion, game end)
///
/// All input goes through one board-level hit test; the interaction
/// contract with [GameSession] is unchanged (tap, drag, right-click
/// highlight, right-drag arrows, long-press highlight).
class ChessBoardView extends StatefulWidget {
  const ChessBoardView({super.key, required this.session});

  final GameSession session;

  @override
  State<ChessBoardView> createState() => _ChessBoardViewState();
}

class _ChessBoardViewState extends State<ChessBoardView>
    with TickerProviderStateMixin {
  static const double _dragSlop = 4;

  final PieceTracker _tracker = PieceTracker();
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: AppMotion.pieceSlide(1),
    value: 1,
  );

  /// A move just dropped by hand (from, to): that piece is already where it
  /// goes, so it lands without sliding.
  (String, String)? _drop;

  /// Pieces taken this move, still drawn until the capturer lands on them.
  List<({String square, String key})> _ghosts = const [];

  late final Ticker _fxTicker = createTicker(_onFxTick);
  final ValueNotifier<Duration> _fxClock = ValueNotifier(Duration.zero);
  Duration _fxElapsed = Duration.zero;
  List<BoardFx> _effects = const [];

  String? _placementKey;
  bool _wasDemo = false;
  int _moveCount = 0;
  String? _lastResult;
  bool _wasInCheck = false;

  /// Ply whose grade/tactic was last announced, and the one whose tactic
  /// banner is showing.
  int _insightPly = -1;
  int _bannerPly = -1;

  // Pointer state.
  int? _pressPointer;
  Offset? _pressPos;
  String? _pressSquare;
  String? _dragFrom;
  Offset? _dragPos;
  Set<String> _dragLegal = const {};
  bool _suppressTap = false;
  int? _arrowPointer;
  String? _arrowHover;
  String? _hoverSquare;

  GameSession get _session => widget.session;

  bool get _demo => _session.keywordEffect?.mode == KeywordBoardMode.demo;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSession);
    AppSettings.instance.addListener(_onSettings);
    _sync(animate: false);
    _lastResult = _session.gameResult;
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ChessBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
      _placementKey = null;
      _sync(animate: false);
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    AppSettings.instance.removeListener(_onSettings);
    _slide.dispose();
    _fxTicker.dispose();
    _fxClock.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- state

  ch.Chess? _demoBoard;

  ch.Chess _view() {
    final effect = _session.keywordEffect;
    if (effect?.mode == KeywordBoardMode.demo && effect!.demoFen != null) {
      final cached = _demoBoard;
      if (cached != null &&
          cached.fen.split(' ').first == effect.demoFen!.split(' ').first) {
        return cached;
      }
      return _demoBoard = ch.Chess()..load(effect.demoFen!);
    }
    _demoBoard = null;
    return _session.chess;
  }

  void _onSession() {
    _sync(animate: true);
    if (mounted) setState(() {});
  }

  void _sync({required bool animate}) {
    final view = _view();
    final demo = _demo;
    final key = view.fen.split(' ').first;
    final moves = _session.uciMoves.length;
    final placementChanged = key != _placementKey;
    _landing = Duration.zero;

    if (placementChanged) {
      final incremental =
          animate &&
          !demo &&
          !_wasDemo &&
          _placementKey != null &&
          (moves - _moveCount).abs() <= 2 &&
          moves > 0;
      final diff = _tracker.sync(
        boardPlacement(view),
        hintUci: _session.uciMoves.isEmpty ? null : _session.uciMoves.last,
        animate: incremental,
      );
      _placementKey = key;
      final drop = _drop;
      _drop = null;
      if (incremental) {
        _land(diff, drop);
      } else {
        _ghosts = const [];
        _slide.value = 1;
      }
    }

    final inCheck = !demo && _session.chess.in_check;
    if (inCheck && (!_wasInCheck || placementChanged) && animate) {
      final king = _checkSquare();
      if (king != null) {
        _addFx(BoardFxKind.check, square: king, delay: _landing);
      }
    }
    _wasInCheck = inCheck;

    final result = _session.gameResult;
    if (animate && result != null && _lastResult == null) {
      _addFx(BoardFxKind.sweep, delay: _landing);
    }
    _lastResult = result;
    _wasDemo = demo;
    _moveCount = moves;

    final ply = moves - 1;
    final insight = _session.lastInsight;
    if (!animate || ply < _insightPly) {
      _insightPly = ply;
    } else if (!demo && insight != null && ply != _insightPly) {
      _insightPly = ply;
      _announce(insight, ply);
    }
  }

  /// When the move being shown lands (zero once it has).
  Duration _landing = Duration.zero;

  /// Starts the slide for the move just made and queues what happens when
  /// it lands: dust under the mover, the hit on a capture, a ring on
  /// castling's king and rook. A dragged piece is already on its square, so
  /// it lands at once; tapped and opponent moves glide from where they were.
  void _land(BoardDiff diff, (String, String)? drop) {
    if (drop != null) _tracker.settle(drop.$1, drop.$2);
    final sliders = [
      for (final p in _tracker.pieces)
        if (p.from != null) p,
    ];
    final animate = AppSettings.instance.animatePieces && sliders.isNotEmpty;
    var reach = 0;
    for (final p in sliders) {
      reach = math.max(reach, PieceTracker.distance(p.from!, p.square));
    }
    final time = animate ? AppMotion.pieceSlide(reach) : Duration.zero;
    _landing = time;
    if (animate) {
      _ghosts = diff.captured;
      _slide
        ..duration = time
        ..forward(from: 0);
    } else {
      _ghosts = const [];
      _slide.value = 1;
    }

    final landed = {
      for (final p in sliders) p.square: p.key,
      if (drop != null) drop.$2: ?_pieceOn(drop.$2),
    };
    for (final MapEntry(key: square, value: key) in landed.entries) {
      _addFx(
        BoardFxKind.land,
        square: square,
        color: PixelPalette.ink,
        strength: _weight(key),
        delay: time,
      );
    }
    for (final c in diff.captured) {
      _addFx(BoardFxKind.flash, square: c.square, delay: time);
      _addFx(
        BoardFxKind.poof,
        square: c.square,
        color: c.key.startsWith('w') ? PixelPalette.white : PixelPalette.steel,
        delay: time,
      );
    }
    final last = _session.uciMoves.lastOrNull ?? '';
    final castled =
        last.length >= 4 &&
        (_pieceOn(last.substring(2, 4))?.endsWith('K') ?? false) &&
        (last.codeUnitAt(0) - last.codeUnitAt(2)).abs() == 2;
    if (castled) {
      for (final square in landed.keys) {
        _addFx(
          BoardFxKind.ring,
          square: square,
          color: PixelPalette.coin,
          delay: time,
        );
      }
    }
    if (diff.promotedAt case final at?) {
      _addFx(BoardFxKind.sparkle, square: at, delay: time);
    }
  }

  String? _pieceOn(String square) {
    for (final p in _tracker.pieces) {
      if (p.square == square) return p.key;
    }
    return null;
  }

  /// How hard a piece lands: pawns tap, kings and queens thump.
  static double _weight(String key) => switch (key[1]) {
    'P' => 0.6,
    'N' || 'B' => 0.85,
    'R' => 1,
    _ => 1.15,
  };

  void _announce(MoveInsight insight, int ply) {
    if (!AppSettings.instance.moveGrades) return;
    final tactic = insight.tactics.isEmpty ? null : insight.tactics.first;
    if (tactic != null) {
      _bannerPly = ply;
      for (final t in tactic.targets) {
        if (t.isEmpty) continue;
        _addFx(
          BoardFxKind.target,
          square: t,
          color: tacticColor(tactic.kind),
          delay: _landing,
        );
      }
    }
    switch (insight.grade) {
      case MoveGrade.brilliant:
        FeedbackSystem.instance.emit(FeedbackIntent.gradeBrilliant);
      case MoveGrade.blunder:
        FeedbackSystem.instance.emit(FeedbackIntent.gradeBlunder);
      default:
        if (tactic != null && tactic.kind != TacticKind.checkmate) {
          FeedbackSystem.instance.emit(FeedbackIntent.tactic);
        }
    }
  }

  String? _checkSquare() {
    if (!_session.chess.in_check) return null;
    final side = _session.chess.turn == ch.Color.WHITE ? 'w' : 'b';
    for (final p in _tracker.pieces) {
      if (p.key == '${side}K') return p.square;
    }
    return null;
  }

  /// Queues an effect [delay] from now (the ticker only runs while one is
  /// alive, so a fresh start counts from zero).
  void _addFx(
    BoardFxKind kind, {
    String? square,
    Color color = PixelPalette.white,
    double strength = 1,
    Duration delay = Duration.zero,
  }) {
    if (!AppSettings.instance.boardEffects) return;
    if (!_fxTicker.isActive) {
      _fxElapsed = Duration.zero;
      _effects = const [];
    }
    _effects = [
      ..._effects.where((e) => e.alive(_fxElapsed)),
      BoardFx(
        kind,
        _fxElapsed + delay,
        square: square,
        color: color,
        strength: strength,
      ),
    ];
    if (!_fxTicker.isActive) _fxTicker.start();
  }

  void _onFxTick(Duration elapsed) {
    _fxElapsed = elapsed;
    _fxClock.value = elapsed;
    if (_effects.every((e) => !e.alive(elapsed))) {
      _fxTicker.stop();
      _effects = const [];
      if (mounted) setState(() {});
    }
  }

  // ---------------------------------------------------------------- input

  bool _ownPiece(String sq) {
    final p = _session.chess.get(sq);
    if (p == null) return false;
    final mine = _session.orientationWhite ? ch.Color.WHITE : ch.Color.BLACK;
    return p.color == mine;
  }

  bool get _canDrag =>
      !_demo && (_session.isPlayerToMove || _session.canPremove);

  Set<String> _legalFrom(String sq) => _session.targetsFrom(sq);

  void _onDown(PointerDownEvent e, BoardGeometry geo) {
    if (_demo) return;
    final sq = geo.hit(e.localPosition);
    if (sq == null) return;
    if (e.buttons == kSecondaryMouseButton) {
      _arrowPointer = e.pointer;
      _arrowHover = sq;
      _session.beginArrow(sq);
      setState(() {});
      return;
    }
    _suppressTap = false;
    _pressPointer = e.pointer;
    _pressPos = e.localPosition;
    _pressSquare = sq;
  }

  void _onMove(PointerMoveEvent e, BoardGeometry geo) {
    if (e.pointer == _arrowPointer) {
      final sq = geo.hit(e.localPosition);
      if (sq != _arrowHover) setState(() => _arrowHover = sq);
      return;
    }
    if (e.pointer != _pressPointer) return;
    if (_dragFrom == null) {
      final from = _pressSquare;
      if (from == null ||
          (e.localPosition - _pressPos!).distance < _dragSlop ||
          !_canDrag ||
          !_ownPiece(from)) {
        return;
      }
      _dragFrom = from;
      _dragLegal = _legalFrom(from);
      _suppressTap = true;
      if (_session.selectedSquare != from) {
        FeedbackSystem.instance.emit(FeedbackIntent.pieceLift);
      }
    }
    setState(() => _dragPos = e.localPosition);
  }

  void _onUp(PointerUpEvent e, BoardGeometry geo) {
    if (e.pointer == _arrowPointer) {
      final sq = geo.hit(e.localPosition);
      final start = _session.arrowStart;
      if (sq != null && start != null && sq != start) {
        _session.endArrow(sq);
      } else {
        // Same-square right click is a highlight toggle (onSecondaryTapUp).
        _session.arrowStart = null;
      }
      setState(() {
        _arrowPointer = null;
        _arrowHover = null;
      });
      return;
    }
    if (e.pointer != _pressPointer) return;
    final from = _dragFrom;
    if (from != null) {
      final to = geo.hit(e.localPosition);
      if (to != null && to != from) {
        if (!_dragLegal.contains(to)) {
          FeedbackSystem.instance.emit(FeedbackIntent.illegal);
        } else if (_session.isPlayerToMove) {
          _drop = (from, to);
        }
        _session.onDragDrop(from, to);
        _drop = null;
      }
    }
    _clearPress();
  }

  void _clearPress() {
    setState(() {
      _pressPointer = null;
      _pressPos = null;
      _pressSquare = null;
      _dragFrom = null;
      _dragPos = null;
      _dragLegal = const {};
    });
  }

  void _onTapUp(TapUpDetails d, BoardGeometry geo) {
    if (_suppressTap) {
      _suppressTap = false;
      return;
    }
    if (_demo) return;
    final sq = geo.hit(d.localPosition);
    if (sq == null) return;
    final held = _session.selectedSquare;
    _session.onSquareTap(sq);
    final picked = _session.selectedSquare;
    if (picked != null && picked != held) {
      FeedbackSystem.instance.emit(FeedbackIntent.pieceLift);
    }
  }

  void _onLongPress(LongPressStartDetails d, BoardGeometry geo) {
    if (_demo || _dragFrom != null) return;
    final sq = geo.hit(d.localPosition);
    if (sq != null) _session.toggleHighlight(sq);
  }

  void _onSecondaryTapUp(TapUpDetails d, BoardGeometry geo) {
    if (_demo) return;
    final sq = geo.hit(d.localPosition);
    if (sq != null) _session.toggleHighlight(sq);
  }

  void _onHover(PointerHoverEvent e, BoardGeometry geo) {
    final sq = geo.hit(e.localPosition);
    if (sq != _hoverSquare) setState(() => _hoverSquare = sq);
    _focusMarks(sq);
  }

  /// Lights up the objectives behind a marked square in the panel; the
  /// board itself shows nothing extra.
  void _focusMarks(String? sq) {
    if (_demo) return;
    final on = AppSettings.instance.objectiveMarks && _dragFrom == null;
    _session.objectives.focusSquare(on ? sq : null);
  }

  // ---------------------------------------------------------------- build

  BoardMarks _marks(String? dragOver) {
    final s = _session;
    final demo = _demo;
    final effect = s.keywordEffect;
    final keyword = effect?.mode == KeywordBoardMode.highlight
        ? effect!.highlightSquares.toSet()
        : const <String>{};
    if (demo) return BoardMarks(keyword: keyword);
    final last = s.uciMoves.isEmpty ? null : s.uciMoves.last;
    final pre = s.premove;
    return BoardMarks(
      premove: pre == null ? const {} : {pre.from, pre.to},
      lastMove: last == null || last.length < 4
          ? const {}
          : {last.substring(0, 2), last.substring(2, 4)},
      selected: _dragFrom ?? s.selectedSquare,
      legal: !AppSettings.instance.showLegalMoves
          ? const {}
          : _dragFrom != null
          ? _dragLegal
          : s.legalTargets,
      occupied: {for (final p in _tracker.pieces) p.square},
      highlights: s.highlights,
      keyword: keyword,
      objective: AppSettings.instance.objectiveMarks
          ? s.objectives.markLayout
          : MarkLayout.empty,
      check: _checkSquare(),
      dragOver: dragOver,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide.floorToDouble();
          final geo = BoardGeometry(
            side: side,
            whiteBottom: _session.orientationWhite,
          );
          final effectiveMarks = _marks(
            _dragPos == null ? null : geo.hit(_dragPos!),
          );
          final arrowStart = _session.arrowStart;
          final preview =
              arrowStart != null &&
                  _arrowHover != null &&
                  _arrowHover != arrowStart
              ? BoardArrow(from: arrowStart, to: _arrowHover!)
              : null;
          final arrows = _arrows();
          final hoverOwn =
              _hoverSquare != null && _canDrag && _ownPiece(_hoverSquare!);

          return MouseRegion(
            cursor: _dragFrom != null
                ? SystemMouseCursors.none
                : (hoverOwn
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic),
            onHover: (e) => _onHover(e, geo),
            onExit: (_) {
              setState(() => _hoverSquare = null);
              _focusMarks(null);
            },
            child: Listener(
              onPointerDown: (e) => _onDown(e, geo),
              onPointerMove: (e) => _onMove(e, geo),
              onPointerUp: (e) => _onUp(e, geo),
              onPointerCancel: (_) => _clearPress(),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _onTapUp(d, geo),
                onLongPressStart: (d) => _onLongPress(d, geo),
                onSecondaryTapUp: (d) => _onSecondaryTapUp(d, geo),
                child: SizedBox.square(
                  dimension: side,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: SquaresPainter(
                              geo: geo,
                              marks: effectiveMarks,
                              coordinates: AppSettings.instance.showCoordinates,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: RepaintBoundary(child: _pieceLayer(geo)),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: ArrowPainter(
                                geo: geo,
                                arrows: arrows,
                                preview: preview,
                                occupied: occupiedSquares(_view()),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: _pieceLayer(
                              geo,
                              only: {
                                for (final a in arrows) a.from,
                                ?preview?.from,
                              },
                            ),
                          ),
                        ),
                      ),
                      if (_effects.isNotEmpty)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: FxPainter(
                                  geo: geo,
                                  effects: _effects,
                                  clock: _fxClock,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!_demo && AppSettings.instance.moveGrades) ...[
                        ?_gradeCoin(geo),
                        ?_tacticBanner(geo),
                      ],
                      if (_dragFrom != null && _dragPos != null)
                        _dragSprite(geo),
                      if (_demo && _session.keywordEffect?.demoCaption != null)
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 8,
                          child: IgnorePointer(
                            child: PxBox(
                              fill: PixelPalette.ink.withValues(alpha: 0.92),
                              edge: AppColors.accentGreen,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Text(
                                _session.keywordEffect!.demoCaption!,
                                textAlign: TextAlign.center,
                                style: AppType.bodyPrimary(
                                  size: AppType.minBody,
                                  color: AppColors.accentGreen,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The grade coin hangs off the top-right corner of the destination.
  Widget? _gradeCoin(BoardGeometry geo) {
    final insight = _session.lastInsight;
    final grade = insight?.grade;
    if (insight == null || grade == null) return null;
    final rect = geo.rectOf(insight.to);
    final size = ((geo.square * 0.42) / 16).round().clamp(1, 4) * 16.0;
    final left = (rect.right - size * 0.7).clamp(0.0, geo.side - size);
    final top = (rect.top - size * 0.3).clamp(0.0, geo.side - size);
    final ply = _session.uciMoves.length - 1;
    return Positioned(
      key: const ValueKey('grade-coin'),
      left: left,
      top: top,
      width: size,
      height: size,
      child:
          GradeCoin(
                grade,
                size: size,
                note: insight.note,
                unsure: insight.unsure,
              )
              .animate(key: ValueKey('grade-$ply-${grade.name}'))
              .scale(
                begin: const Offset(0.2, 0.2),
                duration: AppMotion.normal,
                curve: Curves.easeOutBack,
              ),
    );
  }

  /// "FORK!" over the piece that did it; pops, holds, then fades.
  /// Player arrows, then hover/preview arrows, then the tactic just played.
  List<BoardArrow> _arrows() {
    final effect = _session.keywordEffect;
    final shown = effect?.mode == KeywordBoardMode.highlight || _demo
        ? effect!.arrows
        : const <BoardArrow>[];
    if (_demo) return shown;
    return [..._session.arrows, ...shown, ..._tacticArrows()];
  }

  List<BoardArrow> _tacticArrows() {
    if (!AppSettings.instance.moveGrades) return const [];
    final ply = _session.uciMoves.length - 1;
    final insight = _session.lastInsight;
    if (insight == null || ply != _bannerPly || insight.tactics.isEmpty) {
      return const [];
    }
    final tactic = insight.tactics.first;
    final color = tacticColor(tactic.kind);
    return [
      for (final t in tactic.targets)
        if (t.isNotEmpty && t != tactic.from)
          BoardArrow(from: tactic.from, to: t, color: color),
    ];
  }

  Widget? _tacticBanner(BoardGeometry geo) {
    final ply = _session.uciMoves.length - 1;
    final insight = _session.lastInsight;
    if (insight == null || ply != _bannerPly || insight.tactics.isEmpty) {
      return null;
    }
    final tactic = insight.tactics.first;
    final rect = geo.rectOf(tactic.from);
    const width = 220.0;
    const height = 36.0;
    final left = (rect.center.dx - width / 2).clamp(0.0, geo.side - width);
    final top = rect.top >= height + 4
        ? rect.top - height - 4
        : rect.bottom + 4;
    final color = tacticColor(tactic.kind);
    return Positioned(
      key: const ValueKey('tactic-banner'),
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Center(
          child:
              PxBox(
                    fill: PixelPalette.ink,
                    edge: color,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    child: Text(
                      tactic.kind.callout,
                      style: AppType.display(size: 16, color: color),
                    ),
                  )
                  .animate(key: ValueKey('tactic-$ply'))
                  .scale(
                    begin: const Offset(0.3, 0.3),
                    duration: AppMotion.normal,
                    curve: Curves.easeOutBack,
                  )
                  .then(delay: const Duration(milliseconds: 1400))
                  .fadeOut(duration: const Duration(milliseconds: 320)),
        ),
      ),
    );
  }

  /// All pieces, or with [only] just the pieces on those squares (drawn
  /// again over the arrows so each arrow starts under its piece).
  Widget _pieceLayer(BoardGeometry geo, {Set<String>? only}) {
    if (only != null && only.isEmpty) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, _) {
        final t = AppMotion.slide.transform(_slide.value);
        final size = _pieceSize(geo);
        return Stack(
          children: [
            if (only == null && _slide.value < 1)
              for (final g in _ghosts)
                _at(geo, geo.rectOf(g.square), g.key, size, key: g.square),
            for (final p in _tracker.pieces)
              if (p.square != _dragFrom &&
                  (only == null || only.contains(p.square)))
                _positioned(geo, p, t, size),
          ],
        );
      },
    );
  }

  Widget _positioned(BoardGeometry geo, TrackedPiece p, double t, double size) {
    final to = geo.rectOf(p.square);
    final from = p.from == null ? to : geo.rectOf(p.from!);
    var r = Rect.lerp(from, to, t)!;
    // Knights jump: a low arc instead of a slide.
    if (p.from != null && p.key.endsWith('N') && t < 1) {
      r = r.shift(Offset(0, -math.sin(math.pi * t) * geo.square * 0.28));
    }
    return _at(geo, r, p.key, size, key: p.id);
  }

  Widget _at(
    BoardGeometry geo,
    Rect r,
    String sprite,
    double size, {
    required Object key,
  }) {
    final px = geo.px;
    final inset = ((r.width - size) / 2).roundToDouble();
    return Positioned(
      key: ValueKey(key),
      left: (r.left / px).round() * px + inset,
      top: (r.top / px).round() * px + inset,
      width: size,
      height: size,
      child: PxSprite(sprite, size: size),
    );
  }

  /// Sprites sit at ~90% of the square so pieces have breathing room.
  static double _pieceSize(BoardGeometry geo) =>
      (geo.square * _pieceScale).roundToDouble();
  static const double _pieceScale = 0.9;

  Widget _dragSprite(BoardGeometry geo) {
    final key = _tracker.pieces
        .firstWhere(
          (p) => p.square == _dragFrom,
          orElse: () => TrackedPiece(id: -1, key: '', square: ''),
        )
        .key;
    if (key.isEmpty) return const SizedBox.shrink();
    final size = (geo.square * 1.05).roundToDouble();
    final lift = geo.px * 3;
    final c = _dragPos!;
    return Positioned(
      left: c.dx - size / 2,
      top: c.dy - size / 2 - lift,
      width: size,
      height: size + lift * 2,
      child: IgnorePointer(
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: lift * 2,
              child: PxSprite(
                key,
                size: size,
                tint: PixelPalette.ink.withValues(alpha: 0.35),
              ),
            ),
            Positioned(left: 0, top: 0, child: PxSprite(key, size: size)),
          ],
        ),
      ),
    );
  }
}
