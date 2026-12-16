import 'package:chess/chess.dart' as ch;

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/tactics/move_insight.dart';

/// A side of the board the plans talk about.
enum Wing {
  queenside(['a', 'b', 'c']),
  center(['d', 'e']),
  kingside(['f', 'g', 'h']);

  const Wing(this.files);
  final List<String> files;

  String get label => switch (this) {
    Wing.queenside => tr('queenside'),
    Wing.center => tr('center'),
    Wing.kingside => tr('kingside'),
  };

  /// "on the queenside", "in the center".
  String get where => switch (this) {
    Wing.queenside => tr('on the queenside'),
    Wing.center => tr('in the center'),
    Wing.kingside => tr('on the kingside'),
  };

  static Wing of(String sq) =>
      values.firstWhere((w) => w.files.contains(sq[0]));

  static Wing? byName(String? name) =>
      values.where((w) => w.name == name).firstOrNull;

  /// The wing across the board (the center pairs with the king's wing).
  Wing other({Wing? kingWing}) => switch (this) {
    Wing.queenside => Wing.kingside,
    Wing.kingside => Wing.queenside,
    Wing.center => kingWing == Wing.queenside ? Wing.kingside : Wing.queenside,
  };
}

/// What a bishop is worth, judged by its pawns and its diagonals.
///
/// Silman's color test comes first: own center pawns on the bishop's color
/// hem it in. But a bishop is only bad if that leaves it nothing to do: one
/// with a working diagonal (like the Dragon's on g7, raking the long
/// diagonal through their pieces and loose pawns) is [active], not bad. And
/// a bishop whose diagonals run into enemy pawns their own pawns protect is
/// "biting on granite" ([granite]): no prospects, whatever its color.
enum BishopKind {
  good,
  active,
  neutral,
  bad,
  granite;

  /// Good in play: good by color, or bad by color but active.
  bool get working => this == good || this == active;

  /// Bad in play: hemmed in by its own pawns, or biting on granite.
  bool get poor => this == bad || this == granite;
}

class BishopRead {
  const BishopRead(
    this.square,
    this.kind,
    this.sameColorCenter,
    this.room, {
    this.reach = 0,
    this.granite,
  });

  final String square;
  final BishopKind kind;

  /// Own c–f pawns standing on the bishop's color.
  final int sameColorCenter;

  /// Squares it can move to right now.
  final int room;

  /// Squares along its best forward diagonal before its own pawns or a
  /// protected enemy pawn stop it (pieces and loose pawns don't).
  final int reach;

  /// The pawn-protected enemy pawn it bites on, when [kind] is granite.
  final String? granite;

  bool get light => isLightSquare(square);
}

bool isLightSquare(String sq) =>
    (sq.codeUnitAt(0) - 97 + int.parse(sq[1])) % 2 == 0;

String _sq(int f, int r) => '${String.fromCharCode(97 + f)}$r';

const _longDiagonals = {
  'a1', 'b2', 'c3', 'd4', 'e5', 'f6', 'g7', 'h8', //
  'h1', 'g2', 'f3', 'e4', 'd5', 'c6', 'b7', 'a8',
};

/// Board facts from one side's point of view. Pseudo-legal and cheap: it
/// counts squares and pawns, it never searches moves.
class BoardReads {
  BoardReads(this.chess, {required this.white}) : scan = BoardScan(chess.fen);

  final ch.Chess chess;

  /// The side whose point of view "mine"/"theirs" takes.
  final bool white;
  final BoardScan scan;

  ch.Color colorOf(bool mine) =>
      (mine ? white : !white) ? ch.Color.WHITE : ch.Color.BLACK;

  /// Rank counted from [mine]'s side (1 = own back rank).
  int relRank(String sq, {required bool mine}) {
    final r = int.parse(sq[1]);
    return (mine ? white : !white) ? r : 9 - r;
  }

  static Iterable<String> get squares sync* {
    for (var f = 0; f < 8; f++) {
      for (var r = 1; r <= 8; r++) {
        yield _sq(f, r);
      }
    }
  }

