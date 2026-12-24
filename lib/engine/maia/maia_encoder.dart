import 'dart:typed_data';

import 'package:chess/chess.dart' as ch;

/// Maia-2's view of a position: always from the side to move, so a black
/// position is mirrored top to bottom with the colours swapped (as
/// python-chess `Board.mirror()` does).
class MaiaInput {
  const MaiaInput({
    required this.planes,
    required this.legal,
    required this.mirrored,
  });

  /// 18 planes of 8×8, channel-major, square a1 = 0: six white piece types,
  /// six black, side to move, four castling rights, en passant.
  final Float32List planes;

  /// Legal moves as (UCI in the real position, index in [MaiaMoves]).
  final List<({String uci, int index})> legal;

  /// Whether the position was mirrored (black to move).
  final bool mirrored;
}

/// Maia-2's rating buckets: under 1100, then 100-point steps, then 2000+.
abstract final class MaiaElo {
  static const buckets = 11;

  static int bucket(int elo) {
    if (elo < 1100) return 0;
    if (elo >= 2000) return buckets - 1;
    return 1 + (elo - 1100) ~/ 100;
  }
}

/// The model's output index: one entry per move a queen or knight could make
/// from any square, plus white promotions (`assets/maia/moves.json`).
class MaiaMoves {
  MaiaMoves(List<String> moves)
    : _index = {for (var i = 0; i < moves.length; i++) moves[i]: i},
      length = moves.length;

  final Map<String, int> _index;
  final int length;

  int? indexOf(String uci) => _index[uci];
}

const _pieceOrder = 'pnbrqk';

/// [uci] with both squares mirrored rank-wise (e2e4 ↔ e7e5).
String mirrorUci(String uci) {
  String sq(String s) => '${s[0]}${9 - int.parse(s[1])}';
  return '${sq(uci.substring(0, 2))}${sq(uci.substring(2, 4))}'
      '${uci.substring(4)}';
}

/// Encodes [fen] for Maia-2; null when the FEN doesn't parse or the side to
/// move has no legal moves.
MaiaInput? encodeMaia(String fen, MaiaMoves moves) {
  final fields = fen.trim().split(RegExp(r'\s+'));
  if (fields.length < 4) return null;
  final black = fields[1] == 'b';
  final planes = Float32List(18 * 64);

  final ranks = fields[0].split('/');
  if (ranks.length != 8) return null;
  for (var r = 0; r < 8; r++) {
    var file = 0;
    final rank = 7 - r;
    for (final c in ranks[r].split('')) {
      final skip = int.tryParse(c);
      if (skip != null) {
        file += skip;
        continue;
      }
      final type = _pieceOrder.indexOf(c.toLowerCase());
      if (type < 0 || file > 7) return null;
      final white = c.toUpperCase() == c;
      final square = rank * 8 + file;
      final s = black ? square ^ 56 : square;
      final ownSide = black ? !white : white;
      planes[(type + (ownSide ? 0 : 6)) * 64 + s] = 1;
      file++;
    }
  }

  // After mirroring, the side to move is always white.
  for (var i = 0; i < 64; i++) {
    planes[12 * 64 + i] = 1;
  }

  final castling = fields[2];
  final rights = black ? ['k', 'q', 'K', 'Q'] : ['K', 'Q', 'k', 'q'];
  for (var i = 0; i < 4; i++) {
    if (castling.contains(rights[i])) {
      for (var j = 0; j < 64; j++) {
        planes[(13 + i) * 64 + j] = 1;
      }
    }
  }

  final ep = fields[3];
  if (ep.length == 2) {
    final file = ep.codeUnitAt(0) - 97;
    final rank = int.tryParse(ep[1]);
    if (file >= 0 && file < 8 && rank != null && rank >= 1 && rank <= 8) {
      final square = (rank - 1) * 8 + file;
      planes[17 * 64 + (black ? square ^ 56 : square)] = 1;
    }
  }

  final board = ch.Chess();
  if (!board.load(fen, check_validity: false)) return null;
  final legal = <({String uci, int index})>[];
  for (final m in board.generate_moves()) {
    final uci = '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}';
    final index = moves.indexOf(black ? mirrorUci(uci) : uci);
    if (index != null) legal.add((uci: uci, index: index));
  }
  if (legal.isEmpty) return null;
  return MaiaInput(planes: planes, legal: legal, mirrored: black);
}
