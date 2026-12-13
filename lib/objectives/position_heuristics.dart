import 'package:chess/chess.dart' as ch;

import 'package:chessdex/objectives/models.dart';

/// Snapshot of programmatic features we can derive without an engine eval.
class PositionHeuristics {
  const PositionHeuristics({
    required this.sideToMoveWhite,
    required this.whiteMinorsDeveloped,
    required this.blackMinorsDeveloped,
    required this.whiteKingSafe,
    required this.blackKingSafe,
    required this.whiteCanCastle,
    required this.blackCanCastle,
    required this.character,
    required this.openFiles,
    required this.semiOpenFilesWhite,
    required this.semiOpenFilesBlack,
    required this.whiteOutposts,
    required this.blackOutposts,
    required this.whiteRooksConnected,
    required this.blackRooksConnected,
    required this.materialDeltaWhite,
    required this.whiteGoodBishopLight,
    required this.whiteGoodBishopDark,
    required this.blackGoodBishopLight,
    required this.blackGoodBishopDark,
    required this.whiteHasLightBishop,
    required this.whiteHasDarkBishop,
    required this.blackHasLightBishop,
    required this.blackHasDarkBishop,
    required this.pawnChainLocked,
    required this.strategicSquares,
    required this.whitePassedPawns,
    required this.blackPassedPawns,
    required this.weakPawnSquares,
  });

  final bool sideToMoveWhite;
  final int whiteMinorsDeveloped;
  final int blackMinorsDeveloped;
  final bool whiteKingSafe;
  final bool blackKingSafe;
  final bool whiteCanCastle;
  final bool blackCanCastle;
  final PositionCharacter character;
  final List<String> openFiles;
  final List<String> semiOpenFilesWhite;
  final List<String> semiOpenFilesBlack;
  final List<String> whiteOutposts;
  final List<String> blackOutposts;
  final bool whiteRooksConnected;
  final bool blackRooksConnected;

  /// Positive => White ahead in classical points.
  final int materialDeltaWhite;
  final bool whiteGoodBishopLight;
  final bool whiteGoodBishopDark;
  final bool blackGoodBishopLight;
  final bool blackGoodBishopDark;
  final bool whiteHasLightBishop;
  final bool whiteHasDarkBishop;
  final bool blackHasLightBishop;
  final bool blackHasDarkBishop;
  final bool pawnChainLocked;
  final Set<String> strategicSquares;
  final List<String> whitePassedPawns;
  final List<String> blackPassedPawns;
  final List<String> weakPawnSquares;

  int materialDeltaFor(bool playerIsWhite) =>
      playerIsWhite ? materialDeltaWhite : -materialDeltaWhite;

  bool kingSafeFor(bool playerIsWhite) =>
      playerIsWhite ? whiteKingSafe : blackKingSafe;

  bool canCastleFor(bool playerIsWhite) =>
      playerIsWhite ? whiteCanCastle : blackCanCastle;

  int minorsDevelopedFor(bool playerIsWhite) =>
      playerIsWhite ? whiteMinorsDeveloped : blackMinorsDeveloped;

  bool rooksConnectedFor(bool playerIsWhite) =>
      playerIsWhite ? whiteRooksConnected : blackRooksConnected;

  List<String> outpostsFor(bool playerIsWhite) =>
      playerIsWhite ? whiteOutposts : blackOutposts;
}