  bool isType(String sq, ch.PieceType type, {required bool mine}) {
    final p = chess.get(sq);
    return p != null && p.type == type && p.color == colorOf(mine);
  }

  List<String> piecesOf(ch.PieceType type, {required bool mine}) => [
    for (final sq in squares)
      if (isType(sq, type, mine: mine)) sq,
  ];

  /// Knights, bishops, rooks and queens of one side.
  List<String> officers({required bool mine}) => [
    for (final t in const [
      ch.Chess.KNIGHT,
      ch.Chess.BISHOP,
      ch.Chess.ROOK,
      ch.Chess.QUEEN,
    ])
      ...piecesOf(t, mine: mine),
  ];

  int get officerCount =>
      officers(mine: true).length + officers(mine: false).length;

  String? king({required bool mine}) =>
      piecesOf(ch.Chess.KING, mine: mine).firstOrNull;

  bool get queensOff =>
      piecesOf(ch.Chess.QUEEN, mine: true).isEmpty &&
      piecesOf(ch.Chess.QUEEN, mine: false).isEmpty;

  // ------------------------------------------------------------------ space

  /// Squares in the other half of the board guarded by [mine]'s pawns: a
  /// quick space count in the spirit of Silman's "annexed territory".
  Set<String> spaceSquares({required bool mine}) {
    final side = mine ? white : !white;
    return {
      for (final p in piecesOf(ch.Chess.PAWN, mine: mine))
        for (final t in scan.attacksFrom(p))
          if (side ? int.parse(t[1]) >= 5 : int.parse(t[1]) <= 4) t,
    };
  }

  int space({required bool mine}) => spaceSquares(mine: mine).length;

  // ---------------------------------------------------------------- bishops

  int _centerPawnsOn({required bool light, required bool mine}) => [
    for (final sq in piecesOf(ch.Chess.PAWN, mine: mine))
      if ('cdef'.contains(sq[0]) && isLightSquare(sq) == light) sq,
  ].length;

  /// A forward diagonal reaching this far is a working diagonal.
  static const workingReach = 3;

  /// A protected enemy pawn with fewer free squares than this in front of
  /// a bishop with no working diagonal is granite.
  static const graniteReach = 3;

  List<BishopRead> bishops({required bool mine}) => [
    for (final sq in piecesOf(ch.Chess.BISHOP, mine: mine))
      () {
        final light = isLightSquare(sq);
        final same = _centerPawnsOn(light: light, mine: mine);
        final other = _centerPawnsOn(light: !light, mine: mine);
        final hemmed = same >= 2 && same > other;
        var reach = 0;
        String? granite;
        for (final ray in [_ray(sq, -1, mine: mine), _ray(sq, 1, mine: mine)]) {
          if (ray.reach > reach) reach = ray.reach;
          if (ray.granite != null && ray.reach < graniteReach) {
            granite ??= ray.granite;
          }
        }
        final working = reach >= workingReach;
        final kind = working
            ? (hemmed
                  ? BishopKind.active
                  : (same <= 1 && other >= same + 1
                        ? BishopKind.good
                        : BishopKind.neutral))
            : granite != null
            ? BishopKind.granite
            : hemmed
            ? BishopKind.bad
            : (same <= 1 && other >= same + 1
                  ? BishopKind.good
                  : BishopKind.neutral);
        return BishopRead(
          sq,
          kind,
          same,
          scan.mobility(sq).length,
          reach: reach,
          granite: kind == BishopKind.granite ? granite : null,
        );
      }(),
  ];

