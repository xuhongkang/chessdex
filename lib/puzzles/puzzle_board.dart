import 'package:chess/chess.dart' as ch;
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/board_painters.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';

/// A small interactive board for puzzles: tap or drag a piece to move it.
/// The parent owns the position and decides what a move means.
class PuzzleBoard extends StatefulWidget {
  const PuzzleBoard({
    super.key,
    required this.fen,
    required this.whiteBottom,
    required this.onMove,
    this.lastMove,
    this.hint,
    this.flash,
    this.enabled = true,
  });

  final String fen;
  final bool whiteBottom;
  final String? lastMove;

  /// A square to point at (the piece a hint says to move).
  final String? hint;

  /// A square to tint red (a wrong move's destination); drawn like check.
  final String? flash;
  final bool enabled;

  /// From and to squares; the parent adds a promotion piece if needed.
  final void Function(String from, String to) onMove;

  @override
  State<PuzzleBoard> createState() => _PuzzleBoardState();
}

final _squares = [
  for (var f = 0; f < 8; f++)
    for (var r = 1; r <= 8; r++) '${String.fromCharCode(97 + f)}$r',
];

class _PuzzleBoardState extends State<PuzzleBoard> {
  String? _selected;
  Set<String> _targets = const {};
  String? _dragFrom;
  Offset? _dragAt;

  late ch.Chess _board = ch.Chess.fromFEN(widget.fen);

  @override
  void didUpdateWidget(covariant PuzzleBoard old) {
    super.didUpdateWidget(old);
    if (old.fen != widget.fen) {
      _board = ch.Chess.fromFEN(widget.fen);
      _selected = null;
      _targets = const {};
    }
  }

  bool _own(String sq) {
    final p = _board.get(sq);
    return p != null && p.color == _board.turn;
  }

  Set<String> _movesFrom(String sq) => {
    for (final m in _board.generate_moves({'square': sq})) m.toAlgebraic,
  };

  void _select(String? sq) => setState(() {
    _selected = sq;
    _targets = sq == null ? const {} : _movesFrom(sq);
  });

  void _tap(String sq) {
    if (!widget.enabled) return;
    final from = _selected;
    if (from != null && _targets.contains(sq)) {
      _select(null);
      widget.onMove(from, sq);
    } else if (_own(sq) && sq != from) {
      _select(sq);
    } else {
      _select(null);
    }
  }

  String? _kingInCheck() {
    if (!_board.in_check) return null;
    for (final sq in _squares) {
      final p = _board.get(sq);
      if (p != null && p.type == ch.PieceType.KING && p.color == _board.turn) {
        return sq;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.lastMove;
    final moved = last == null || last.length < 4
        ? const <String>{}
        : {last.substring(0, 2), last.substring(2, 4)};
    return AspectRatio(
      aspectRatio: 1,
      child: PxBox(
        fill: PixelPalette.ink,
        padding: const EdgeInsets.all(Px.border * 2),
        child: LayoutBuilder(
          builder: (context, c) {
            final sq = (c.maxWidth / 8).floorToDouble();
            if (sq <= 0) return const SizedBox.shrink();
            final geo = BoardGeometry(
              side: sq * 8,
              whiteBottom: widget.whiteBottom,
            );
            final occupied = {
              for (final s in _squares)
                if (_board.get(s) != null) s,
            };
            return Center(
              child: SizedBox.square(
                dimension: geo.side,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    final at = geo.hit(d.localPosition);
                    if (at != null) _tap(at);
                  },
                  onPanStart: (d) {
                    final at = geo.hit(d.localPosition);
                    if (!widget.enabled || at == null || !_own(at)) return;
                    _select(at);
                    setState(() {
                      _dragFrom = at;
                      _dragAt = d.localPosition;
                    });
                  },
                  onPanUpdate: (d) {
                    if (_dragFrom != null) {
                      setState(() => _dragAt = d.localPosition);
                    }
                  },
                  onPanEnd: (_) {
                    final from = _dragFrom;
                    final to = _dragAt == null ? null : geo.hit(_dragAt!);
                    setState(() {
                      _dragFrom = null;
                      _dragAt = null;
                    });
                    if (from != null && to != null && _targets.contains(to)) {
                      _select(null);
                      widget.onMove(from, to);
                    }
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: SquaresPainter(
                            geo: geo,
                            marks: BoardMarks(
                              lastMove: moved,
                              selected: _selected,
                              legal: _targets,
                              occupied: occupied,
                              highlights: <String>{?widget.hint},
                              check: widget.flash ?? _kingInCheck(),
                            ),
                          ),
                        ),
                      ),
                      for (final s in occupied)
                        if (s != _dragFrom) _piece(geo, s, slideFrom(s)),
                      if (_dragFrom case final from? when _dragAt != null)
                        Positioned(
                          left: _dragAt!.dx - geo.square * 0.6,
                          top: _dragAt!.dy - geo.square * 0.6,
                          width: geo.square * 1.2,
                          height: geo.square * 1.2,
                          child: IgnorePointer(
                            child: PxSprite(
                              _sprite(from),
                              size: geo.square * 1.1,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Where the piece now on [square] came from, if it just moved there.
  String? slideFrom(String square) {
    final last = widget.lastMove;
    if (last == null || last.length < 4) return null;
    return last.substring(2, 4) == square ? last.substring(0, 2) : null;
  }

  String _sprite(String square) {
    final p = _board.get(square)!;
    return '${p.color == ch.Color.WHITE ? 'w' : 'b'}${p.type.name.toUpperCase()}';
  }

  Widget _piece(BoardGeometry geo, String square, String? from) {
    final to = geo.rectOf(square).topLeft;
    final start = from == null ? to : geo.rectOf(from).topLeft;
    return TweenAnimationBuilder<Offset>(
      key: ValueKey('piece-$square-${widget.lastMove}'),
      tween: Tween(begin: start, end: to),
      duration: from == null
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, at, child) => Positioned(
        left: at.dx,
        top: at.dy,
        width: geo.square,
        height: geo.square,
        child: child!,
      ),
      child: IgnorePointer(
        child: Center(child: PxSprite(_sprite(square), size: geo.square * 0.9)),
      ),
    );
  }
}
