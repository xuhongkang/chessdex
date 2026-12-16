import 'package:chess/chess.dart' as ch;

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/tactics/accuracy.dart';

/// Engine-free move commentary: tactical motifs and a chess.com-style grade.
///
/// Everything here is a cheap, shallow read of the position — static exchange
/// evaluation (SEE) on each square plus a one-ply look at the alternatives —
/// so it runs in a few milliseconds and works the same in live games and in
/// practice. It is deliberately conservative: when unsure it says nothing.

enum MoveGrade {
  brilliant('!!', 'Brilliant'),
  great('!', 'Great move'),
  interesting('!?', 'Bold'),
  dubious('?!', 'Questionable'),
  mistake('?', 'Mistake'),
  blunder('??', 'Blunder'),
  book('BK', 'Book');

  const MoveGrade(this.glyph, this.en);
  final String glyph;

  /// English name, for logs and prompts.
  final String en;

  String get label => switch (this) {
    brilliant => tr('Brilliant'),
    great => tr('Great move'),
    interesting => tr('Bold'),
    dubious => tr('Questionable'),
    mistake => tr('Mistake'),
    blunder => tr('Blunder'),
    book => tr('Book'),
  };
}

enum TacticKind {
  fork('FORK'),
  pin('PIN'),
  skewer('SKEWER'),
  discovered('DISCOVERED'),
  doubleCheck('DOUBLE CHECK'),
  checkmate('CHECKMATE');

  const TacticKind(this.en);

  /// English call-out, for logs, prompts and stored notes.
  final String en;

  /// Board call-out as shown (`FORK`).
  String get label => switch (this) {
    fork => tr('FORK'),
    pin => tr('PIN'),
    skewer => tr('SKEWER'),
    discovered => tr('DISCOVERED'),
    doubleCheck => tr('DOUBLE CHECK'),
    checkmate => tr('CHECKMATE'),
  };

  /// [label] with its exclamation (`FORK!`).
  String get callout => tr('{tactic}!', {'tactic': label});
}

class TacticHit {
  const TacticHit(this.kind, this.from, this.targets);
  final TacticKind kind;

  /// Square of the piece doing the tactic.
  final String from;
  final List<String> targets;

  @override
  String toString() => '${kind.en} $from>${targets.join(",")}';
}

/// Engine depth a grade needs before it is shown as settled.
const kSureDepth = 16;

class MoveInsight {
  const MoveInsight({
    required this.uci,
    required this.byWhite,
    this.grade,
    this.tactics = const [],
    this.note,
    this.depth,
  });

  final String uci;
  final bool byWhite;
  final MoveGrade? grade;
  final List<TacticHit> tactics;

  /// Short human reason ("Hangs the knight", "Allows mate in 1"), in
  /// English; show it through [noteText].
  final String? note;

  /// [note] in the player's language.
  String? get noteText => noteFor(note);

  /// An English [note] in the player's language.
  static String? noteFor(String? note) {
    if (note == null) return null;
    final hang = RegExp(r'^Hangs the (\w+)(?: on ([a-h][1-8]))?$')
        .firstMatch(note);
    if (hang != null) {
      final piece = pieceNoun(hang[1]!);
      return hang[2] == null
          ? tr('Hangs the {piece}', {'piece': piece})
          : tr('Hangs the {piece} on {square}', {
              'piece': piece,
              'square': hang[2],
            });
    }
    for (final k in TacticKind.values) {
      if (note == k.en) return k.label;
    }
    return switch (note) {
      'Checkmate' => tr('Checkmate'),
      'Allows mate in 1' => tr('Allows mate in 1'),
      'Sacrifice that wins it back' => tr('Sacrifice that wins it back'),
      'Speculative sacrifice' => tr('Speculative sacrifice'),
      'Wins material' => tr('Wins material'),
      'Loses material' => tr('Loses material'),
      'Early queen sortie' => tr('Early queen sortie'),
      'King walk gives up castling' => tr('King walk gives up castling'),
      'A big swing against you' => tr('A big swing against you'),
      'Makes your position clearly worse' => tr(
        'Makes your position clearly worse',
      ),
      'Makes your position a little worse' => tr(
        'Makes your position a little worse',
      ),
      _ => note,
    };
  }

  /// An English piece name (`knight`) as a noun in the player's language.
  static String pieceNoun(String name) => switch (name) {
    'pawn' => tr('pawn'),
    'knight' => tr('knight'),
    'bishop' => tr('bishop'),
    'rook' => tr('rook'),
    'queen' => tr('queen'),
    'king' => tr('king'),
    'piece' => tr('piece'),
    _ => name,
  };