  /// The forward diagonal from [sq] toward file side [df]: how many squares
  /// the bishop's pressure runs before its own pawn (durable) or a pawn
  /// their pawns protect (granite) stops it. Pieces move and loose pawns can be
  /// won, so it sees through both.
  ({int reach, String? granite}) _ray(String sq, int df, {required bool mine}) {
    final up = (mine ? white : !white) ? 1 : -1;
    var f = sq.codeUnitAt(0) - 97 + df;
    var r = int.parse(sq[1]) + up;
    var reach = 0;
    while (f >= 0 && f < 8 && r >= 1 && r <= 8) {
      final s = _sq(f, r);
      if (isType(s, ch.Chess.PAWN, mine: mine)) break;
      if (isType(s, ch.Chess.PAWN, mine: !mine) &&
          hitters(
            s,
            byMine: !mine,
          ).any((a) => isType(a, ch.Chess.PAWN, mine: !mine))) {
        return (reach: reach, granite: s);
      }
      reach++;
      f += df;
      r += up;
    }
    return (reach: reach, granite: null);
  }

  static bool onLongDiagonal(String sq) => _longDiagonals.contains(sq);

  // ------------------------------------------------------------ pawn shapes

  /// Whether a pawn of [byMine] can ever attack [sq]: one stands on an
  /// adjacent file behind it (from that side's point of view).
  bool pawnCanEverHit(String sq, {required bool byMine}) {
    final f = sq.codeUnitAt(0) - 97;
    final rank = relRank(sq, mine: byMine);
    for (final df in const [-1, 1]) {
      final nf = f + df;
      if (nf < 0 || nf > 7) continue;
      for (var r = 1; r <= 8; r++) {
        final s = _sq(nf, r);
        if (isType(s, ch.Chess.PAWN, mine: byMine) &&
            relRank(s, mine: byMine) < rank) {
          return true;
        }
      }
    }
    return false;
  }

  /// Squares on [campMine]'s relative [ranks] that its own pawns can never
  /// cover: holes an enemy piece can settle on.
  List<String> holes({
    required bool campMine,
    List<int> ranks = const [3, 4],
    Iterable<String>? files,
  }) {
    final want = files?.toSet();
    return [
      for (final sq in squares)
        if ((want == null || want.contains(sq[0])) &&
            ranks.contains(relRank(sq, mine: campMine)) &&
            !pawnCanEverHit(sq, byMine: campMine))
          sq,
    ];
  }

  /// Outposts for [mine]: squares on relative ranks 4–6 their pawns can
  /// never attack and a pawn of [mine] guards (occupied or not).
  List<String> outposts({required bool mine}) => [
    for (final sq in squares)
      if ([4, 5, 6].contains(relRank(sq, mine: mine)) &&
          !pawnCanEverHit(sq, byMine: !mine) &&
          hitters(
            sq,
            byMine: mine,
          ).any((a) => isType(a, ch.Chess.PAWN, mine: mine)))
        sq,
  ];

  /// Pawns nose to nose on the c–f files: (white pawn, black pawn).
  List<(String, String)> lockedPairs() => [
    for (final f in 'cdef'.split(''))
      for (var r = 2; r <= 6; r++)
        if (chess.get('$f$r') case final w?
            when w.type == ch.Chess.PAWN && w.color == ch.Color.WHITE)
          if (chess.get('$f${r + 1}') case final b?
              when b.type == ch.Chess.PAWN && b.color == ch.Color.BLACK)
            ('$f$r', '$f${r + 1}'),
  ];

  /// Pawns of [mine] with no friendly pawn on an adjacent file.
  List<String> isolated({required bool mine}) {
    final pawns = piecesOf(ch.Chess.PAWN, mine: mine);
    final files = {for (final p in pawns) p.codeUnitAt(0)};
    return [
      for (final p in pawns)
        if (!files.contains(p.codeUnitAt(0) - 1) &&
            !files.contains(p.codeUnitAt(0) + 1))
          p,
    ];
  }

