import 'package:chess/chess.dart' as ch;

/// A legal move the typed text could mean.
class TypedMove {
  const TypedMove({required this.san, required this.uci});

  final String san;
  final String uci;

  String get from => uci.substring(0, 2);
  String get to => uci.substring(2, 4);
  String? get promotion => uci.length > 4 ? uci.substring(4) : null;

  @override
  bool operator ==(Object other) => other is TypedMove && other.uci == uci;

  @override
  int get hashCode => uci.hashCode;
}

/// Every legal move in [fen] that [text] could mean, in board order.
///
/// Standard notation is read loosely: capture marks, check marks, `=` and
/// annotation marks are optional, castling takes `O` or `0`, piece letters
/// may be lower case, and coordinates (`e2e4`) work too. A missing
/// disambiguation (`Re1` when both rooks reach e1) or a missing promotion
/// piece gives every move it could be, so the caller can ask which one.
List<TypedMove> resolveTyped(String fen, String text) {
  final game = ch.Chess();
  if (!game.load(fen)) return const [];
  final legal = [
    for (final m in game.moves({'verbose': true}))
      if (m is Map)
        TypedMove(
          san: m['san'] as String,
          uci:
              '${m['from']}${m['to']}'
              '${_promotion.firstMatch(m['san'] as String)?[1]?.toLowerCase() ?? ''}',
        ),
  ];

  var s = text.trim().replaceAll(RegExp(r'[\s+#!?x:=]'), '');
  s = s.replaceAll(RegExp(r'e\.?p\.?$'), '');
  if (s.isEmpty) return const [];

  final uci = RegExp(r'^([a-h][1-8])-?([a-h][1-8])([qrbnQRBN])?$')
      .firstMatch(s);
  if (uci != null) {
    final want = '${uci[1]}${uci[2]}';
    final promo = uci[3]?.toLowerCase();
    final hits = legal.where(
      (m) => m.uci.startsWith(want) && (promo == null || m.promotion == promo),
    );
    if (hits.isNotEmpty) return hits.toList();
  }

  final castle = s.toUpperCase().replaceAll('0', 'O').replaceAll('-', '');
  if (castle == 'OO' || castle == 'OOO') {
    final san = castle == 'OO' ? 'O-O' : 'O-O-O';
    return legal.where((m) => _bare(m.san) == san).toList();
  }

  final out = <TypedMove>{};
  for (final reading in _readings(s.replaceAll('-', ''))) {
    out.addAll(legal.where((m) => reading.fits(m, game)));
  }
  return out.toList();
}

final _promotion = RegExp(r'=([QRBN])');

String _bare(String san) => san.replaceAll(RegExp(r'[+#x=]'), '');

class _Reading {
  _Reading(this.piece, this.file, this.rank, this.to, this.promo);

  /// `p` for a pawn.
  final String piece;
  final String? file;
  final String? rank;
  final String to;
  final String? promo;

  bool fits(TypedMove m, ch.Chess game) {
    if (m.to != to) return false;
    final moving = game.get(m.from);
    if (moving == null || moving.type.name != piece) return false;
    if (file != null && m.from[0] != file) return false;
    if (rank != null && m.from[1] != rank) return false;
    if (promo != null && m.promotion != promo) return false;
    return true;
  }
}

final _shape = RegExp(r'^([KQRBNP])?([a-h])?([1-8])?([a-h][1-8])([QRBN])?$');

/// The ways [s] can be read. Lower case piece letters are fine except for
/// `b`, which can be the b-pawn or the bishop: both readings are kept.
Iterable<_Reading> _readings(String s) sync* {
  final tries = <String>{s};
  if (s.isNotEmpty && 'kqrnp'.contains(s[0])) {
    tries.add(s[0].toUpperCase() + s.substring(1));
  }
  if (s.startsWith('b')) tries.add('B${s.substring(1)}');
  if (s.length > 2 && 'qrbn'.contains(s[s.length - 1])) {
    tries.addAll([
      for (final t in [...tries])
        t.substring(0, t.length - 1) + t[t.length - 1].toUpperCase(),
    ]);
  }
  for (final t in tries) {
    final m = _shape.firstMatch(t);
    if (m == null) continue;
    final piece = (m[1] ?? 'P').toLowerCase();
    final promo = m[5]?.toLowerCase();
    if (promo != null && piece != 'p') continue;
    yield _Reading(piece, m[2], m[3], m[4]!, promo);
  }
}