  /// Engine depth behind [grade]: null when no engine runs (the quick read
  /// is final), 0 while only the quick read is in.
  final int? depth;

  /// The grade may still change as the engine looks deeper.
  bool get unsure =>
      depth != null && depth! < kSureDepth && grade != MoveGrade.book;

  MoveInsight withDepth(int? depth) => MoveInsight(
    uci: uci,
    byWhite: byWhite,
    grade: grade,
    tactics: tactics,
    note: note,
    depth: depth,
  );

  /// The quick read, checked against engine evaluations of the positions
  /// before and after the move (centipawns, White's side). The engine
  /// decides how much was lost; the quick read keeps its tactics and notes.
  MoveInsight withEngine({
    required int before,
    required int after,
    required int depth,
  }) {
    if (grade == MoveGrade.book) return withDepth(depth);
    final sign = byWhite ? 1 : -1;
    final lost = winPercent(before * sign) - winPercent(after * sign);
    final bad = switch (grade) {
      MoveGrade.blunder || MoveGrade.mistake || MoveGrade.dubious => true,
      _ => false,
    };
    final (MoveGrade? g, String? n) = switch (lost) {
      >= 20 => (MoveGrade.blunder, bad ? note : _lostNote(lost)),
      >= 10 => (MoveGrade.mistake, bad ? note : _lostNote(lost)),
      >= dubiousLoss => (MoveGrade.dubious, bad ? note : _lostNote(lost)),
      _ when bad => (null, null),
      _ when lost >= 3 => (null, null),
      _ => (grade, note),
    };
    return MoveInsight(
      uci: uci,
      byWhite: byWhite,
      grade: g,
      tactics: tactics,
      note: n,
      depth: depth,
    );
  }

  /// Winning chances a move gives up to earn ?!. Measured on simulated club
  /// games (Stockfish at 1350 to 1700), 6.5 instead of 5 keeps a bit over
  /// half of them: the clearer slips, not every small drift.
  static const dubiousLoss = 6.5;

  static String _lostNote(double lost) => switch (lost) {
    >= 20 => 'A big swing against you',
    >= 10 => 'Makes your position clearly worse',
    _ => 'Makes your position a little worse',
  };

  String get to => uci.substring(2, 4);

  @override
  String toString() => '$uci ${grade?.glyph ?? ''} $tactics ${note ?? ''}';
}