PositionHeuristics analyzePosition(ch.Chess chess) {
  final parts = chess.fen.split(' ');
  final rights = parts.length > 2 ? parts[2] : '-';
  final whiteCanCastle = rights.contains('K') || rights.contains('Q');
  final blackCanCastle = rights.contains('k') || rights.contains('q');

  final whiteDev = _minorsDeveloped(chess, ch.Color.WHITE);
  final blackDev = _minorsDeveloped(chess, ch.Color.BLACK);
  final whiteSafe = _kingIsSafe(chess, ch.Color.WHITE, rights);
  final blackSafe = _kingIsSafe(chess, ch.Color.BLACK, rights);

  final files = _fileOccupancy(chess);
  final openFiles = <String>[];
  final semiWhite = <String>[];
  final semiBlack = <String>[];
  for (final f in 'abcdefgh'.split('')) {
    final w = files[f]!.whitePawns;
    final b = files[f]!.blackPawns;
    if (w == 0 && b == 0) {
      openFiles.add(f);
    } else if (w == 0 && b > 0) {
      semiWhite.add(f);
    } else if (b == 0 && w > 0) {
      semiBlack.add(f);
    }
  }

  final centerLocked = _centerLocked(chess);
  final character = _classifyCharacter(openFiles.length, centerLocked);

  final whiteMat = _material(chess, ch.Color.WHITE);
  final blackMat = _material(chess, ch.Color.BLACK);

  final bishops = _bishopQuality(chess);
  final outpostsW = _outposts(chess, ch.Color.WHITE);
  final outpostsB = _outposts(chess, ch.Color.BLACK);

  final strategic = <String>{
    ...outpostsW,
    ...outpostsB,
    for (final f in openFiles) ...['${f}4', '${f}5'],
    'd4',
    'd5',
    'e4',
    'e5',
  };

  return PositionHeuristics(
    sideToMoveWhite: chess.turn == ch.Color.WHITE,
    whiteMinorsDeveloped: whiteDev,
    blackMinorsDeveloped: blackDev,
    whiteKingSafe: whiteSafe,
    blackKingSafe: blackSafe,
    whiteCanCastle: whiteCanCastle,
    blackCanCastle: blackCanCastle,
    character: character,
    openFiles: openFiles,
    semiOpenFilesWhite: semiWhite,
    semiOpenFilesBlack: semiBlack,
    whiteOutposts: outpostsW,
    blackOutposts: outpostsB,
    whiteRooksConnected: _rooksConnected(chess, ch.Color.WHITE),
    blackRooksConnected: _rooksConnected(chess, ch.Color.BLACK),
    materialDeltaWhite: whiteMat - blackMat,
    whiteGoodBishopLight: bishops.whiteGoodLight,
    whiteGoodBishopDark: bishops.whiteGoodDark,
    blackGoodBishopLight: bishops.blackGoodLight,
    blackGoodBishopDark: bishops.blackGoodDark,
    whiteHasLightBishop: bishops.whiteHasLight,
    whiteHasDarkBishop: bishops.whiteHasDark,
    blackHasLightBishop: bishops.blackHasLight,
    blackHasDarkBishop: bishops.blackHasDark,
    pawnChainLocked: centerLocked,
    strategicSquares: strategic,
    whitePassedPawns: _passedPawns(chess, ch.Color.WHITE),
    blackPassedPawns: _passedPawns(chess, ch.Color.BLACK),
    weakPawnSquares: _weakPawns(chess),
  );
}

class _FileOcc {
  int whitePawns = 0;
  int blackPawns = 0;
}

Map<String, _FileOcc> _fileOccupancy(ch.Chess chess) {
  final map = {for (final f in 'abcdefgh'.split('')) f: _FileOcc()};
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final p = chess.get('$f$r');
      if (p == null || p.type != ch.Chess.PAWN) continue;
      if (p.color == ch.Color.WHITE) {
        map[f]!.whitePawns++;
      } else {
        map[f]!.blackPawns++;
      }
    }
  }
  return map;
}

bool _centerLocked(ch.Chess chess) {
  // Open e4/e5 or d4/d5 alone is not "closed" — require a blocked chain
  // (both central files contested) or an Advance-style wedge (e5 vs d5/e6).
  final e4 = chess.get('e4');
  final e5 = chess.get('e5');
  final d4 = chess.get('d4');
  final d5 = chess.get('d5');
  final e6 = chess.get('e6');
  final eLock =
      e4?.type == ch.Chess.PAWN &&
      e4?.color == ch.Color.WHITE &&
      e5?.type == ch.Chess.PAWN &&
      e5?.color == ch.Color.BLACK;
  final dLock =
      d4?.type == ch.Chess.PAWN &&
      d4?.color == ch.Color.WHITE &&
      d5?.type == ch.Chess.PAWN &&
      d5?.color == ch.Color.BLACK;
  if (eLock && dLock) return true;
  final advanceWedge =
      e5?.type == ch.Chess.PAWN &&
      e5?.color == ch.Color.WHITE &&
      ((d5?.type == ch.Chess.PAWN && d5?.color == ch.Color.BLACK) ||
          (e6?.type == ch.Chess.PAWN && e6?.color == ch.Color.BLACK));
  return advanceWedge;
}