  /// Pawns of [mine] left behind their neighbors: every pawn beside them is
  /// further up the board (so none can ever defend them) and an enemy pawn
  /// already guards the square in front.
  List<String> backward({required bool mine}) {
    final pawns = piecesOf(ch.Chess.PAWN, mine: mine);
    final out = <String>[];
    for (final p in pawns) {
      final f = p.codeUnitAt(0);
      final rank = relRank(p, mine: mine);
      final neighbors = [
        for (final q in pawns)
          if ((q.codeUnitAt(0) - f).abs() == 1) relRank(q, mine: mine),
      ];
      if (neighbors.isEmpty || neighbors.any((r) => r <= rank)) continue;
      final stop = _ahead(p, mine: mine);
      if (stop == null) continue;
      final enemyPawnGuards = scan
          .attackers(stop, mine ? !white : white)
          .where((a) => scan.at(a)?.toLowerCase() == 'p');
      if (enemyPawnGuards.isNotEmpty) out.add(p);
    }
    return out;
  }

  /// Isolated and backward pawns of [mine]: the classic targets.
  List<String> weakPawns({required bool mine}) =>
      {...isolated(mine: mine), ...backward(mine: mine)}.toList();

  /// Pawns of [mine] that crossed the middle with no pawn able to back them
  /// up: overextended, they become targets.
  List<String> overextended({required bool mine}) => [
    for (final p in piecesOf(ch.Chess.PAWN, mine: mine))
      if (relRank(p, mine: mine) >= 5 && !pawnCanEverHit(p, byMine: mine)) p,
  ];

  /// The square straight in front of a pawn of [mine] (its stop square).
  String? _ahead(String sq, {required bool mine}) {
    final step = (mine ? white : !white) ? 1 : -1;
    final r = int.parse(sq[1]) + step;
    return r < 1 || r > 8 ? null : '${sq[0]}$r';
  }

  /// The blockade square in front of a pawn of [ofMine].
  String? stopSquare(String pawn, {required bool ofMine}) =>
      _ahead(pawn, mine: ofMine);

  /// Pawn contacts: (pawn of [mine], enemy pawn it hits).
  List<(String, String)> levers({required bool mine}) => [
    for (final p in piecesOf(ch.Chess.PAWN, mine: mine))
      for (final t in scan.attacksFrom(p))
        if (isType(t, ch.Chess.PAWN, mine: !mine)) (p, t),
  ];

  /// One-step pushes by [mine]'s pawns that would hit an enemy pawn: the
  /// breaks on offer. (push square, target pawns)
  List<(String, List<String>)> breakPushes({required bool mine}) {
    final out = <(String, List<String>)>[];
    final side = mine ? white : !white;
    for (final p in piecesOf(ch.Chess.PAWN, mine: mine)) {
      final to = _ahead(p, mine: mine);
      if (to == null || chess.get(to) != null) continue;
      final f = to.codeUnitAt(0) - 97;
      final r = int.parse(to[1]) + (side ? 1 : -1);
      if (r < 1 || r > 8) continue;
      final hits = [
        for (final df in const [-1, 1])
          if (f + df >= 0 && f + df <= 7)
            if (isType(_sq(f + df, r), ch.Chess.PAWN, mine: !mine))
              _sq(f + df, r),
      ];
      if (hits.isNotEmpty) out.add((to, hits));
    }
    return out;
  }

  /// The rear pawn of an enemy chain that no pawn of theirs defends — where
  /// Nimzowitsch says to strike.
  bool isChainBase(String pawn, {required bool ofMine}) {
    final side = ofMine ? white : !white;
    final defended = scan
        .attackers(pawn, side)
        .any((a) => scan.at(a)?.toLowerCase() == 'p');
    if (defended) return false;
    return scan
        .attacksFrom(pawn)
        .any((t) => isType(t, ch.Chess.PAWN, mine: ofMine));
  }

  // ------------------------------------------------------------- safety

  /// Officers of [mine] with no defender at all (loose pieces drop off).
  /// Pieces still at home on the back rank count only once attacked.
  List<String> undefended({required bool mine}) => [
    for (final sq in officers(mine: mine))
      if (hitters(sq, byMine: mine).isEmpty &&
          (relRank(sq, mine: mine) > 1 ||
              hitters(sq, byMine: !mine).isNotEmpty))
        sq,
  ];