/// Grades [uci] played from [fenBefore]. [inBook] marks known theory, which is
/// never criticised. [previousUci] (the opponent's last move) lets plain
/// recaptures stay unremarkable.
MoveInsight analyzeMove(
  String fenBefore,
  String uci, {
  bool inBook = false,
  String? previousUci,
}) {
  final before = _Pos.fromFen(fenBefore);
  final white = before.whiteToMove;
  final after = before.play(uci);

  final game = ch.Chess()..load(fenBefore);
  final legal = _legalUcis(game);
  final ok = game.move(_moveMap(uci));
  if (!ok) return MoveInsight(uci: uci, byWhite: white);

  final mate = game.in_checkmate;
  final tactics = mate
      ? [
          TacticHit(TacticKind.checkmate, uci.substring(2, 4), [
            after.kingSquare(!white) ?? '',
          ]),
        ]
      : _tactics(before, after, uci, white);

  if (inBook) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.book,
      tactics: tactics,
    );
  }
  if (mate) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.great,
      tactics: tactics,
      note: 'Checkmate',
    );
  }

  // Net material for each legal move: what it captures minus what the
  // opponent can then win back by SEE.
  int netOf(String m) {
    final p = before.play(m);
    return before.captureValue(m) - p.bestGain(!white);
  }

  final nets = {for (final m in legal) m: netOf(m)};
  var played = nets[uci] ?? netOf(uci);
  if (game.in_check) {
    // A check restricts the replies; score only the legal ones.
    var oppBest = -99;
    for (final r in _legalUcis(game)) {
      final gain = after.captureValue(r) - after.play(r).bestGain(white);
      if (gain > oppBest) oppBest = gain;
    }
    played = before.captureValue(uci) - (oppBest < 0 ? 0 : oppBest);
    nets[uci] = played;
  }
  final best = nets.values.fold<int>(played, (a, b) => b > a ? b : a);
  final regret = best - played;

  if (legal.length <= 1) {
    return MoveInsight(uci: uci, byWhite: white, tactics: tactics);
  }

  if (_hasMateInOne(game) && _someMoveAvoidsMate(fenBefore, legal, uci)) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.blunder,
      tactics: tactics,
      note: 'Allows mate in 1',
    );
  }

  final mover = before.at(uci.substring(0, 2));
  final to = uci.substring(2, 4);
  final sacrificed =
      played <= -2 &&
      before.captureValue(uci) < _value(mover) &&
      after.see(to, !white) >= -played;
  if (sacrificed) {
    final follow = _sacrificeFollowUp(after, uci, white, -played);
    if (follow != null && follow.wins) {
      return MoveInsight(
        uci: uci,
        byWhite: white,
        grade: MoveGrade.brilliant,
        tactics: tactics,
        note: 'Sacrifice that wins it back',
      );
    }
    final bold =
        follow != null &&
        -played <= 5 &&
        (follow.kingTook || (follow.hasCheck && after.nearKing(to, !white)));
    if (bold) {
      return MoveInsight(
        uci: uci,
        byWhite: white,
        grade: MoveGrade.interesting,
        tactics: tactics,
        note: 'Speculative sacrifice',
      );
    }
  }

  // Only material that is clearly lost counts; pawn-level swings are too
  // often pins or tempo plays a shallow read can't see.
  if (played <= -3 && regret >= 3) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.blunder,
      tactics: tactics,
      note: _hangNote(after, white),
    );
  }
  if (played <= -2 && regret >= 2) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.mistake,
      tactics: tactics,
      note: _hangNote(after, white),
    );
  }

  // The only move that wins material, or a fork-class tactic that costs nothing.
  final recapture = previousUci != null && previousUci.substring(2, 4) == to;
  final winners = nets.values.where((n) => n >= 2).length;
  final strong = tactics.any(
    (t) =>
        t.kind == TacticKind.fork ||
        t.kind == TacticKind.skewer ||
        t.kind == TacticKind.doubleCheck,
  );
  if (!recapture &&
      regret <= 0 &&
      ((played >= 2 && winners == 1) || (strong && played >= 0))) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.great,
      tactics: tactics,
      note: tactics.isNotEmpty ? tactics.first.kind.en : 'Wins material',
    );
  }

  final principle = _principle(before, uci, white);
  if (principle != null) {
    return MoveInsight(
      uci: uci,
      byWhite: white,
      grade: MoveGrade.dubious,
      tactics: tactics,
      note: principle,
    );
  }
  return MoveInsight(uci: uci, byWhite: white, tactics: tactics);
}

// ------------------------------------------------------------------ helpers

Map<String, String> _moveMap(String uci) => {
  'from': uci.substring(0, 2),
  'to': uci.substring(2, 4),
  if (uci.length > 4) 'promotion': uci[4],
};

List<String> _legalUcis(ch.Chess game) {
  final out = <String>[];
  for (final m in game.moves({'verbose': true})) {
    if (m is! Map) continue;
    final promo = m['promotion'];
    out.add('${m['from']}${m['to']}${promo ?? ''}');
  }
  return out;
}

bool _someMoveAvoidsMate(String fen, List<String> legal, String played) {
  final g = ch.Chess();
  for (final m in legal) {
    if (m == played) continue;
    g.load(fen);
    if (g.move(_moveMap(m)) && !_hasMateInOne(g)) return true;
  }
  return false;
}

bool _hasMateInOne(ch.Chess game) {
  for (final m in game.moves({'verbose': true})) {
    if (m is! Map) continue;
    final ok = game.move({
      'from': m['from'],
      'to': m['to'],
      if (m['promotion'] != null) 'promotion': m['promotion'],
    });
    if (!ok) continue;
    final mate = game.in_checkmate;
    game.undo();
    if (mate) return true;
  }
  return false;
}

/// After the opponent grabs the sacrificed piece with their cheapest
/// attacker: does the sacrificer win back at least [invested] (or mate), was
/// the king dragged out to take it, and is there a check to follow up with?
({bool wins, bool kingTook, bool hasCheck})? _sacrificeFollowUp(
  _Pos after,
  String uci,
  bool white,
  int invested,
) {
  final to = uci.substring(2, 4);
  final taker = after.cheapestAttacker(to, !white);
  if (taker == null) return null;
  final kingTook = after.at(taker)?.toLowerCase() == 'k';
  final fen = after.play('$taker$to').toFen();
  final g = ch.Chess();
  if (!g.load(fen)) return null;
  final p = _Pos.fromFen(fen);
  var best = -99;
  var mate = false;
  var check = false;
  for (final m in _legalUcis(g)) {
    final net = p.captureValue(m) - p.play(m).bestGain(!white);
    if (net > best) best = net;
    if (g.move(_moveMap(m))) {
      if (g.in_checkmate) mate = true;
      if (g.in_check) check = true;
      g.undo();
    }
  }
  return (wins: mate || best >= invested, kingTook: kingTook, hasCheck: check);
}

