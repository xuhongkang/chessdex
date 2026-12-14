import 'package:chess/chess.dart' as ch;

/// Sprite key per piece (`wN`, `bQ`, …), matching `px_sprites.g.dart`.
String pieceKey(ch.Piece piece) {
  final side = piece.color == ch.Color.WHITE ? 'w' : 'b';
  return '$side${piece.type.name.toUpperCase()}';
}

/// Square → sprite key for every occupied square.
Map<String, String> boardPlacement(ch.Chess chess) {
  final out = <String, String>{};
  for (final file in const ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h']) {
    for (var rank = 1; rank <= 8; rank++) {
      final sq = '$file$rank';
      final p = chess.get(sq);
      if (p != null) out[sq] = pieceKey(p);
    }
  }
  return out;
}

class TrackedPiece {
  TrackedPiece({
    required this.id,
    required this.key,
    required this.square,
    this.from,
  });

  final int id;
  final String key;
  final String square;

  /// Where the slide starts; null when the piece didn't move.
  final String? from;
}

class BoardDiff {
  const BoardDiff({
    this.captured = const [],
    this.promotedAt,
    this.moved = false,
  });

  /// (square, key) of pieces that left the board.
  final List<({String square, String key})> captured;
  final String? promotedAt;
  final bool moved;
}

/// Keeps a stable identity per piece across positions so the board can
/// slide pieces instead of teleporting them.
class PieceTracker {
  int _nextId = 0;
  List<TrackedPiece> pieces = [];

  /// [hintUci] is the move that most likely produced [placement]; it
  /// disambiguates promotions and same-type pieces.
  BoardDiff sync(
    Map<String, String> placement, {
    String? hintUci,
    bool animate = true,
  }) {
    if (!animate || pieces.isEmpty) {
      pieces = [
        for (final e in placement.entries)
          TrackedPiece(id: _nextId++, key: e.value, square: e.key),
      ];
      return const BoardDiff();
    }

    final oldBySquare = {for (final p in pieces) p.square: p};
    final unmatchedNew = Map<String, String>.of(placement);
    final next = <TrackedPiece>[];
    String? promotedAt;

    // 1. Pieces that stayed put.
    for (final e in placement.entries) {
      final old = oldBySquare[e.key];
      if (old != null && old.key == e.value) {
        next.add(TrackedPiece(id: old.id, key: old.key, square: old.square));
        oldBySquare.remove(e.key);
        unmatchedNew.remove(e.key);
      }
    }

    // 2. The hinted move (handles promotion: same side, new type).
    if (hintUci != null && hintUci.length >= 4) {
      final from = hintUci.substring(0, 2);
      final to = hintUci.substring(2, 4);
      final old = oldBySquare[from];
      final arrived = unmatchedNew[to];
      if (old != null && arrived != null && old.key[0] == arrived[0]) {
        next.add(
          TrackedPiece(id: old.id, key: arrived, square: to, from: from),
        );
        if (old.key != arrived) promotedAt = to;
        oldBySquare.remove(from);
        unmatchedNew.remove(to);
      }
    }

    // 3. Nearest same-type match (castling rook, catch-up moves).
    final newSquares = unmatchedNew.keys.toList()..sort();
    for (final sq in newSquares) {
      final key = unmatchedNew[sq]!;
      TrackedPiece? best;
      var bestDist = 99;
      for (final old in oldBySquare.values) {
        if (old.key != key) continue;
        final d = _distance(old.square, sq);
        if (d < bestDist) {
          best = old;
          bestDist = d;
        }
      }
      if (best != null) {
        next.add(
          TrackedPiece(id: best.id, key: key, square: sq, from: best.square),
        );
        oldBySquare.remove(best.square);
      } else {
        next.add(TrackedPiece(id: _nextId++, key: key, square: sq));
      }
      unmatchedNew.remove(sq);
    }

    pieces = next;
    return BoardDiff(
      captured: [
        for (final p in oldBySquare.values) (square: p.square, key: p.key),
      ],
      promotedAt: promotedAt,
      moved: next.any((p) => p.from != null),
    );
  }

  /// The piece that arrived on [to] from [from] is already there (it was
  /// dragged): it lands without sliding.
  void settle(String from, String to) {
    pieces = [
      for (final p in pieces)
        p.square == to && p.from == from
            ? TrackedPiece(id: p.id, key: p.key, square: p.square)
            : p,
    ];
  }

  /// King-move distance between two squares.
  static int distance(String a, String b) => _distance(a, b);

  static int _distance(String a, String b) {
    final df = (a.codeUnitAt(0) - b.codeUnitAt(0)).abs();
    final dr = (a.codeUnitAt(1) - b.codeUnitAt(1)).abs();
    return df > dr ? df : dr;
  }
}