  /// Pieces of [mine] the other side wins by exchange right now.
  List<String> hanging({required bool mine}) =>
      scan.loose(mine ? white : !white);

  /// Checking moves [byMine] has (from, to), legal ones only.
  List<(String, String)> checks({required bool byMine}) {
    final parts = chess.fen.split(' ');
    parts[1] = (byMine ? white : !white) ? 'w' : 'b';
    parts[3] = '-';
    final b = ch.Chess();
    if (!b.load(parts.join(' '), check_validity: false)) return const [];
    final out = <(String, String)>[];
    for (final m in b.generate_moves()) {
      b.make_move(m);
      if (b.in_check) out.add((m.fromAlgebraic, m.toAlgebraic));
      b.undo_move();
    }
    return out;
  }

  /// Checking moves [byMine]'s queen has (from, to).
  List<(String, String)> queenChecks({required bool byMine}) => [
    for (final c in checks(byMine: byMine))
      if (isType(c.$1, ch.Chess.QUEEN, mine: byMine)) c,
  ];

  /// Moves [byMine] has that fork two of the other side's pieces: the
  /// forker lands where it can't be won by exchange, and each target is the
  /// king, worth more than the forker, or undefended. Pawns don't count as
  /// targets.
  List<({String from, String to, List<String> targets})> forks({
    required bool byMine,
  }) {
    final side = byMine ? white : !white;
    final parts = chess.fen.split(' ');
    parts[1] = side ? 'w' : 'b';
    parts[3] = '-';
    final b = ch.Chess();
    if (!b.load(parts.join(' '), check_validity: false)) return const [];
    final out = <({String from, String to, List<String> targets})>[];
    for (final m in b.generate_moves()) {
      b.make_move(m);
      final after = BoardScan(b.fen);
      final to = m.toAlgebraic;
      final forker = after.at(to);
      if (forker != null && after.see(to, !side) <= 0) {
        final worth = BoardScan.value(forker);
        final targets = [
          for (final t in after.attacksFrom(to))
            if (after.at(t) case final p?
                when after.isWhite(p) != side &&
                    p.toLowerCase() != 'p' &&
                    (p.toLowerCase() == 'k' ||
                        BoardScan.value(p) > worth ||
                        after.attackers(t, !side).isEmpty))
              t,
        ];
        if (targets.length >= 2) {
          out.add((from: m.fromAlgebraic, to: to, targets: targets));
        }
      }
      b.undo_move();
    }
    return out;
  }

  /// Pieces of [mine] that are the only guard of two or more of [mine]'s
  /// attacked pieces (or pawns): a defender with two jobs.
  Map<String, List<String>> overloaded({required bool mine}) {
    final jobs = <String, List<String>>{};
    for (final sq in squares) {
      final p = chess.get(sq);
      if (p == null || p.color != colorOf(mine) || p.type == ch.Chess.KING) {
        continue;
      }
      if (hitters(sq, byMine: !mine).isEmpty) continue;
      final guards = hitters(sq, byMine: mine);
      if (guards.length == 1) (jobs[guards.first] ??= []).add(sq);
    }
    return {
      for (final e in jobs.entries)
        if (e.value.length >= 2) e.key: e.value,
    };
  }

  /// Rooks, bishops and queens of [byMine] lined up on [target] with at
  /// most one piece between (a pin or skewer in the making).
  List<String> linesTo(String target, {required bool byMine}) {
    final tf = target.codeUnitAt(0) - 97, tr = int.parse(target[1]);
    final targetType = chess.get(target)?.type;
    final out = <String>[];
    for (final sq in [
      ...piecesOf(ch.Chess.ROOK, mine: byMine),
      ...piecesOf(ch.Chess.BISHOP, mine: byMine),
      ...piecesOf(ch.Chess.QUEEN, mine: byMine),
    ]) {
      final type = chess.get(sq)!.type;
      if (type == ch.Chess.QUEEN && targetType == ch.Chess.QUEEN) continue;
      final f = sq.codeUnitAt(0) - 97, r = int.parse(sq[1]);
      final df = tf - f, dr = tr - r;
      final straight = df == 0 || dr == 0;
      final diagonal = df.abs() == dr.abs();
      final fits = switch (type) {
        ch.Chess.ROOK => straight,
        ch.Chess.BISHOP => diagonal,
        _ => straight || diagonal,
      };
      final steps = df.abs() > dr.abs() ? df.abs() : dr.abs();
      if (!fits || steps < 2) continue;
      var between = 0;
      for (var i = 1; i < steps; i++) {
        if (chess.get(_sq(f + df.sign * i, r + dr.sign * i)) != null) {
          between++;
        }
      }
      if (between <= 1) out.add(sq);
    }
    return out;
  }