String _hangNote(_Pos after, bool white) {
  final sq = after.mostValuableHanging(!white);
  if (sq == null) return 'Loses material';
  return 'Hangs the ${_name(after.at(sq))} on $sq';
}

/// Cheap opening-principle checks (only outside the book).
String? _principle(_Pos before, String uci, bool white) {
  final piece = before.at(uci.substring(0, 2));
  final fullmove = before.fullmove;
  if (fullmove > 10 || piece == null) return null;
  final kind = piece.toLowerCase();
  if (before.captureValue(uci) > 0) return null;
  if (kind == 'q' && fullmove <= 5 && before.minorsHome(white) >= 3) {
    return 'Early queen sortie';
  }
  final castling =
      (uci == 'e1g1' || uci == 'e1c1' || uci == 'e8g8' || uci == 'e8c8');
  if (kind == 'k' &&
      !castling &&
      before.canCastle(white) &&
      before.captureValue(uci) == 0) {
    return 'King walk gives up castling';
  }
  return null;
}

int _value(String? p) => switch (p?.toLowerCase()) {
  'p' => 1,
  'n' || 'b' => 3,
  'r' => 5,
  'q' => 9,
  'k' => 100,
  _ => 0,
};

String _name(String? p) => switch (p?.toLowerCase()) {
  'p' => 'pawn',
  'n' => 'knight',
  'b' => 'bishop',
  'r' => 'rook',
  'q' => 'queen',
  'k' => 'king',
  _ => 'piece',
};

// ----------------------------------------------------------------- tactics

List<TacticHit> _tactics(_Pos before, _Pos after, String uci, bool white) {
  final out = <TacticHit>[];
  final from = uci.substring(0, 2);
  final to = uci.substring(2, 4);
  final enemyKing = after.kingSquare(!white);
  final piece = after.at(to);
  if (piece == null) return out;

  final checkers = enemyKing == null
      ? <String>[]
      : after.attackers(enemyKing, white);
  if (checkers.length >= 2) {
    out.add(TacticHit(TacticKind.doubleCheck, to, [enemyKing!]));
  }

  // Fork: the moved piece hits two or more valuable targets and survives.
  final pv = _value(piece);
  final targets = <String>[
    for (final t in after.attacksFrom(to))
      if (after.at(t) case final victim? when after.isColor(victim, !white))
        if (victim.toLowerCase() == 'k' ||
            (_value(victim) >= 3 &&
                (_value(victim) > pv || after.attackers(t, !white).isEmpty)))
          t,
  ];
  if (targets.length >= 2 &&
      (after.see(to, !white) <= 0 || targets.contains(enemyKing))) {
    out.add(TacticHit(TacticKind.fork, to, targets));
  }

  // Pins and skewers along the moved slider's lines.
  if ('bBrRqQ'.contains(piece)) {
    for (final (first, second) in after.xrays(to)) {
      final a = after.at(first)!;
      final b = after.at(second)!;
      if (!after.isColor(a, !white) || !after.isColor(b, !white)) continue;
      final va = _value(a);
      final vb = _value(b);
      if (vb > va && va >= 3 && va < 100) {
        out.add(TacticHit(TacticKind.pin, to, [first, second]));
      } else if (va > vb && vb >= 3) {
        out.add(TacticHit(TacticKind.skewer, to, [first, second]));
      }
    }
  }

  // Discovered: a slider behind the vacated square now hits something big.
  for (final s in after.sliderSquares(white)) {
    if (s == to) continue;
    for (final t in after.attacksFrom(s)) {
      final victim = after.at(t);
      if (victim == null || !after.isColor(victim, !white)) continue;
      if (_value(victim) < 5) continue;
      if (before.attacksFrom(s).contains(t)) continue;
      if (!_Pos.between(s, t).contains(from)) continue;
      out.add(TacticHit(TacticKind.discovered, s, [t]));
    }
  }

  const order = [
    TacticKind.doubleCheck,
    TacticKind.fork,
    TacticKind.skewer,
    TacticKind.pin,
    TacticKind.discovered,
  ];
  out.sort((a, b) => order.indexOf(a.kind).compareTo(order.indexOf(b.kind)));
  return out.take(2).toList();
}