PositionCharacter _classifyCharacter(int openFileCount, bool locked) {
  if (locked && openFileCount <= 1) return PositionCharacter.closed;
  if (openFileCount >= 2) return PositionCharacter.open;
  if (openFileCount == 1 || locked) return PositionCharacter.semiOpen;
  return PositionCharacter.semiOpen;
}

int _minorsDeveloped(ch.Chess chess, ch.Color color) {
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

bool _kingIsSafe(ch.Chess chess, ch.Color color, String rights) {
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

int _material(ch.Chess chess, ch.Color color) {
  var total = 0;
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final p = chess.get('$f$r');
      if (p == null || p.color != color) continue;
      total += switch (p.type) {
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

class _BishopFlags {
  bool whiteHasLight = false;
  bool whiteHasDark = false;
  bool blackHasLight = false;
  bool blackHasDark = false;
  bool whiteGoodLight = true;
  bool whiteGoodDark = true;
  bool blackGoodLight = true;
  bool blackGoodDark = true;
}

bool _isLightSquare(String sq) {
  final file = sq.codeUnitAt(0) - 97;
  final rank = int.parse(sq[1]);
  return (file + rank) % 2 == 0;
}

_BishopFlags _bishopQuality(ch.Chess chess) {
  final flags = _BishopFlags();
  var whitePawnsLight = 0;
  var whitePawnsDark = 0;
  var blackPawnsLight = 0;
  var blackPawnsDark = 0;

  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final sq = '$f$r';
      final p = chess.get(sq);
      if (p == null) continue;
      final light = _isLightSquare(sq);
      if (p.type == ch.Chess.PAWN) {
        if (p.color == ch.Color.WHITE) {
          if (light) {
            whitePawnsLight++;
          } else {
            whitePawnsDark++;
          }
        } else {
          if (light) {
            blackPawnsLight++;
          } else {
            blackPawnsDark++;
          }
        }
      } else if (p.type == ch.Chess.BISHOP) {
        if (p.color == ch.Color.WHITE) {
          if (light) {
            flags.whiteHasLight = true;
          } else {
            flags.whiteHasDark = true;
          }
        } else {
          if (light) {
            flags.blackHasLight = true;
          } else {
            flags.blackHasDark = true;
          }
        }
      }
    }
  }

  // "Bad" if more of your pawns sit on the bishop's color (hemmed in).
  flags.whiteGoodLight = whitePawnsLight <= whitePawnsDark;
  flags.whiteGoodDark = whitePawnsDark <= whitePawnsLight;
  flags.blackGoodLight = blackPawnsLight <= blackPawnsDark;
  flags.blackGoodDark = blackPawnsDark <= blackPawnsLight;
  return flags;
}

List<String> _outposts(ch.Chess chess, ch.Color color) {
  final out = <String>[];
  final ranks = color == ch.Color.WHITE ? [4, 5, 6] : [5, 4, 3];
  for (final f in 'abcdefgh'.split('')) {
    for (final r in ranks) {
      final sq = '$f$r';
      if (chess.get(sq) != null) continue;
      if (!_isHole(chess, sq, color)) continue;
      if (!_protectedByPawn(chess, sq, color)) continue;
      out.add(sq);
    }
  }
  return out;
}

bool _isHole(ch.Chess chess, String sq, ch.Color forColor) {
  // No enemy pawn can ever attack this square (adjacent files, one rank forward).
  final file = sq.codeUnitAt(0) - 97;
  final rank = int.parse(sq[1]);
  final enemy = forColor == ch.Color.WHITE ? ch.Color.BLACK : ch.Color.WHITE;
  final attackRank = forColor == ch.Color.WHITE ? rank + 1 : rank - 1;
  if (attackRank < 1 || attackRank > 8) return true;
  for (final df in [-1, 1]) {
    final nf = file + df;
    if (nf < 0 || nf > 7) continue;
    // Enemy pawns still behind that could advance — treat current attackers only.
    for (var r = 1; r <= 8; r++) {
      final p = chess.get('${String.fromCharCode(97 + nf)}$r');
      if (p?.type == ch.Chess.PAWN && p?.color == enemy) {
        if (forColor == ch.Color.WHITE && r > rank) return false;
        if (forColor == ch.Color.BLACK && r < rank) return false;
      }
    }
  }
  return true;
}

bool _protectedByPawn(ch.Chess chess, String sq, ch.Color color) {
  final file = sq.codeUnitAt(0) - 97;
  final rank = int.parse(sq[1]);
  final guardRank = color == ch.Color.WHITE ? rank - 1 : rank + 1;
  if (guardRank < 1 || guardRank > 8) return false;
  for (final df in [-1, 1]) {
    final nf = file + df;
    if (nf < 0 || nf > 7) continue;
    final p = chess.get('${String.fromCharCode(97 + nf)}$guardRank');
    if (p?.type == ch.Chess.PAWN && p?.color == color) return true;
  }
  return false;
}

bool _rooksConnected(ch.Chess chess, ch.Color color) {
  final rooks = <String>[];
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final sq = '$f$r';
      final p = chess.get(sq);
      if (p?.type == ch.Chess.ROOK && p?.color == color) rooks.add(sq);
    }
  }
  if (rooks.length < 2) return false;
  // Same rank with clear path, or same file.
  for (var i = 0; i < rooks.length; i++) {
    for (var j = i + 1; j < rooks.length; j++) {
      if (_clearPath(chess, rooks[i], rooks[j])) return true;
    }
  }
  return false;
}