  // -------------------------------------------------------- pawn shapes

  /// Groups of adjacent files holding pawns of [mine].
  int islands({required bool mine}) {
    final files = {
      for (final p in piecesOf(ch.Chess.PAWN, mine: mine)) p.codeUnitAt(0),
    };
    var n = 0;
    for (final f in files) {
      if (!files.contains(f - 1)) n++;
    }
    return n;
  }

  /// Pawns of [mine] standing behind another of theirs on the same file.
  List<String> doubled({required bool mine}) {
    final pawns = piecesOf(ch.Chess.PAWN, mine: mine);
    return [
      for (final p in pawns)
        if (pawns.any(
          (q) =>
              q[0] == p[0] && relRank(q, mine: mine) > relRank(p, mine: mine),
        ))
          p,
    ];
  }

  /// Pawn faults: extra islands plus isolated, doubled and backward pawns.
  int pawnFaults({required bool mine}) {
    final isl = islands(mine: mine);
    return (isl > 1 ? isl - 1 : 0) +
        isolated(mine: mine).length +
        doubled(mine: mine).length +
        backward(mine: mine).length;
  }

  /// Pawns of [mine] on the queenside (a–d) and kingside (e–h).
  (int, int) pawnSides({required bool mine}) {
    final pawns = piecesOf(ch.Chess.PAWN, mine: mine);
    final q = pawns.where((p) => 'abcd'.contains(p[0])).length;
    return (q, pawns.length - q);
  }

  // -------------------------------------------------------------- pressure

  /// [mine]'s camp on [wing]: those files, relative ranks 1–3.
  Set<String> camp(Wing wing, {required bool mine}) => {
    for (final f in wing.files)
      for (final r in const [1, 2, 3])
        '$f${(mine ? white : !white) ? r : 9 - r}',
  };

  /// Officers of [byMine] hitting any square of [zone].
  List<String> aimedAt(Set<String> zone, {required bool byMine}) => [
    for (final sq in officers(mine: byMine))
      if (scan.attacksFrom(sq).any(zone.contains)) sq,
  ];

  /// Files with no pawn of [mine] (open, or half-open for that side).
  Set<String> filesFor({required bool mine}) => {
    for (final f in 'abcdefgh'.split(''))
      if (![for (var r = 1; r <= 8; r++) '$f$r']
          .any((s) => isType(s, ch.Chess.PAWN, mine: mine)))
        f,
  };

  /// Rooks and queens of [mine] on [file].
  List<String> heavyOn(String file, {required bool mine}) => [
    for (var r = 1; r <= 8; r++)
      if (isType('$file$r', ch.Chess.ROOK, mine: mine) ||
          isType('$file$r', ch.Chess.QUEEN, mine: mine))
        '$file$r',
  ];

  /// Pieces of [byMine] (pawns and king included) hitting [sq].
  List<String> hitters(String sq, {required bool byMine}) =>
      scan.attackers(sq, byMine ? white : !white);

  /// The king of [mine] sits on a wing near its home rank (castled, or
  /// tucked one step up).
  bool kingTucked({required bool mine}) {
    final k = king(mine: mine);
    return k != null && relRank(k, mine: mine) <= 2 && 'abcfgh'.contains(k[0]);
  }