// ------------------------------------------------------------------- board

/// Minimal mailbox board for attack maps and SEE. Index = file + 8 * rank0.
class _Pos {
  _Pos(this.board, this.whiteToMove, this.castling, this.ep, this.fullmove);

  final List<String?> board;
  final bool whiteToMove;
  final String castling;
  final String ep;
  final int fullmove;

  factory _Pos.fromFen(String fen) {
    final parts = fen.split(' ');
    final board = List<String?>.filled(64, null);
    final rows = parts[0].split('/');
    for (var r = 0; r < 8; r++) {
      var f = 0;
      for (final c in rows[r].split('')) {
        final n = int.tryParse(c);
        if (n != null) {
          f += n;
        } else {
          board[f + 8 * (7 - r)] = c;
          f++;
        }
      }
    }
    return _Pos(
      board,
      parts.length < 2 || parts[1] == 'w',
      parts.length > 2 ? parts[2] : '-',
      parts.length > 3 ? parts[3] : '-',
      parts.length > 5 ? int.tryParse(parts[5]) ?? 1 : 1,
    );
  }

  String toFen() {
    final rows = <String>[];
    for (var r = 7; r >= 0; r--) {
      var row = '';
      var empty = 0;
      for (var f = 0; f < 8; f++) {
        final p = board[f + 8 * r];
        if (p == null) {
          empty++;
        } else {
          if (empty > 0) row += '$empty';
          empty = 0;
          row += p;
        }
      }
      if (empty > 0) row += '$empty';
      rows.add(row);
    }
    return '${rows.join('/')} ${whiteToMove ? 'w' : 'b'} ${castling.isEmpty ? '-' : castling} - 0 $fullmove';
  }

  static int idx(String sq) =>
      (sq.codeUnitAt(0) - 97) + 8 * (int.parse(sq[1]) - 1);
  static String sqName(int i) =>
      '${String.fromCharCode(97 + i % 8)}${i ~/ 8 + 1}';

  String? at(String sq) => board[idx(sq)];
  bool isColor(String p, bool white) =>
      white ? p.toUpperCase() == p : p.toLowerCase() == p;

  int captureValue(String uci) {
    final victim = at(uci.substring(2, 4));
    if (victim != null) return _value(victim);
    final mover = at(uci.substring(0, 2));
    if (mover?.toLowerCase() == 'p' && uci[0] != uci[2]) return 1;
    return 0;
  }

  _Pos play(String uci) {
    final b = List<String?>.of(board);
    final from = idx(uci.substring(0, 2));
    final to = idx(uci.substring(2, 4));
    var p = b[from];
    if (p == null) return this;
    final white = isColor(p, true);
    if (p.toLowerCase() == 'p' && b[to] == null && from % 8 != to % 8) {
      b[to + (white ? -8 : 8)] = null;
    }
    if (p.toLowerCase() == 'k' && (from - to).abs() == 2) {
      final rookFrom = to > from ? from + 3 : from - 4;
      final rookTo = to > from ? from + 1 : from - 1;
      b[rookTo] = b[rookFrom];
      b[rookFrom] = null;
    }
    if (uci.length > 4) p = white ? uci[4].toUpperCase() : uci[4].toLowerCase();
    b[to] = p;
    b[from] = null;
    var rights = castling;
    if (p.toLowerCase() == 'k') {
      rights = rights.replaceAll(white ? RegExp('[KQ]') : RegExp('[kq]'), '');
    }
    return _Pos(
      b,
      !whiteToMove,
      rights.isEmpty ? '-' : rights,
      '-',
      whiteToMove ? fullmove : fullmove + 1,
    );
  }

  String? kingSquare(bool white) {
    final k = white ? 'K' : 'k';
    final i = board.indexOf(k);
    return i < 0 ? null : sqName(i);
  }

  bool canCastle(bool white) => white
      ? castling.contains(RegExp('[KQ]'))
      : castling.contains(RegExp('[kq]'));

  int minorsHome(bool white) {
    final homes = white ? ['b1', 'c1', 'f1', 'g1'] : ['b8', 'c8', 'f8', 'g8'];
    return homes.where((s) {
      final p = at(s);
      return p != null && isColor(p, white) && 'nNbB'.contains(p);
    }).length;
  }

