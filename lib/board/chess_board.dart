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
/// 3. arrows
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
    duration: AppMotion.pieceSlide,
    value: 1,
  );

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
      if (incremental && diff.moved) {
        if (AppSettings.instance.animatePieces) {
          _slide.forward(from: 0);
        } else {
          _slide.value = 1;
        }
      }
      if (incremental) {
        for (final c in diff.captured) {
          _addFx(
            BoardFx(
              BoardFxKind.poof,
              _fxElapsed,
              square: c.square,
              color: c.key.startsWith('w')
                  ? PixelPalette.white
                  : PixelPalette.steel,
            ),
          );
        }
        if (diff.promotedAt != null) {
          _addFx(
            BoardFx(BoardFxKind.sparkle, _fxElapsed, square: diff.promotedAt),
          );
        }
      }
    }

    final inCheck = !demo && _session.chess.in_check;
    if (inCheck && (!_wasInCheck || placementChanged) && animate) {
      final king = _checkSquare();
      if (king != null) {
        _addFx(BoardFx(BoardFxKind.check, _fxElapsed, square: king));
      }
    }
    _wasInCheck = inCheck;

    final result = _session.gameResult;
    if (animate && result != null && _lastResult == null) {
      _addFx(BoardFx(BoardFxKind.sweep, _fxElapsed));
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

  void _announce(MoveInsight insight, int ply) {
    if (!AppSettings.instance.moveGrades) return;
    final tactic = insight.tactics.isEmpty ? null : insight.tactics.first;
    if (tactic != null) {
      _bannerPly = ply;
      for (final t in tactic.targets) {
        if (t.isEmpty) continue;
        _addFx(
          BoardFx(
            BoardFxKind.target,
            _fxElapsed,
            square: t,
            color: tacticColor(tactic.kind),
          ),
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

  void _addFx(BoardFx fx) {
    if (!AppSettings.instance.boardEffects) return;
    _effects = [..._effects.where((e) => e.alive(_fxElapsed)), fx];
    if (!_fxTicker.isActive) {
      _fxElapsed = Duration.zero;
      _effects = [
        for (final e in _effects)
          BoardFx(e.kind, Duration.zero, square: e.square, color: e.color),
      ];
      _fxTicker.start();
    }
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
        }
        _session.onDragDrop(from, to);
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
    if (sq != null) _session.onSquareTap(sq);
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
                                arrows: _arrows(),
                                preview: preview,
                                occupied: occupiedSquares(_view()),
                              ),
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
                      '${tactic.kind.label}!',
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

  Widget _pieceLayer(BoardGeometry geo) {
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, _) {
        final t = AppMotion.slide.transform(_slide.value);
        return Stack(
          children: [
            for (final p in _tracker.pieces)
              if (p.square != _dragFrom) _positioned(geo, p, t),
          ],
        );
      },
    );
  }

  Widget _positioned(BoardGeometry geo, TrackedPiece p, double t) {
    final to = geo.rectOf(p.square);
    final from = p.from == null ? to : geo.rectOf(p.from!);
    final r = Rect.lerp(from, to, t)!;
    final px = geo.px;
    final size = _pieceSize(geo);
    final inset = ((to.width - size) / 2).roundToDouble();
    return Positioned(
      key: ValueKey(p.id),
      left: (r.left / px).round() * px + inset,
      top: (r.top / px).round() * px + inset,
      width: size,
      height: size,
      child: PxSprite(p.key, size: size),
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
