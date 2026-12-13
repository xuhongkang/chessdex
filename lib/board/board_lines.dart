import 'dart:ui' show Color;

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/board_arrow.dart';

/// Arrows derived from a position: who hits what, what is aimed where.
/// Everything here is pseudo-legal and cheap; it illustrates, never judges.

int _file(String sq) => sq.codeUnitAt(0) - 97;
int _rank(String sq) => sq.codeUnitAt(1) - 49;
String _sq(int f, int r) => '${String.fromCharCode(97 + f)}${r + 1}';

/// [chess] with [side] to move (en passant cleared), for move generation.
ch.Chess _asSide(ch.Chess chess, ch.Color side) {
  final parts = chess.fen.split(' ');
  parts[1] = side == ch.Color.WHITE ? 'w' : 'b';
  parts[3] = '-';
  return ch.Chess()..load(parts.join(' '), check_validity: false);
}

Iterable<(String from, String to, ch.PieceType piece)> _reach(
  ch.Chess chess,
  ch.Color side,
) sync* {
  final board = _asSide(chess, side);
  for (final m in board.generate_moves({'legal': false})) {
    yield (m.fromAlgebraic, m.toAlgebraic, m.piece);
  }
}

String? kingSquare(ch.Chess chess, ch.Color side) {
  for (var f = 0; f < 8; f++) {
    for (var r = 0; r < 8; r++) {
      final p = chess.get(_sq(f, r));
      if (p != null && p.type == ch.Chess.KING && p.color == side) {
        return _sq(f, r);
      }
    }
  }
  return null;
}

/// [side]'s pieces that can capture on [targets] right now.
List<BoardArrow> attackArrows(
  ch.Chess chess,
  Iterable<String> targets,
  ch.Color side, {
  Color color = ArrowTone.threat,
  int limit = 4,
}) {
  final want = targets.toSet();
  final out = <BoardArrow>[];
  for (final (from, to, _) in _reach(chess, side)) {
    if (!want.contains(to)) continue;
    final target = chess.get(to);
    if (target == null || target.color == side) continue;
    final a = BoardArrow(from: from, to: to, color: color);
    if (!out.contains(a)) out.add(a);
    if (out.length >= limit) break;
  }
  return out;
}

/// Queens, rooks and bishops of [side] lined up on the enemy king, with at
/// most one piece in the way (the pressure is there even if blocked).
List<BoardArrow> aimedAtKing(
  ch.Chess chess,
  ch.Color side, {
  Color color = ArrowTone.threat,
  int limit = 3,
}) {
  final enemy = side == ch.Color.WHITE ? ch.Color.BLACK : ch.Color.WHITE;
  final king = kingSquare(chess, enemy);
  if (king == null) return const [];
  final kf = _file(king), kr = _rank(king);
  final out = <BoardArrow>[];
  for (var f = 0; f < 8 && out.length < limit; f++) {
    for (var r = 0; r < 8 && out.length < limit; r++) {
      final p = chess.get(_sq(f, r));
      if (p == null || p.color != side) continue;
      final df = kf - f, dr = kr - r;
      final straight = df == 0 || dr == 0;
      final diagonal = df.abs() == dr.abs();
      final fits = switch (p.type) {
        ch.Chess.QUEEN => straight || diagonal,
        ch.Chess.ROOK => straight,
        ch.Chess.BISHOP => diagonal,
        _ => false,
      };
      final steps = df.abs() > dr.abs() ? df.abs() : dr.abs();
      if (!fits || steps < 2) continue;
      var blockers = 0;
      for (var i = 1; i < steps; i++) {
        final sq = _sq(f + df.sign * i, r + dr.sign * i);
        if (chess.get(sq) != null) blockers++;
      }
      if (blockers <= 1) {
        out.add(BoardArrow(from: _sq(f, r), to: king, color: color));
      }
    }
  }
  return out;
}

/// [side]'s pieces of [types] (default: minors) that can step onto [targets]
/// next move.
List<BoardArrow> routesTo(
  ch.Chess chess,
  Iterable<String> targets,
  ch.Color side, {
  Set<ch.PieceType>? types,
  Color color = ArrowTone.route,
  int limit = 3,
}) {
  final want = targets.toSet();
  final movers = types ?? {ch.Chess.KNIGHT, ch.Chess.BISHOP};
  final out = <BoardArrow>[];
  for (final (from, to, piece) in _reach(chess, side)) {
    if (!want.contains(to) || !movers.contains(piece)) continue;
    if (chess.get(to) != null) continue;
    final a = BoardArrow(from: from, to: to, color: color);
    if (!out.contains(a)) out.add(a);
    if (out.length >= limit) break;
  }
  return out;
}

/// Passed pawns run to their promotion square.
List<BoardArrow> passerRuns(
  ch.Chess chess,
  Iterable<String> passers, {
  Color color = ArrowTone.route,
}) {
  final out = <BoardArrow>[];
  for (final sq in passers) {
    final p = chess.get(sq);
    if (p == null || p.type != ch.Chess.PAWN) continue;
    final end = p.color == ch.Color.WHITE ? 7 : 0;
    if (_rank(sq) == end) continue;
    out.add(BoardArrow(from: sq, to: _sq(_file(sq), end), color: color));
  }
  return out;
}

/// Rooks and queens standing on [files] point down the file toward the enemy.
List<BoardArrow> fileRuns(
  ch.Chess chess,
  Iterable<String> files, {
  Color color = ArrowTone.plan,
  int limit = 3,
}) {
  final want = files.toSet();
  final out = <BoardArrow>[];
  for (var f = 0; f < 8; f++) {
    if (!want.contains(String.fromCharCode(97 + f))) continue;
    for (var r = 0; r < 8; r++) {
      final p = chess.get(_sq(f, r));
      if (p == null) continue;
      if (p.type != ch.Chess.ROOK && p.type != ch.Chess.QUEEN) continue;
      final end = p.color == ch.Color.WHITE ? 7 : 0;
      if (r == end) continue;
      out.add(BoardArrow(from: _sq(f, r), to: _sq(f, end), color: color));
      if (out.length >= limit) return out;
    }
  }
  return out;
}

/// Shorthand for a list of `'e2e4'`-style arrows in one color.
List<BoardArrow> arrowsFromUci(Iterable<String> uci, Color color) => [
  for (final u in uci)
    if (u.length >= 4)
      BoardArrow(from: u.substring(0, 2), to: u.substring(2, 4), color: color),
];