  static const _knight = [
    (1, 2),
    (2, 1),
    (2, -1),
    (1, -2),
    (-1, -2),
    (-2, -1),
    (-2, 1),
    (-1, 2),
  ];
  static const _king = [
    (1, 0),
    (1, 1),
    (0, 1),
    (-1, 1),
    (-1, 0),
    (-1, -1),
    (0, -1),
    (1, -1),
  ];
  static const _diag = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
  static const _ortho = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  static List<(int, int)> _rays(String p) => switch (p.toLowerCase()) {
    'b' => _diag,
    'r' => _ortho,
    'q' => [..._diag, ..._ortho],
    _ => const [],
  };

  /// Squares the piece on [sq] attacks (stops at the first blocker).
  List<String> attacksFrom(String sq) {
    final i = idx(sq);
    final p = board[i];
    if (p == null) return const [];
    final f = i % 8;
    final r = i ~/ 8;
    final out = <String>[];
    void add(int ff, int rr) {
      if (ff >= 0 && ff < 8 && rr >= 0 && rr < 8) out.add(sqName(ff + 8 * rr));
    }

    switch (p.toLowerCase()) {
      case 'p':
        final dir = isColor(p, true) ? 1 : -1;
        add(f - 1, r + dir);
        add(f + 1, r + dir);
      case 'n':
        for (final (df, dr) in _knight) {
          add(f + df, r + dr);
        }
      case 'k':
        for (final (df, dr) in _king) {
          add(f + df, r + dr);
        }
      default:
        for (final (df, dr) in _rays(p)) {
          var ff = f + df;
          var rr = r + dr;
          while (ff >= 0 && ff < 8 && rr >= 0 && rr < 8) {
            out.add(sqName(ff + 8 * rr));
            if (board[ff + 8 * rr] != null) break;
            ff += df;
            rr += dr;
          }
        }
    }
    return out;
  }

  /// Pieces of [white] attacking [sq].
  List<String> attackers(String sq, bool white) => [
    for (var i = 0; i < 64; i++)
      if (board[i] case final p? when isColor(p, white))
        if (attacksFrom(sqName(i)).contains(sq)) sqName(i),
  ];

  String? cheapestAttacker(String sq, bool white) {
    String? best;
    var bestV = 1 << 20;
    for (final a in attackers(sq, white)) {
      final v = _value(at(a));
      if (v < bestV) {
        bestV = v;
        best = a;
      }
    }
    return best;
  }

  /// Static exchange: what [white] nets by starting captures on [sq].
  int see(String sq, bool white) {
    final target = at(sq);
    if (target == null) return 0;
    final from = cheapestAttacker(sq, white);
    if (from == null) return 0;
    if (at(from)?.toLowerCase() == 'k' && attackers(sq, !white).isNotEmpty) {
      return 0;
    }
    final next = play('$from$sq');
    final gain = _value(target) - next.see(sq, !white);
    return gain > 0 ? gain : 0;
  }

  /// Best SEE gain available to [white] against any enemy piece.
  int bestGain(bool white) {
    var best = 0;
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p == null || isColor(p, white) || p.toLowerCase() == 'k') continue;
      final g = see(sqName(i), white);
      if (g > best) best = g;
    }
    return best;
  }

  String? mostValuableHanging(bool byWhite) {
    String? best;
    var bestGain = 0;
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p == null || isColor(p, byWhite) || p.toLowerCase() == 'k') continue;
      final g = see(sqName(i), byWhite);
      if (g > bestGain) {
        bestGain = g;
        best = sqName(i);
      }
    }
    return best;
  }

  /// (first, second) piece pairs along each ray of the slider on [sq].
  List<(String, String)> xrays(String sq) {
    final i = idx(sq);
    final p = board[i];
    if (p == null) return const [];
    final out = <(String, String)>[];
    for (final (df, dr) in _rays(p)) {
      var ff = i % 8 + df;
      var rr = i ~/ 8 + dr;
      String? first;
      while (ff >= 0 && ff < 8 && rr >= 0 && rr < 8) {
        final here = board[ff + 8 * rr];
        if (here != null) {
          if (first == null) {
            first = sqName(ff + 8 * rr);
          } else {
            out.add((first, sqName(ff + 8 * rr)));
            break;
          }
        }
        ff += df;
        rr += dr;
      }
    }
    return out;
  }

  Iterable<String> sliderSquares(bool white) sync* {
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p != null && isColor(p, white) && 'bBrRqQ'.contains(p)) {
        yield sqName(i);
      }
    }
  }

  bool nearKing(String sq, bool kingWhite) {
    final k = kingSquare(kingWhite);
    if (k == null) return false;
    final a = idx(sq);
    final b = idx(k);
    return ((a % 8) - (b % 8)).abs() <= 2 && ((a ~/ 8) - (b ~/ 8)).abs() <= 2;
  }

  /// Squares strictly between two squares on a line (empty if not aligned).
  static List<String> between(String a, String b) {
    final ia = idx(a);
    final ib = idx(b);
    final df = (ib % 8 - ia % 8).sign;
    final dr = (ib ~/ 8 - ia ~/ 8).sign;
    final lf = (ib % 8 - ia % 8).abs();
    final lr = (ib ~/ 8 - ia ~/ 8).abs();
    if (!(lf == 0 || lr == 0 || lf == lr)) return const [];
    final out = <String>[];
    var f = ia % 8 + df;
    var r = ia ~/ 8 + dr;
    while (f + 8 * r != ib) {
      out.add(sqName(f + 8 * r));
      f += df;
      r += dr;
    }
    return out;
  }
}