  /// The king's pawn shield of [mine] (three files around a castled king).
  List<String> shieldFiles({required bool mine}) {
    final k = king(mine: mine);
    if (k == null) return const [];
    final f = k.codeUnitAt(0) - 97;
    return [
      for (var d = -1; d <= 1; d++)
        if (f + d >= 0 && f + d <= 7) String.fromCharCode(97 + f + d),
    ];
  }

  /// Shield files with no pawn of [mine] one or two steps in front of the
  /// king (one step up, like h3, still counts as a shield).
  int shieldMoved({required bool mine}) {
    final k = king(mine: mine);
    if (k == null) return 0;
    final base = relRank(k, mine: mine);
    bool covered(String f) => [for (var r = 1; r <= 8; r++) '$f$r'].any((sq) {
      if (!isType(sq, ch.Chess.PAWN, mine: mine)) return false;
      final d = relRank(sq, mine: mine) - base;
      return d == 1 || d == 2;
    });
    return shieldFiles(mine: mine).where((f) => !covered(f)).length;
  }

  /// The shield pawns of [mine] still in place.
  List<String> shieldPawns({required bool mine}) {
    final k = king(mine: mine);
    if (k == null) return const [];
    final base = relRank(k, mine: mine);
    return [
      for (final f in shieldFiles(mine: mine))
        for (var r = 1; r <= 8; r++)
          if (isType('$f$r', ch.Chess.PAWN, mine: mine) &&
              [1, 2].contains(relRank('$f$r', mine: mine) - base))
            '$f$r',
    ];
  }

  bool castled({required bool mine}) {
    final k = king(mine: mine);
    if (k == null) return false;
    return relRank(k, mine: mine) == 1 && 'abcgh'.contains(k[0]);
  }

  /// Steps (diagonals count once) from [sq] to the nearest center square.
  static int stepsToCenter(String sq) => const ['d4', 'e4', 'd5', 'e5']
      .map(
        (t) => [
          (sq.codeUnitAt(0) - t.codeUnitAt(0)).abs(),
          (int.parse(sq[1]) - int.parse(t[1])).abs(),
        ].reduce((a, b) => a > b ? a : b),
      )
      .reduce((a, b) => a < b ? a : b);

  /// Passed pawns of [mine].
  List<String> passers({required bool mine}) => [
    for (final p in piecesOf(ch.Chess.PAWN, mine: mine))
      if (_passed(p, mine: mine)) p,
  ];

  bool _passed(String p, {required bool mine}) {
    final f = p.codeUnitAt(0) - 97;
    final rank = relRank(p, mine: mine);
    for (final df in const [-1, 0, 1]) {
      final nf = f + df;
      if (nf < 0 || nf > 7) continue;
      for (var r = 1; r <= 8; r++) {
        final s = _sq(nf, r);
        if (isType(s, ch.Chess.PAWN, mine: !mine) &&
            relRank(s, mine: mine) > rank) {
          return false;
        }
      }
    }
    return true;
  }

  /// Knights and bishops of [mine] with at most [maxRoom] squares to go to,
  /// worst first.
  List<(String, int)> stuckMinors({required bool mine, int maxRoom = 1}) {
    final out = [
      for (final t in const [ch.Chess.BISHOP, ch.Chess.KNIGHT])
        for (final sq in piecesOf(t, mine: mine))
          (sq, scan.mobility(sq).length),
    ].where((e) => e.$2 <= maxRoom).toList();
    out.sort((a, b) => a.$2.compareTo(b.$2));
    return out;
  }

  /// "knight", "bishop", … for the piece on [sq].
  String nameAt(String sq) => switch (chess.get(sq)?.type) {
    ch.Chess.KNIGHT => tr('knight'),
    ch.Chess.BISHOP => tr('bishop'),
    ch.Chess.ROOK => tr('rook'),
    ch.Chess.QUEEN => tr('queen'),
    ch.Chess.KING => tr('king'),
    _ => tr('pawn'),
  };
}
