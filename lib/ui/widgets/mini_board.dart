import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/board_painters.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/move_marks.dart';

/// Read-only board for browsing positions (database, previews).
///
/// Squares are whole pixels and painted without anti-aliasing: fractional
/// squares let the frame bleed through as hairlines between them, most
/// visibly when the board lands on a half-pixel row of a wrapped grid.
class MiniBoard extends StatelessWidget {
  const MiniBoard({
    super.key,
    required this.fen,
    this.highlights = const {},
    this.arrows = const [],
    this.lastMove,
    this.flipped = false,
    this.grade,
    this.tactic,
  });

  final String fen;
  final Set<String> highlights;
  final List<BoardArrow> arrows;

  /// UCI of the move that led here (tinted like the live board).
  final String? lastMove;
  final bool flipped;

  /// The [lastMove]'s grade, shown as a coin on its destination like live.
  final MoveGrade? grade;

  /// The tactic [lastMove] landed, shown as a "FORK!" label over it.
  final TacticKind? tactic;

  @override
  Widget build(BuildContext context) {
    final board = ch.Chess();
    if (!board.load(fen)) board.reset();
    final moved = lastMove == null || lastMove!.length < 4
        ? const <String>{}
        : {lastMove!.substring(0, 2), lastMove!.substring(2, 4)};
    return AspectRatio(
      aspectRatio: 1,
      child: PxBox(
        fill: PixelPalette.ink,
        padding: const EdgeInsets.all(Px.border * 2),
        child: LayoutBuilder(
          builder: (context, c) {
            final sq = (c.maxWidth / 8).floorToDouble();
            if (sq <= 0) return const SizedBox.shrink();
            final side = sq * 8;
            return Center(
              child: SizedBox.square(
                dimension: side,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _SquaresPainter(
                          square: sq,
                          flipped: flipped,
                          moved: moved,
                          highlights: highlights,
                        ),
                      ),
                    ),
                    for (var row = 0; row < 8; row++)
                      for (var col = 0; col < 8; col++)
                        ?_piece(board, row, col, sq),
                    if (arrows.isNotEmpty)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: ArrowPainter(
                              geo: BoardGeometry(
                                side: side,
                                whiteBottom: !flipped,
                              ),
                              arrows: arrows,
                              occupied: occupiedSquares(board),
                            ),
                          ),
                        ),
                      ),
                    ?_gradeCoin(sq),
                    ?_tacticLabel(sq),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _name(int row, int col) {
    final file = flipped ? 7 - col : col;
    final rank = flipped ? row + 1 : 8 - row;
    return '${String.fromCharCode(97 + file)}$rank';
  }

  /// Top-left of [square] in board pixels.
  Offset? _origin(String? square, double sq) {
    if (square == null || square.length < 2) return null;
    final file = square.codeUnitAt(0) - 97;
    final rank = int.tryParse(square[1]);
    if (file < 0 || file > 7 || rank == null) return null;
    final col = flipped ? 7 - file : file;
    final row = flipped ? rank - 1 : 8 - rank;
    return Offset(col * sq, row * sq);
  }

  String? get _to => lastMove == null || lastMove!.length < 4
      ? null
      : lastMove!.substring(2, 4);

  /// The coin hangs off the top-right corner of the destination, as live.
  Widget? _gradeCoin(double sq) {
    final g = grade;
    final at = _origin(_to, sq);
    if (g == null || g == MoveGrade.book || at == null) return null;
    final size = ((sq * 0.45) / 16).round().clamp(1, 3) * 16.0;
    final side = sq * 8;
    return Positioned(
      key: const ValueKey('mini-grade-coin'),
      left: (at.dx + sq - size * 0.7).clamp(0.0, side - size),
      top: (at.dy - size * 0.3).clamp(0.0, side - size),
      width: size,
      height: size,
      child: GradeCoin(g, size: size),
    );
  }

  Widget? _tacticLabel(double sq) {
    final t = tactic;
    final at = _origin(_to, sq);
    if (t == null || at == null) return null;
    final side = sq * 8;
    final width = (sq * 3).clamp(96.0, side);
    final height = (sq * 0.6).clamp(22.0, 36.0);
    final color = tacticColor(t);
    final above = at.dy >= height + 2;
    return Positioned(
      key: const ValueKey('mini-tactic'),
      left: (at.dx + sq / 2 - width / 2).clamp(0.0, side - width),
      top: above ? at.dy - height - 2 : at.dy + sq + 2,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Center(
          child: PxBox(
            fill: PixelPalette.ink,
            edge: color,
            shadowDepth: 0,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: Text(
              '${t.label}!',
              maxLines: 1,
              style: AppType.display(size: height * 0.42, color: color),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _piece(ch.Chess board, int row, int col, double sq) {
    final p = board.get(_name(row, col));
    if (p == null) return null;
    final sprite =
        '${p.color == ch.Color.WHITE ? 'w' : 'b'}${p.type.name.toUpperCase()}';
    return Positioned(
      left: col * sq,
      top: row * sq,
      width: sq,
      height: sq,
      child: Center(child: PxSprite(sprite, size: sq * 0.9)),
    );
  }
}

class _SquaresPainter extends CustomPainter {
  const _SquaresPainter({
    required this.square,
    required this.flipped,
    required this.moved,
    required this.highlights,
  });

  final double square;
  final bool flipped;
  final Set<String> moved;
  final Set<String> highlights;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        final file = flipped ? 7 - col : col;
        final rank = flipped ? row + 1 : 8 - row;
        final name = '${String.fromCharCode(97 + file)}$rank';
        var bg = (file + rank) % 2 == 0
            ? AppColors.boardLight
            : AppColors.boardDark;
        if (moved.contains(name)) {
          bg = Color.alphaBlend(AppColors.boardLastMove, bg);
        }
        if (highlights.contains(name)) {
          bg = Color.alphaBlend(AppColors.boardKeyword, bg);
        }
        canvas.drawRect(
          Rect.fromLTWH(col * square, row * square, square, square),
          paint..color = bg,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SquaresPainter old) =>
      old.square != square ||
      old.flipped != flipped ||
      !setEquals(old.moved, moved) ||
      !setEquals(old.highlights, highlights);
}