// ---------------------------------------------------------------- position

/// Static evaluation in centipawns from White's side: material, piece
/// placement, pawn structure, king safety, plus most of what the side to
/// move can win right now by exchange. About a millisecond; no search.
/// Remembered per position, so rescoring a whole game stays cheap.
int evaluateFen(String fen) {
  final hit = _evalMemo[fen];
  if (hit != null) return hit;
  if (_evalMemo.length >= _evalMemoSize) _evalMemo.remove(_evalMemo.keys.first);
  return _evalMemo[fen] = _evaluate(fen);
}

const _evalMemoSize = 4096;
final _evalMemo = <String, int>{};

int _evaluate(String fen) {
  final game = ch.Chess();
  if (!game.load(fen)) return 0;
  if (game.in_checkmate) return game.turn == ch.Color.WHITE ? -10000 : 10000;
  if (game.in_draw || game.in_stalemate) return 0;
  final pos = _Pos.fromFen(fen);
  var score = _staticScore(pos);
  final grab = pos.bestGain(pos.whiteToMove) * 80;
  score += pos.whiteToMove ? grab : -grab;
  return score;
}

const _cp = {'p': 100, 'n': 320, 'b': 330, 'r': 500, 'q': 900, 'k': 0};

int _staticScore(_Pos pos) {
  var score = 0;
  var nonPawn = 0;
  for (final p in pos.board) {
    if (p != null && !'pPkK'.contains(p)) nonPawn += _cp[p.toLowerCase()]!;
  }
  final endgame = nonPawn <= 2600;
  final pawnFiles = {true: List.filled(8, 0), false: List.filled(8, 0)};
  final pawns = {true: <int>[], false: <int>[]};
  final bishops = {true: 0, false: 0};

  for (var i = 0; i < 64; i++) {
    final p = pos.board[i];
    if (p == null) continue;
    final white = p.toUpperCase() == p;
    final sign = white ? 1 : -1;
    final f = i % 8;
    final r = i ~/ 8;
    final rel = white ? r : 7 - r;
    final center = 3.5 - ((f - 3.5).abs() + (r - 3.5).abs()) / 2;
    var v = _cp[p.toLowerCase()]!;
    switch (p.toLowerCase()) {
      case 'p':
        v += rel * (endgame ? 12 : 6) + (f >= 2 && f <= 5 && rel >= 3 ? 10 : 0);
        pawnFiles[white]![f]++;
        pawns[white]!.add(i);
      case 'n':
        v += (center * 10).round() - (rel == 0 ? 10 : 0);
      case 'b':
        v += (center * 6).round() - (rel == 0 ? 10 : 0);
        bishops[white] = bishops[white]! + 1;
      case 'r':
        if (rel == 6) v += 20;
      case 'q':
        if (!endgame && rel >= 3 && pos.fullmove < 10) v -= 15;
      case 'k':
        if (endgame) {
          v += (center * 12).round();
        } else {
          v += rel == 0 ? ((f <= 2 || f >= 6) ? 25 : 0) : -30 * rel;
          // Pawn shield in front of the king.
          for (final df in const [-1, 0, 1]) {
            final ff = f + df;
            final rr = r + (white ? 1 : -1);
            if (ff < 0 || ff > 7 || rr < 0 || rr > 7) continue;
            if (pos.board[ff + 8 * rr] == (white ? 'P' : 'p')) v += 10;
          }
        }
    }
    score += sign * v;
  }

  for (final white in const [true, false]) {
    final sign = white ? 1 : -1;
    final files = pawnFiles[white]!;
    final theirs = pawnFiles[!white]!;
    for (var f = 0; f < 8; f++) {
      if (files[f] > 1) score -= sign * 15 * (files[f] - 1);
      final isolated =
          files[f] > 0 &&
          (f == 0 || files[f - 1] == 0) &&
          (f == 7 || files[f + 1] == 0);
      if (isolated) score -= sign * 12;
    }
    for (final i in pawns[white]!) {
      final f = i % 8;
      final r = i ~/ 8;
      var passed = true;
      for (final j in pawns[!white]!) {
        final jf = j % 8;
        final jr = j ~/ 8;
        if ((jf - f).abs() <= 1 && (white ? jr > r : jr < r)) {
          passed = false;
          break;
        }
      }
      if (passed) {
        final rel = white ? r : 7 - r;
        score += sign * (10 + rel * rel * (endgame ? 6 : 3));
      }
    }
    if (bishops[white]! >= 2) score += sign * 30;
    for (var i = 0; i < 64; i++) {
      if (pos.board[i] != (white ? 'R' : 'r')) continue;
      final f = i % 8;
      if (files[f] == 0) score += sign * (theirs[f] == 0 ? 20 : 10);
    }
  }
  return score;
}