bool _clearPath(ch.Chess chess, String a, String b) {
  final af = a.codeUnitAt(0) - 97;
  final ar = int.parse(a[1]);
  final bf = b.codeUnitAt(0) - 97;
  final br = int.parse(b[1]);
  if (af != bf && ar != br) return false;
  final df = (bf - af).sign;
  final dr = (br - ar).sign;
  var f = af + df;
  var r = ar + dr;
  while (f != bf || r != br) {
    if (chess.get('${String.fromCharCode(97 + f)}$r') != null) return false;
    f += df;
    r += dr;
  }
  return true;
}

List<String> _passedPawns(ch.Chess chess, ch.Color color) {
  final out = <String>[];
  final enemy = color == ch.Color.WHITE ? ch.Color.BLACK : ch.Color.WHITE;
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final sq = '$f$r';
      final p = chess.get(sq);
      if (p?.type != ch.Chess.PAWN || p?.color != color) continue;
      final file = f.codeUnitAt(0) - 97;
      var passed = true;
      final ranks = color == ch.Color.WHITE
          ? [for (var x = r + 1; x <= 8; x++) x]
          : [for (var x = r - 1; x >= 1; x--) x];
      for (final rr in ranks) {
        for (final df in [-1, 0, 1]) {
          final nf = file + df;
          if (nf < 0 || nf > 7) continue;
          final ep = chess.get('${String.fromCharCode(97 + nf)}$rr');
          if (ep?.type == ch.Chess.PAWN && ep?.color == enemy) {
            passed = false;
            break;
          }
        }
        if (!passed) break;
      }
      if (passed) out.add(sq);
    }
  }
  return out;
}

List<String> _weakPawns(ch.Chess chess) {
  // Isolated pawns: no friendly pawn on adjacent files.
  final out = <String>[];
  for (final color in [ch.Color.WHITE, ch.Color.BLACK]) {
    final filesWith = <int>{};
    for (final f in 'abcdefgh'.split('')) {
      for (var r = 1; r <= 8; r++) {
        final p = chess.get('$f$r');
        if (p?.type == ch.Chess.PAWN && p?.color == color) {
          filesWith.add(f.codeUnitAt(0) - 97);
        }
      }
    }
    for (final f in 'abcdefgh'.split('')) {
      for (var r = 1; r <= 8; r++) {
        final sq = '$f$r';
        final p = chess.get(sq);
        if (p?.type != ch.Chess.PAWN || p?.color != color) continue;
        final fi = f.codeUnitAt(0) - 97;
        final hasNeighbor =
            filesWith.contains(fi - 1) || filesWith.contains(fi + 1);
        if (!hasNeighbor) out.add(sq);
      }
    }
  }
  return out;
}
