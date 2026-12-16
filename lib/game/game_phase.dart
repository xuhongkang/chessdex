import 'package:chess/chess.dart' as ch;
import 'package:chessdex/i18n/i18n.dart';

/// Coarse game stage. Boundaries are conventional, not absolute
/// (see Wikipedia: Chess opening / middlegame / endgame).
enum GamePhase {
  opening,
  middlegame,
  endgame;

  String get label => switch (this) {
    GamePhase.opening => 'Opening',
    GamePhase.middlegame => 'Middlegame',
    GamePhase.endgame => 'Endgame',
  };

  /// [label] in the player's language.
  String get display => switch (this) {
    GamePhase.opening => tr('Opening'),
    GamePhase.middlegame => tr('Middlegame'),
    GamePhase.endgame => tr('Endgame'),
  };

  String get blurb => switch (this) {
    GamePhase.opening => tr(
      'Developing pieces, fighting for the center, king safety.',
    ),
    GamePhase.middlegame => tr(
      'Development mostly done — plans, tactics, and imbalances.',
    ),
    GamePhase.endgame => tr(
      'Few pieces left; king activity and pawn promotion matter.',
    ),
  };
}

/// Heuristic phase detector (opening book is independent).
GamePhase detectGamePhase(ch.Chess chess) {
  if (_isEndgame(chess)) return GamePhase.endgame;
  if (_isStillOpening(chess)) return GamePhase.opening;
  return GamePhase.middlegame;
}

bool _isEndgame(ch.Chess chess) {
  // Speelman-style: both sides ≤ 13 points of non-king material.
  final whiteMat = _materialExcludingKing(chess, ch.Color.WHITE);
  final blackMat = _materialExcludingKing(chess, ch.Color.BLACK);
  if (whiteMat <= 13 && blackMat <= 13) return true;

  // Minev-leaning: few pieces besides kings and pawns.
  final extras = _nonPawnPieceCount(chess);
  if (extras <= 4) return true;

  return false;
}

bool _isStillOpening(ch.Chess chess) {
  // Opening generally ends once most pieces are developed and kings are safer.
  final developedEnough =
      _minorsDeveloped(chess, ch.Color.WHITE) >= 3 &&
      _minorsDeveloped(chess, ch.Color.BLACK) >= 3;
  final kingsSafe =
      _kingIsSafe(chess, ch.Color.WHITE) && _kingIsSafe(chess, ch.Color.BLACK);

  if (developedEnough && kingsSafe) return false;

  // Late move numbers with partial development still leave the opening.
  final fullmove = chess.fen.split(' ').length >= 6
      ? int.tryParse(chess.fen.split(' ')[5]) ?? 1
      : 1;
  if (fullmove >= 12 &&
      _minorsDeveloped(chess, ch.Color.WHITE) >= 2 &&
      _minorsDeveloped(chess, ch.Color.BLACK) >= 2 &&
      kingsSafe) {
    return false;
  }

  return true;
}

bool _kingIsSafe(ch.Chess chess, ch.Color color) {
  // Castled, or castling rights gone (king already moved / was forced).
  final parts = chess.fen.split(' ');
  final rights = parts.length > 2 ? parts[2] : '-';
  if (color == ch.Color.WHITE) {
    final canCastle = rights.contains('K') || rights.contains('Q');
    final onStart =
        chess.get('e1')?.type == ch.Chess.KING &&
        chess.get('e1')?.color == ch.Color.WHITE;
    return !canCastle || !onStart;
  }
  final canCastle = rights.contains('k') || rights.contains('q');
  final onStart =
      chess.get('e8')?.type == ch.Chess.KING &&
      chess.get('e8')?.color == ch.Color.BLACK;
  return !canCastle || !onStart;
}

int _minorsDeveloped(ch.Chess chess, ch.Color color) {
  // Four minors: N, N, B, B. Count how many have left their home squares.
  final homes = color == ch.Color.WHITE
      ? const ['b1', 'g1', 'c1', 'f1']
      : const ['b8', 'g8', 'c8', 'f8'];
  var developed = 0;
  for (final sq in homes) {
    final piece = chess.get(sq);
    final stillHome =
        piece != null &&
        piece.color == color &&
        (piece.type == ch.Chess.KNIGHT || piece.type == ch.Chess.BISHOP);
    if (!stillHome) developed++;
  }
  return developed;
}

int _materialExcludingKing(ch.Chess chess, ch.Color color) {
  var total = 0;
  for (final file in 'abcdefgh'.split('')) {
    for (var rank = 1; rank <= 8; rank++) {
      final piece = chess.get('$file$rank');
      if (piece == null || piece.color != color) continue;
      total += switch (piece.type) {
        ch.Chess.PAWN => 1,
        ch.Chess.KNIGHT => 3,
        ch.Chess.BISHOP => 3,
        ch.Chess.ROOK => 5,
        ch.Chess.QUEEN => 9,
        _ => 0,
      };
    }
  }
  return total;
}

int _nonPawnPieceCount(ch.Chess chess) {
  var count = 0;
  for (final file in 'abcdefgh'.split('')) {
    for (var rank = 1; rank <= 8; rank++) {
      final piece = chess.get('$file$rank');
      if (piece == null) continue;
      if (piece.type == ch.Chess.KING || piece.type == ch.Chess.PAWN) continue;
      count++;
    }
  }
  return count;
}