/// Material (in pawns) the side to move can win right now by exchange —
/// used to read material "after the dust settles" mid-exchange.
int pendingCaptureGain(String fen) {
  final pos = _Pos.fromFen(fen);
  return pos.bestGain(pos.whiteToMove);
}

/// Read-only attack maps over a FEN, for commentary. White pieces are
/// uppercase letters, as in FEN.
class BoardScan {
  BoardScan(String fen) : _p = _Pos.fromFen(fen);

  final _Pos _p;

  bool get whiteToMove => _p.whiteToMove;

  String? at(String sq) => _p.at(sq);

  bool isWhite(String piece) => _p.isColor(piece, true);

  /// Pieces of [white] attacking [sq].
  List<String> attackers(String sq, bool white) => _p.attackers(sq, white);

  /// Squares the piece on [sq] attacks.
  List<String> attacksFrom(String sq) => _p.attacksFrom(sq);

  /// What [white] nets by starting captures on [sq] (0 if nothing).
  int see(String sq, bool white) => _p.see(sq, white);

  String? kingSquare(bool white) => _p.kingSquare(white);

  /// Squares [sq]'s piece can move to: empty or holding an enemy piece.
  List<String> mobility(String sq) {
    final piece = at(sq);
    if (piece == null) return const [];
    final white = isWhite(piece);
    return [
      for (final t in attacksFrom(sq))
        if (at(t) == null || isWhite(at(t)!) != white) t,
    ];
  }

  /// Pieces of [ofWhite] (pawns excluded unless [pawns]) the other side
  /// wins material against by exchange, most valuable first.
  List<String> loose(bool ofWhite, {bool pawns = false}) {
    final out = <(String, int)>[];
    for (var i = 0; i < 64; i++) {
      final sq = _Pos.sqName(i);
      final p = _p.board[i];
      if (p == null || _p.isColor(p, !ofWhite) || p.toLowerCase() == 'k') {
        continue;
      }
      if (!pawns && p.toLowerCase() == 'p') continue;
      if (_p.see(sq, !ofWhite) > 0) out.add((sq, _value(p)));
    }
    out.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (sq, _) in out) sq];
  }

  /// Enemy pieces hitting the king of [kingWhite] or the squares around it.
  Set<String> kingPressure(bool kingWhite) {
    final k = _p.kingSquare(kingWhite);
    if (k == null) return const {};
    final zone = {k, ..._p.attacksFrom(k)};
    return {
      for (var i = 0; i < 64; i++)
        if (_p.board[i] case final p?
            when _p.isColor(p, !kingWhite) &&
                p.toLowerCase() != 'k' &&
                p.toLowerCase() != 'p' &&
                _p.attacksFrom(_Pos.sqName(i)).any(zone.contains))
          _Pos.sqName(i),
    };
  }

  static int value(String? piece) => _value(piece);
  static String name(String? piece) => _name(piece);
}
