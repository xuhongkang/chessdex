import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/board_lines.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/board_reads.dart';
import 'package:chessdex/objectives/pawn_structures.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

/// Reads objectives off the live board: whether each is awake, what the board
/// says about its quick check, and which tasks its branch arms right now.
///
/// Everything here counts pawns, squares and attackers. It never searches
/// moves or names a best move: the tasks are training goals, not advice.

/// [open]/[done] for goals, [ok]/[alert] for watches.
enum TaskStatus { open, done, ok, alert }

class LiveTask {
  const LiveTask(
    this.id,
    this.key,
    this.text,
    this.status, {
    this.squares = const {},
    this.arrows = const [],
  });

  final TaskId id;

  /// Identity across refreshes ("occupyOutpost", "hitBackward:d6").
  final String key;
  final String text;
  final TaskStatus status;
  final Set<String> squares;
  final List<BoardArrow> arrows;

  bool get done => status == TaskStatus.done;
  bool get watch => id.kind == TaskKind.watch;
}

/// What the board says about a quick check: the option it matches (null
/// when the position is in between) and the facts behind it.
class BoardRead {
  const BoardRead(this.answer, this.facts, {this.squares = const {}});

  final String? answer;
  final String facts;
  final Set<String> squares;

  /// Null when either side has no clear answer.
  bool? agrees(String? read) =>
      answer == null || read == null ? null : answer == read;
}

/// Per-objective scratch space for tasks that need to remember the moment
/// they armed (a piece count, a target square).
typedef TaskMemory = Map<String, Object?>;

class ObjectiveContext {
  ObjectiveContext({
    required this.chess,
    required this.h,
    required this.playerIsWhite,
    required this.phase,
    this.plies = 0,
    this.settledDelta = 0,
    this.level = CoachLevel.club,
    this.trap,
    this.uciMoves = const [],
  }) : r = BoardReads(chess, white: playerIsWhite);

  final ch.Chess chess;
  final PositionHeuristics h;
  final bool playerIsWhite;
  final GamePhase phase;
  final int plies;
  final int settledDelta;
  final CoachLevel level;

  /// A book trap that threatens the player's side.
  final OpeningTrap? trap;

  /// The game's moves so far (tempo reads need the history, not just the
  /// position).
  final List<String> uciMoves;
  final BoardReads r;

  ch.Color get me => playerIsWhite ? ch.Color.WHITE : ch.Color.BLACK;
  ch.Color get them => playerIsWhite ? ch.Color.BLACK : ch.Color.WHITE;
  int get developed => h.minorsDevelopedFor(playerIsWhite);
  int get theirDeveloped => h.minorsDevelopedFor(!playerIsWhite);

  /// How big a flaw of theirs must be to count: strong opponents leave
  /// smaller ones, so higher levels ask for more.
  int get flawBar => level == CoachLevel.advanced ? 2 : 1;
}

/// Knights, bishops and queens of [mine] moved more than once, with their
/// move count, most moved first.
List<(String, int)> repeatMoves(ObjectiveContext x, {required bool mine}) {
  final moves = x.uciMoves;
  final sideWhite = mine == x.playerIsWhite;
  final lastByWhite = x.chess.turn == ch.Color.BLACK;
  final counts = <String, int>{};
  for (final (i, m) in moves.indexed) {
    if (m.length < 4) continue;
    final byWhite = (moves.length - 1 - i).isEven == lastByWhite;
    final from = m.substring(0, 2), to = m.substring(2, 4);
    if (byWhite == sideWhite) {
      counts[to] = (counts.remove(from) ?? 0) + 1;
    } else {
      counts.remove(to);
    }
  }
  final out = [
    for (final MapEntry(key: sq, value: n) in counts.entries)
      if (n >= 2 &&
          (x.r.isType(sq, ch.Chess.KNIGHT, mine: mine) ||
              x.r.isType(sq, ch.Chess.BISHOP, mine: mine) ||
              x.r.isType(sq, ch.Chess.QUEEN, mine: mine)))
        (sq, n),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

/// King steps between two squares.
int squareDistance(String a, String b) {
  final df = (a.codeUnitAt(0) - b.codeUnitAt(0)).abs();
  final dr = (a.codeUnitAt(1) - b.codeUnitAt(1)).abs();
  return df > dr ? df : dr;
}

Iterable<String> _around(String sq) sync* {
  final f = sq.codeUnitAt(0), r = sq.codeUnitAt(1);
  for (var df = -1; df <= 1; df++) {
    for (var dr = -1; dr <= 1; dr++) {
      if (df == 0 && dr == 0) continue;
      final nf = f + df, nr = r + dr;
      if (nf < 97 || nf > 104 || nr < 49 || nr > 56) continue;
      yield String.fromCharCodes([nf, nr]);
    }
  }
}

/// Mating force against a lone king.
enum MateKind {
  ladder('two heavy pieces'),
  queen('queen'),
  rook('rook'),
  bishops('two bishops'),
  bishopKnight('bishop and knight');

  const MateKind(this.label);
  final String label;
}

/// The mate the player is playing for: their king stands alone (no
/// pieces, no pawns) and the player has mating material.
MateKind? mateKind(ObjectiveContext x) {
  final r = x.r;
  if (r.officers(mine: false).isNotEmpty ||
      r.piecesOf(ch.Chess.PAWN, mine: false).isNotEmpty) {
    return null;
  }
  final heavy =
      r.piecesOf(ch.Chess.QUEEN, mine: true).length +
      r.piecesOf(ch.Chess.ROOK, mine: true).length;
  final bishops = r.bishops(mine: true);
  if (heavy >= 2) return MateKind.ladder;
  if (r.piecesOf(ch.Chess.QUEEN, mine: true).isNotEmpty) return MateKind.queen;
  if (heavy == 1) return MateKind.rook;
  if (bishops.any((b) => b.light) && bishops.any((b) => !b.light)) {
    return MateKind.bishops;
  }
  if (bishops.isNotEmpty &&
      r.piecesOf(ch.Chess.KNIGHT, mine: true).isNotEmpty) {
    return MateKind.bishopKnight;
  }
  return null;
}

/// Squares their lone king can reach without crossing a square the player
/// hits.
Set<String> kingBox(ObjectiveContext x) {
  final r = x.r;
  final k = r.king(mine: false);
  if (k == null) return const {};
  final seen = <String>{k};
  final queue = [k];
  while (queue.isNotEmpty) {
    for (final n in _around(queue.removeLast())) {
      if (seen.contains(n)) continue;
      final p = x.chess.get(n);
      if (p != null && p.color == x.me) continue;
      if (r.hitters(n, byMine: true).isNotEmpty) continue;
      seen.add(n);
      queue.add(n);
    }
  }
  return seen..remove(k);
}

// ----------------------------------------------------------------- waking

bool objectiveAwake(Lens c, ObjectiveContext x) {
  final settled =
      x.phase != GamePhase.opening ||
      x.developed >= 3 ||
      x.r.castled(mine: true);
  return switch (c) {
    Lens.fundamentals => true,
    Lens.pieceSafety => x.plies >= 2,
    Lens.coordination || Lens.pawnStructure => settled,
    Lens.initiative => x.phase != GamePhase.endgame && x.plies >= 4,
    Lens.advantage => x.phase != GamePhase.opening,
    Lens.maneuvering => settled,
    Lens.space => settled && x.phase != GamePhase.endgame,
    Lens.attacking || Lens.defending =>
      x.phase == GamePhase.middlegame ||
          (x.phase == GamePhase.opening &&
              x.developed >= 3 &&
              x.h.kingSafeFor(x.playerIsWhite)),
    Lens.endgame => x.phase == GamePhase.endgame,
    Lens.counterplay => x.plies >= 4,
  };
}

String sleepNote(Lens c, ObjectiveContext x) {
  final endgame = x.phase == GamePhase.endgame;
  return switch (c) {
    Lens.fundamentals =>
      'The endgame has its own rules: the king comes out to fight.',
    Lens.pieceSafety => 'Wakes after the first moves.',
    Lens.coordination ||
    Lens.pawnStructure ||
    Lens.maneuvering => 'Wakes once three minor pieces are out.',
    Lens.initiative =>
      endgame
          ? 'In the endgame the initiative is king activity and passers.'
          : 'Wakes after the first moves.',
    Lens.advantage => 'Wakes once the opening is over.',
    Lens.space =>
      endgame
          ? 'Space matters less once the pieces are off.'
          : 'Wakes once three minor pieces are out.',
    Lens.attacking || Lens.defending =>
      endgame
          ? 'In the endgame, attack and defense turn into king and pawn play.'
          : 'Wakes once your pieces are out and your king is safe.',
    Lens.endgame => 'Wakes when the endgame starts.',
    Lens.counterplay => 'Wakes after the first moves.',
  };
}

/// Whether the quick check makes sense to ask right now.
bool checkRelevant(Lens c, ObjectiveContext x) {
  if (!objectiveAwake(c, x)) return false;
  return switch (c) {
    Lens.fundamentals =>
      x.phase == GamePhase.opening &&
          x.h.canCastleFor(x.playerIsWhite) &&
          !x.r.castled(mine: true) &&
          x.developed >= 1,
    Lens.endgame => mateKind(x) == null,
    _ => true,
  };
}

/// Why a first quick check comes up now (shown above it).
String firstAskReason(Lens c) => switch (c) {
  Lens.fundamentals => 'Pieces are coming out: plan the king\'s home.',
  Lens.pieceSafety => 'Before you move: what did that move change?',
  Lens.coordination => 'Your pieces are out. Make them work together.',
  Lens.pawnStructure => 'The pawn skeleton has formed.',
  Lens.initiative => 'The first moves decide who sets the pace.',
  Lens.advantage => 'The opening is over: take stock.',
  Lens.maneuvering => 'The structure is taking shape.',
  Lens.space => 'The pawns have staked out territory.',
  Lens.attacking => 'Your pieces are out. Pick a target.',
  Lens.defending => 'Before your next plan: what do they want?',
  Lens.endgame => 'The endgame has started.',
  Lens.counterplay => 'Their first moves are out: what did they give up?',
};

// ------------------------------------------------------------ board reads

String _list(Iterable<String> xs, {String none = 'none'}) =>
    xs.isEmpty ? none : xs.join(', ');

BoardRead readBoard(Lens c, ObjectiveContext x) => switch (c) {
  Lens.fundamentals => _readKing(x),
  Lens.pieceSafety => _readThreat(x),
  Lens.coordination => _readGather(x),
  Lens.pawnStructure => _readPawns(x),
  Lens.initiative => _readInitiative(x),
  Lens.advantage => _readMaterial(x),
  Lens.maneuvering => _readStructure(x),
  Lens.space => _readSpace(x),
  Lens.attacking => _readAttack(x),
  Lens.defending => _readThreats(x),
  Lens.endgame => _readEnding(x),
  Lens.counterplay => _readFlaws(x),
};

String _pieceList(BoardReads r, Iterable<String> sqs) =>
    _list([for (final sq in sqs) '${r.nameAt(sq)} $sq']);

BoardRead _readThreat(ObjectiveContext x) {
  final r = x.r;
  final hang = r.hanging(mine: true);
  final checks = r.checks(byMine: false);
  final pressure = r.scan.kingPressure(x.playerIsWhite);
  final answer = hang.isNotEmpty
      ? 'piece'
      : (checks.isNotEmpty || pressure.length >= 2 ? 'king' : 'nothing');
  return BoardRead(
    answer,
    'They can win: ${_pieceList(r, hang)} · their checks: ${checks.length} · '
    'pieces on your king: ${pressure.length}',
    squares: {...hang, for (final (a, _) in checks) a, ...pressure},
  );
}

BoardRead _readGather(ObjectiveContext x) {
  final aimed = _aimedByWing(x, mine: true);
  final best = Wing.values.reduce(
    (a, b) => aimed[b]!.length > aimed[a]!.length ? b : a,
  );
  return BoardRead(
    aimed[best]!.isEmpty ? null : best.name,
    'Your pieces aimed at their camp: '
    '${[for (final w in Wing.values) '${w.label} ${aimed[w]!.length}'].join(', ')}',
    squares: aimed[best]!.toSet(),
  );
}

BoardRead _readPawns(ObjectiveContext x) {
  final r = x.r;
  String faults(bool mine) =>
      '${r.islands(mine: mine)} islands, ${r.isolated(mine: mine).length} '
      'isolated, ${r.doubled(mine: mine).length} doubled, '
      '${r.backward(mine: mine).length} backward';
  final mine = r.pawnFaults(mine: true);
  final theirs = r.pawnFaults(mine: false);
  final answer = theirs - mine >= 2
      ? 'better'
      : (mine - theirs >= 2 ? 'worse' : 'even');
  return BoardRead(
    answer,
    'You: ${faults(true)} · them: ${faults(false)}',
    squares: {
      ...r.weakPawns(mine: true),
      ...r.doubled(mine: true),
      ...r.weakPawns(mine: false),
    },
  );
}

BoardRead _readInitiative(ObjectiveContext x) {
  final r = x.r;
  final lead = x.developed - x.h.minorsDevelopedFor(!x.playerIsWhite);
  final mine = r.hanging(mine: false);
  final theirs = r.hanging(mine: true);
  final answer = lead >= 2 || (mine.isNotEmpty && theirs.isEmpty)
      ? 'mine'
      : (lead <= -2 || (theirs.isNotEmpty && mine.isEmpty) ? 'theirs' : 'none');
  return BoardRead(
    answer,
    'Development: you ${x.developed}, them '
    '${x.h.minorsDevelopedFor(!x.playerIsWhite)} · you threaten '
    '${_pieceList(r, mine)} · they threaten ${_pieceList(r, theirs)}',
    squares: {...mine, ...theirs},
  );
}

BoardRead _readMaterial(ObjectiveContext x) {
  final d = x.settledDelta;
  return BoardRead(
    d >= 2 ? 'ahead' : (d <= -2 ? 'behind' : 'even'),
    d == 0
        ? 'Material is level'
        : 'Material: you are ${d > 0 ? 'up' : 'down'} ${d.abs()}',
  );
}

typedef _CastleSide = ({bool clear, int moved, int aimed, Set<String> squares});

BoardRead _readKing(ObjectiveContext x) {
  final r = x.r;
  final rank = x.playerIsWhite ? '1' : '8';
  final cover = x.playerIsWhite ? '2' : '7';
  final rights = x.chess.fen.split(' ')[2];
  _CastleSide side(List<String> between, List<String> pawns) {
    final blockers = [
      for (final f in between)
        if (x.chess.get('$f$rank') != null) '$f$rank',
    ];
    final moved = [
      for (final f in pawns)
        if (!r.isType('$f$cover', ch.Chess.PAWN, mine: true)) '$f$cover',
    ];
    final zone = {
      for (final f in pawns) ...['$f$rank', '$f$cover'],
    };
    final aimed = r.aimedAt(zone, byMine: false);
    return (
      clear: blockers.isEmpty,
      moved: moved.length,
      aimed: aimed.length,
      squares: {...blockers, ...moved, ...aimed},
    );
  }

  final short = side(const ['f', 'g'], const ['f', 'g', 'h']);
  final long = side(const ['b', 'c', 'd'], const ['a', 'b', 'c']);
  final canShort = rights.contains(x.playerIsWhite ? 'K' : 'k');
  final canLong = rights.contains(x.playerIsWhite ? 'Q' : 'q');
  String fact(String name, bool can, _CastleSide s) => !can
      ? '$name: no right'
      : '$name: ${s.clear ? 'path clear' : 'pieces in the way'}, '
            '${s.moved == 0 ? 'cover intact' : '${s.moved} cover pawn moved'}'
            '${s.aimed > 0 ? ', ${s.aimed} enemy aimed' : ''}';
  bool good(bool can, _CastleSide s) => can && s.moved == 0 && s.aimed <= 1;
  final answer = good(canShort, short)
      ? 'short'
      : (good(canLong, long) ? 'long' : null);
  return BoardRead(
    answer,
    '${fact('Short', canShort, short)} · ${fact('Long', canLong, long)}',
    squares: {...short.squares, ...long.squares},
  );
}

BoardRead _readStructure(ObjectiveContext x) {
  final locked = x.r.lockedPairs();
  final open = x.h.openFiles;
  final central = open.any((f) => f == 'd' || f == 'e');
  final answer = locked.isNotEmpty && open.length <= 1
      ? 'closed'
      : (open.length >= 2 || central ? 'open' : 'semi');
  return BoardRead(
    answer,
    'Locked pawns: ${_list([for (final (a, b) in locked) '$a/$b'])} · '
    'open files: ${_list(open)}',
    squares: {
      for (final (a, b) in locked) ...[a, b],
      for (final f in open)
        for (var rank = 1; rank <= 8; rank++) '$f$rank',
    },
  );
}

BoardRead _readSpace(ObjectiveContext x) {
  final mine = x.r.space(mine: true);
  final theirs = x.r.space(mine: false);
  final answer = mine - theirs >= 2
      ? 'more'
      : (theirs - mine >= 2 ? 'less' : 'even');
  return BoardRead(
    answer,
    'Squares your pawns guard in their half: you $mine, them $theirs',
    squares: x.r.spaceSquares(mine: true),
  );
}

Map<Wing, List<String>> _aimedByWing(
  ObjectiveContext x, {
  required bool mine,
}) => {
  for (final w in Wing.values)
    w: x.r.aimedAt(x.r.camp(w, mine: !mine), byMine: mine),
};

BoardRead _readAttack(ObjectiveContext x) {
  final king = x.r.king(mine: false);
  final aimed = _aimedByWing(x, mine: true);
  final wing = king == null
      ? null
      : (x.r.castled(mine: false) ? Wing.of(king) : Wing.center);
  return BoardRead(
    wing?.name,
    'Their king: ${king ?? '?'} · your pieces aimed: '
    '${[for (final w in Wing.values) '${w.label} ${aimed[w]!.length}'].join(', ')}',
    squares: {?king, ...aimed[wing]?.toSet() ?? const <String>{}},
  );
}

BoardRead _readThreats(ObjectiveContext x) {
  final aimed = _aimedByWing(x, mine: false);
  final theirFiles = x.r.filesFor(mine: false);
  int weight(Wing w) =>
      aimed[w]!.length +
      [
        for (final f in w.files)
          if (theirFiles.contains(f) && x.r.heavyOn(f, mine: false).isNotEmpty)
            f,
      ].length;
  final best = Wing.values.reduce((a, b) => weight(b) > weight(a) ? b : a);
  final answer = weight(best) >= 2 ? best.name : 'quiet';
  return BoardRead(
    answer,
    'Their pieces aimed at your camp: '
    '${[for (final w in Wing.values) '${w.label} ${aimed[w]!.length}'].join(', ')}',
    squares: {for (final l in aimed.values) ...l},
  );
}

BoardRead _readEnding(ObjectiveContext x) {
  final r = x.r;
  final mate = mateKind(x);
  final tk = r.king(mine: false);
  if (mate != null) {
    final box = kingBox(x);
    return BoardRead(
      'mate',
      'Their king stands alone against your ${mate.label} · its box: '
          '${box.length} squares',
      squares: {?tk, ...box},
    );
  }
  final mine = r.passers(mine: true);
  final theirs = r.passers(mine: false);
  final k = r.king(mine: true);
  final steps = k == null ? 0 : BoardReads.stepsToCenter(k);
  final theirSteps = tk == null ? 0 : BoardReads.stepsToCenter(tk);
  final d = x.settledDelta;
  return BoardRead(
    d >= 2 ? 'winning' : (d <= -2 ? 'holding' : 'level'),
    '${d == 0 ? 'Material is level' : 'Material: you are ${d > 0 ? 'up' : 'down'} ${d.abs()}'} · '
    'kings to the center: you $steps, them $theirSteps · passers: you '
    '${_list(mine)}, them ${_list(theirs)}',
    squares: {...mine, ...theirs},
  );
}

/// Their queen out before their minor pieces (opening only).
String? _earlyQueen(ObjectiveContext x) {
  if (x.phase != GamePhase.opening || x.theirDeveloped > 2) return null;
  final q = x.r.piecesOf(ch.Chess.QUEEN, mine: false).firstOrNull;
  return q == null || q == _rel(x, 'd8') ? null : q;
}

/// Their king stuck in the center: uncastled on the d- or e-file once
/// castling should have happened, or without the right to castle.
bool _kingStuck(ObjectiveContext x) {
  final r = x.r;
  final k = r.king(mine: false);
  if (k == null || r.castled(mine: false) || !'de'.contains(k[0])) {
    return false;
  }
  return x.plies >= 16 || !x.h.canCastleFor(!x.playerIsWhite);
}

BoardRead _readFlaws(ObjectiveContext x) {
  final r = x.r;
  final bar = x.flawBar;
  final opening = x.phase == GamePhase.opening;
  final endgame = x.phase == GamePhase.endgame;
  final loose = {
    ...r.hanging(mine: false),
    if (bar == 1) ...r.undefended(mine: false),
  }.toList();
  final pressure = r.scan.kingPressure(!x.playerIsWhite);
  final king = r.king(mine: false);
  final kingFlaw = !endgame && (_kingStuck(x) || pressure.length >= bar + 1);
  final repeats = repeatMoves(x, mine: false);
  final queen = _earlyQueen(x);
  final lead = x.developed - x.theirDeveloped;
  final tempoFlaw =
      opening && (repeats.isNotEmpty || queen != null || lead >= bar);
  final islands = (r.islands(mine: true), r.islands(mine: false));
  final faults = (r.pawnFaults(mine: true), r.pawnFaults(mine: false));
  final pawnFlaw =
      faults.$2 - faults.$1 >= bar || islands.$2 - islands.$1 >= bar;
  final answer = loose.isNotEmpty
      ? 'pieces'
      : kingFlaw
      ? 'king'
      : tempoFlaw
      ? 'tempo'
      : pawnFlaw
      ? 'pawns'
      : null;
  final weak = {...r.weakPawns(mine: false), ...r.doubled(mine: false)};
  return BoardRead(
    answer,
    [
      'Loose: ${_pieceList(r, loose)}',
      if (opening)
        'development: you ${x.developed}, them ${x.theirDeveloped}'
            '${repeats.isEmpty ? '' : ', their ${r.nameAt(repeats.first.$1)} moved ${repeats.first.$2} times'}',
      if (!endgame && king != null)
        'their king: $king${r.castled(mine: false) ? ' (castled)' : ''}, '
            '${pressure.length} of yours on it',
      'pawn islands: you ${islands.$1}, them ${islands.$2}',
      'their weak pawns: ${_list(weak)}',
    ].join(' · '),
    squares: {...loose, ...weak, ?queen, if (kingFlaw) ?king},
  );
}

// --------------------------------------------------------------- branches

/// The branch an objective follows: the player's read, else the board's.
String branchFor(Lens c, ObjectiveContext x, String? read, BoardRead board) {
  final ids = c.def.branches.map((b) => b.id).toSet();
  if (c == Lens.fundamentals) {
    if (x.phase == GamePhase.endgame) return 'ending';
    return x.phase == GamePhase.opening && !x.r.castled(mine: true)
        ? 'develop'
        : 'shelter';
  }
  if (c == Lens.endgame && mateKind(x) != null) return 'mate';
  // A named structure's plan lasts only while the structure does.
  final stale =
      c == Lens.pawnStructure &&
      structureBranches.contains(read) &&
      readStructure(x.r)?.branch != read;
  if (read != null && ids.contains(read) && !stale) return read;
  if (board.answer != null && ids.contains(board.answer)) return board.answer!;
  return switch (c) {
    Lens.maneuvering =>
      x.h.character == PositionCharacter.closed ? 'closed' : 'open',
    Lens.space => 'even',
    Lens.coordination => 'center',
    Lens.attacking => 'kingside',
    Lens.defending => 'quiet',
    Lens.counterplay => 'nothing',
    _ => c.def.branches.first.id,
  };
}

// ------------------------------------------------------------------ tasks

/// Live tasks for [c] on [branch], in the branch's priority order. [read] is
/// the player's latest quick-check answer (the king read for fundamentals).
List<LiveTask> tasksFor(
  Lens c,
  String branch,
  ObjectiveContext x,
  TaskMemory mem, {
  String? read,
}) {
  final out = <LiveTask>[];
  final def = c.def.branch(branch);
  final ids = switch (x.phase) {
    GamePhase.opening when def.opening.isNotEmpty => def.opening,
    GamePhase.endgame when def.endgame.isNotEmpty => def.endgame,
    _ => def.tasks,
  };
  for (final id in ids) {
    final t = _task(id, c, branch, x, mem, read);
    if (t != null) out.add(t);
  }
  return out;
}

LiveTask? _task(
  TaskId id,
  Lens c,
  String branch,
  ObjectiveContext x,
  TaskMemory mem,
  String? read,
) {
  final theirKing = x.r.king(mine: false);
  final wing =
      Wing.byName(branch) ??
      (c == Lens.counterplay && theirKing != null
          ? Wing.of(theirKing)
          : Wing.center);
  return switch (id) {
    TaskId.trapAhead => _trap(x, mem),
    TaskId.developMinors => _develop(x),
    TaskId.castle => _castle(x, read),
    TaskId.contestCenter => _center(x),
    TaskId.keepShield => _shield(x),
    TaskId.makeLuft => _luft(x, mem),
    TaskId.connectRooks => _connect(x),
    TaskId.fixBadBishop => _badBishop(x, mem),
    TaskId.aimGoodBishop => _goodBishop(x),
    TaskId.longDiagonal => _longDiagonal(x),
    TaskId.rookOpenFile => _openFile(x),
    TaskId.occupyOutpost => _outpost(x),
    TaskId.supportKnight => _supportKnight(x, mem),
    TaskId.prepareBreak => _prepareBreak(x, mem),
    TaskId.hitBackward => _target(
      x,
      mem,
      id,
      x.r.backward(mine: false),
      (sq, n) => 'Pile up on the backward pawn on $sq ($n/2 hitting it)',
    ),
    TaskId.spaceWatch => _spaceWatch(x),
    TaskId.worstPiece => _worstPiece(x, mem),
    TaskId.massAttack => _mass(x, wing),
    TaskId.openRoute => _openRoute(x, wing, mem),
    TaskId.rookRoute => _rookRoute(x, wing),
    TaskId.hitWeakSpot => _target(
      x,
      mem,
      id,
      [
        ...x.r.overextended(mine: false),
        ...x.r.weakPawns(mine: false),
      ].where((p) => wing.files.contains(p[0])).toList(),
      (sq, n) => 'Hit the weak spot on $sq ($n/2 of your pieces on it)',
    ),
    TaskId.watchCounterplay => _counterplay(x, wing),
    TaskId.coverEntry => _entries(x, branch == 'quiet' ? null : wing),
    TaskId.contestFile => _contestFile(x, wing),
    TaskId.tradeAttacker => _tradeAttacker(x, mem),
    TaskId.kingWalk => _kingWalk(x, mem),
    TaskId.stopBreak => _stopBreak(x, branch == 'center' ? wing : null),
    TaskId.counterPunch => _target(
      x,
      mem,
      id,
      [
        ...x.r.overextended(mine: false),
        ...x.r.weakPawns(mine: false),
      ].where((p) => branch == 'quiet' || !wing.files.contains(p[0])).toList(),
      (sq, n) => 'Counterattack the pawn on $sq ($n/2 of your pieces on it)',
    ),
    TaskId.avoidTrades => _avoidTrades(x, mem),
    TaskId.gainSpace => _gainSpace(x),
    TaskId.claimHole => _claimHole(x),
    TaskId.blockadePawn => _blockade(x),
    TaskId.tradeForAir => _tradeForAir(x, mem),
    TaskId.centralizeKing => _centralize(x, mem),
    TaskId.takeOpposition => _opposition(x),
    TaskId.createPasser => _createPasser(x, mem),
    TaskId.pushPasser => _pushPasser(x),
    TaskId.rookBehindPasser => _rookBehind(x),
    TaskId.winWeakPawn => _target(
      x,
      mem,
      id,
      x.r.weakPawns(mine: false),
      (sq, n) => 'Win the weak pawn on $sq ($n/2 attackers, king counts)',
      withKing: true,
    ),
    TaskId.tradeWhenAhead => _tradeAhead(x, mem),
    TaskId.queenHome => _queenHome(x),
    TaskId.pawnStorm => _pawnStorm(x, wing),
    TaskId.activateRook => _activateRook(x),
    TaskId.cutOffKing => _cutOff(x),
    TaskId.makeThreat => _makeThreat(x),
    TaskId.developLead => _developLead(x),
    TaskId.openCenterLead => _openCenter(x),
    TaskId.castleNow => _castleNow(x, mem),
    TaskId.gatherPieces => _gather(x, wing),
    TaskId.formBattery => _battery(x),
    TaskId.noLoosePieces => _noLoose(x),
    TaskId.defendWeakPawn => _defendWeak(x, mem),
    TaskId.useMajority => _majority(x, mem),
    TaskId.keepStructure => _keepStructure(x, mem),
    TaskId.saveLoose => _saveLoose(x, mem),
    TaskId.coverChecks => _coverChecks(x),
    TaskId.lineWatch => _lineWatch(x),
    TaskId.killCounterplay => _killCounterplay(x),
    TaskId.secondWeakness => _secondWeakness(x),
    TaskId.keepPawns => _keepPawns(x, mem),
    TaskId.oppositeBishops => _oppositeBishops(x),
    TaskId.knightRim => _knightRim(x),
    TaskId.centralKnight => _centralKnight(x),
    TaskId.rookSeventh => _rookSeventh(x),
    TaskId.queenChecks => _queenChecks(x),
    TaskId.forkWatch => _forkWatch(x),
    TaskId.guardWeakSquare => _guardWeakSquare(x, mem),
    TaskId.relieveDefender => _relieveDefender(x, mem),
    TaskId.freeIqp => _freeIqp(x, mem),
    TaskId.tradeDown => _tradeDown(x, mem),
    TaskId.minorityAttack => _minority(x),
    TaskId.greekGift => _greekGift(x),
    TaskId.fianchettoLever => _fianchettoLever(x),
    TaskId.bishopGuardsPawns => _bishopPawns(x),
    TaskId.badKnight => _badKnight(x, mem),
    TaskId.oneMoveEach => _oneMoveEach(x),
    TaskId.islandWatch => _islandWatch(x),
    TaskId.stopInfiltration => _stopInfiltration(x),
    TaskId.spareTempi => _spareTempi(x),
    TaskId.avoidDraw => _avoidDraw(x),
    TaskId.tradePawns => _tradePawns(x, mem),
    TaskId.blockPasser => _blockPasser(x),
    TaskId.mateBox => _mateBox(x, mem),
    TaskId.mateNet => _mateNet(x, mem),
    TaskId.mateEdge => _mateEdge(x),
    TaskId.mateKing => _mateKing(x),
    TaskId.noStalemate => _noStalemate(x),
    TaskId.cashTempo => _cashTempo(x, mem),
    TaskId.hitEarlyQueen => _hitEarlyQueen(x),
    TaskId.stopCastling => _stopCastling(x, mem),
    TaskId.hitLoose => _hitLoose(x),
    TaskId.punishPawns => _target(
      x,
      mem,
      id,
      {...x.r.weakPawns(mine: false), ...x.r.doubled(mine: false)}.toList(),
      (sq, n) =>
          'Pile up on their weak pawn on $sq ($n/2 hitting it; they have '
          '${x.r.islands(mine: false)} pawn islands)',
    ),
    TaskId.paralyze => _paralyze(x, mem),
    TaskId.removeDefender => _removeDefender(x, wing, mem),
    TaskId.isolateKing => _isolateKing(x, wing, mem),
    TaskId.undermineShield => _undermine(x, wing),
    TaskId.keySquares => _keySquares(x),
    TaskId.centerSecure => _centerSecure(x, wing),
  };
}

LiveTask _goal(
  TaskId id,
  String text,
  bool done, {
  String? key,
  Set<String> squares = const {},
  List<BoardArrow> arrows = const [],
}) => LiveTask(
  id,
  key ?? id.name,
  text,
  done ? TaskStatus.done : TaskStatus.open,
  squares: squares,
  arrows: arrows,
);

LiveTask _watch(
  TaskId id,
  String text,
  bool alert, {
  Set<String> squares = const {},
  List<BoardArrow> arrows = const [],
}) => LiveTask(
  id,
  id.name,
  text,
  alert ? TaskStatus.alert : TaskStatus.ok,
  squares: squares,
  arrows: arrows,
);

Set<String> _file(String f) => {for (var r = 1; r <= 8; r++) '$f$r'};

// ------------------------------------------------------------ fundamentals

LiveTask? _trap(ObjectiveContext x, TaskMemory mem) {
  final trap = x.trap;
  if (trap != null) {
    mem['trap'] = true;
    return _goal(
      TaskId.trapAhead,
      trap.rationale.isEmpty
          ? 'A known trap is one move away. Check every capture.'
          : trap.rationale,
      false,
    );
  }
  if (mem['trap'] == true) {
    return _goal(TaskId.trapAhead, 'The trap line is behind you', true);
  }
  return null;
}

LiveTask? _develop(ObjectiveContext x) {
  if (x.phase != GamePhase.opening) return null;
  final dev = x.developed;
  final theirs = x.h.minorsDevelopedFor(!x.playerIsWhite);
  final home = x.playerIsWhite
      ? const ['b1', 'c1', 'f1', 'g1']
      : const ['b8', 'c8', 'f8', 'g8'];
  return _goal(
    TaskId.developMinors,
    'Develop your minor pieces (you $dev/4, them $theirs/4)',
    dev >= 4 || (dev >= 3 && x.r.castled(mine: true)),
    squares: {
      for (final sq in home)
        if (x.r.isType(sq, ch.Chess.KNIGHT, mine: true) ||
            x.r.isType(sq, ch.Chess.BISHOP, mine: true))
          sq,
    },
  );
}

LiveTask? _castle(ObjectiveContext x, String? read) {
  final r = x.r;
  final k = r.king(mine: true);
  if (k == null) return null;
  final castled = r.castled(mine: true);
  if (!castled && !x.h.canCastleFor(x.playerIsWhite)) return null;
  final rank = x.playerIsWhite ? '1' : '8';
  final short = castled && 'gh'.contains(k[0]);
  List<String> blockers(List<String> files) => [
    for (final f in files)
      if (x.chess.get('$f$rank') != null) '$f$rank',
  ];
  final text = switch (read) {
    _ when castled =>
      'Castled ${short ? 'short' : 'long'}'
          '${read == 'short' && !short || read == 'long' && short ? ' (the other side after all)' : ''}',
    'short' =>
      'Castle short: ${_list(blockers(const ['f', 'g']), none: 'the path is clear')}'
          '${blockers(const ['f', 'g']).isEmpty ? '' : ' still in the way'}',
    'long' =>
      'Castle long: ${_list(blockers(const ['b', 'c', 'd']), none: 'the path is clear')}'
          '${blockers(const ['b', 'c', 'd']).isEmpty ? '' : ' still in the way'}',
    'center' => 'King in the center for now: castle once the center opens',
    _ => 'Castle before the center opens',
  };
  return _goal(
    TaskId.castle,
    text,
    castled,
    squares: {
      k,
      if (read == 'short') ...blockers(const ['f', 'g']),
      if (read == 'long') ...blockers(const ['b', 'c', 'd']),
    },
  );
}

LiveTask? _center(ObjectiveContext x) {
  if (x.phase != GamePhase.opening) return null;
  const center = ['d4', 'e4', 'd5', 'e5'];
  return _goal(
    TaskId.contestCenter,
    'Put a pawn in the center (d4, e4, d5, e5)',
    center.any((s) => x.r.isType(s, ch.Chess.PAWN, mine: true)),
    squares: center.toSet(),
  );
}

LiveTask? _shield(ObjectiveContext x) {
  if (!x.r.kingTucked(mine: true)) return null;
  final open = x.r.shieldMoved(mine: true);
  return _watch(
    TaskId.keepShield,
    open >= 2
        ? '$open of the files in front of your king have no pawn cover: no '
              'more pawn moves there without a reason'
        : 'Pawn shield holds (${3 - open} of 3 files covered)',
    open >= 2,
    squares: {...x.r.shieldPawns(mine: true), ?x.r.king(mine: true)},
  );
}

LiveTask? _luft(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final k = r.king(mine: true);
  if (k == null || !r.kingTucked(mine: true)) return null;
  final flight = [
    for (final t in r.scan.attacksFrom(k))
      if (x.chess.get(t) == null && r.hitters(t, byMine: false).isEmpty) t,
  ];
  if (flight.isEmpty) {
    if (x.phase == GamePhase.opening) return null;
    mem['luft'] = true;
    return _goal(
      TaskId.makeLuft,
      'Give the king a flight square: it has none on $k',
      false,
      squares: {k},
    );
  }
  return mem['luft'] == true
      ? _goal(
          TaskId.makeLuft,
          'The king has air: ${flight.first}',
          true,
          squares: {flight.first},
        )
      : null;
}

LiveTask? _connect(ObjectiveContext x) {
  final rooks = x.r.piecesOf(ch.Chess.ROOK, mine: true);
  if (!x.r.kingTucked(mine: true) || rooks.length < 2) return null;
  return _goal(
    TaskId.connectRooks,
    'Connect the rooks (${rooks.join(', ')})',
    x.h.rooksConnectedFor(x.playerIsWhite),
    squares: rooks.toSet(),
  );
}

// ------------------------------------------------------------- maneuvering

LiveTask? _badBishop(ObjectiveContext x, TaskMemory mem) {
  if (x.phase == GamePhase.endgame) return null;
  final bishops = x.r.bishops(mine: true);
  final bad = bishops.where((b) => b.kind.poor).firstOrNull;
  final color = bad == null ? mem['badLight'] : bad.light;
  if (bad?.granite case final wall?) {
    mem['badLight'] = bad!.light;
    return _goal(
      TaskId.fixBadBishop,
      'Your ${bad.square} bishop bites on granite: $wall is guarded by a '
      'pawn. Find it another diagonal, or break that pawn chain',
      false,
      squares: {bad.square, wall},
    );
  }
  if (bad != null) {
    mem['badLight'] = bad.light;
    final chain = [
      for (final p in x.r.piecesOf(ch.Chess.PAWN, mine: true))
        if ('cdef'.contains(p[0]) && isLightSquare(p) == bad.light)
          x.r.relRank(p, mine: true),
    ];
    final rear = chain.isEmpty ? 0 : chain.reduce((a, b) => a < b ? a : b);
    final free = bad.room >= 4 && x.r.relRank(bad.square, mine: true) > rear;
    return _goal(
      TaskId.fixBadBishop,
      free
          ? 'Your ${bad.square} bishop got outside the chain '
                '(${bad.room} squares)'
          : 'Your ${bad.square} bishop is bad: ${bad.sameColorCenter} of '
                'your center pawns stand on its color. Trade it or get it '
                'outside the chain',
      free,
      squares: {
        bad.square,
        for (final p in x.r.piecesOf(ch.Chess.PAWN, mine: true))
          if ('cdef'.contains(p[0]) && isLightSquare(p) == bad.light) p,
      },
    );
  }
  if (color is! bool) return null;
  final still = bishops.any((b) => b.light == color);
  return _goal(
    TaskId.fixBadBishop,
    still
        ? 'Your bishop has a working diagonal again'
        : 'Your bad bishop is off the board',
    true,
  );
}

LiveTask? _goodBishop(ObjectiveContext x) {
  if (x.phase == GamePhase.endgame) return null;
  final good = x.r.bishops(mine: true).where((b) => b.kind.working).firstOrNull;
  if (good == null) return null;
  final targets = {
    ...x.r.holes(campMine: false, ranks: const [3, 4]),
    ...x.r.weakPawns(mine: false),
  }.where((s) => isLightSquare(s) == good.light).toList();
  if (targets.isEmpty) return null;
  final hits = x.r.scan.attacksFrom(good.square).toSet();
  final hit = targets.where(hits.contains).firstOrNull;
  return _goal(
    TaskId.aimGoodBishop,
    hit != null
        ? 'Your good bishop hits $hit'
        : 'Aim your good ${good.square} bishop at '
              '${targets.take(3).join(', ')}',
    hit != null,
    squares: {good.square, ...targets.take(3)},
  );
}

LiveTask? _longDiagonal(ObjectiveContext x) {
  final bishops = x.r.bishops(mine: true);
  if (bishops.isEmpty) return null;
  final on = bishops
      .where((b) => BoardReads.onLongDiagonal(b.square) && b.room >= 4)
      .firstOrNull;
  return _goal(
    TaskId.longDiagonal,
    on != null
        ? 'Your bishop holds the long diagonal from ${on.square}'
        : 'Put a bishop on a long diagonal (a1–h8 or h1–a8)',
    on != null,
    squares: on != null
        ? {on.square}
        : {
            for (final sq in BoardReads.squares)
              if (BoardReads.onLongDiagonal(sq)) sq,
          },
  );
}

LiveTask? _openFile(ObjectiveContext x) {
  final files = x.h.openFiles;
  if (files.isEmpty) return null;
  final on = files.where((f) => x.r.heavyOn(f, mine: true).isNotEmpty);
  final f = on.firstOrNull ?? files.first;
  return _goal(
    TaskId.rookOpenFile,
    on.isNotEmpty
        ? 'You hold the open $f-file'
        : 'Put a rook or queen on the open $f-file',
    on.isNotEmpty,
    squares: _file(f),
    arrows: fileRuns(x.chess, [f]),
  );
}

LiveTask? _outpost(ObjectiveContext x) {
  final posts = x.r.outposts(mine: true);
  final knights = x.r.piecesOf(ch.Chess.KNIGHT, mine: true);
  if (knights.isEmpty) return null;
  final on = knights.where(posts.contains).firstOrNull;
  if (on != null) {
    return _goal(
      TaskId.occupyOutpost,
      'Your knight on $on owns the outpost',
      true,
      squares: {on},
    );
  }
  final free = [
    for (final p in posts)
      if (x.chess.get(p) == null) p,
  ];
  if (free.isEmpty) return null;
  return _goal(
    TaskId.occupyOutpost,
    'Plant a knight on an outpost: ${free.take(3).join(', ')}',
    false,
    squares: free.take(3).toSet(),
    arrows: routesTo(x.chess, free, x.me, types: {ch.Chess.KNIGHT}),
  );
}

LiveTask? _supportKnight(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  bool supported(String sq) => r
      .hitters(sq, byMine: true)
      .any(
        (a) =>
            r.isType(a, ch.Chess.PAWN, mine: true) ||
            r.isType(a, ch.Chess.KNIGHT, mine: true),
      );
  final advanced = [
    for (final n in r.piecesOf(ch.Chess.KNIGHT, mine: true))
      if (r.relRank(n, mine: true) >= 5) n,
  ];
  final loose = advanced.where((n) => !supported(n)).firstOrNull;
  if (loose != null) {
    mem['knight'] = loose;
    return _goal(
      TaskId.supportKnight,
      'Support your knight on $loose with a pawn or a second knight',
      false,
      squares: {loose},
    );
  }
  final was = mem['knight'];
  if (was is String && advanced.contains(was)) {
    return _goal(
      TaskId.supportKnight,
      'Your knight on $was is chained in',
      true,
      squares: {was},
    );
  }
  mem.remove('knight');
  return null;
}

LiveTask? _prepareBreak(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final contacts = {for (final (a, b) in r.levers(mine: true)) '$a$b'};
  final armed = mem['contacts'];
  if (armed is Set<String>) {
    final fresh = contacts.difference(armed);
    if (fresh.isNotEmpty) {
      final c = fresh.first;
      return _goal(
        TaskId.prepareBreak,
        'The break is on: your ${c.substring(0, 2)} pawn hits '
        '${c.substring(2)}',
        true,
        squares: {c.substring(0, 2), c.substring(2)},
      );
    }
  }
  final pushes = r.breakPushes(mine: true);
  if (pushes.isEmpty) {
    mem.remove('contacts');
    return null;
  }
  final ranked = [...pushes]
    ..sort((a, b) {
      int base((String, List<String>) p) =>
          p.$2.any((t) => r.isChainBase(t, ofMine: false)) ? 0 : 1;
      return base(a).compareTo(base(b));
    });
  final (to, hits) = ranked.first;
  mem['contacts'] = armed is Set<String>
      ? armed.intersection(contacts)
      : contacts;
  final atBase = hits.any((t) => r.isChainBase(t, ofMine: false));
  return _goal(
    TaskId.prepareBreak,
    'Prepare the $to break: it hits ${hits.join(' and ')}'
    '${atBase ? ', the base of their chain' : ''}',
    false,
    squares: {to, ...hits},
  );
}

/// A target pawn of theirs: armed while it stands, done when [need] of the
/// player's pieces hit it or it falls.
LiveTask? _target(
  ObjectiveContext x,
  TaskMemory mem,
  TaskId id,
  List<String> targets,
  String Function(String sq, int n) text, {
  bool withKing = false,
  int need = 2,
}) {
  final r = x.r;
  final slot = 'target:${id.name}';
  final was = mem[slot];
  if (was is String && !r.isType(was, ch.Chess.PAWN, mine: false)) {
    return _goal(
      id,
      'The pawn on $was is gone',
      true,
      key: '${id.name}:$was',
      squares: {was},
    );
  }
  final t = (was is String && targets.contains(was))
      ? was
      : targets.firstOrNull;
  if (t == null) {
    mem.remove(slot);
    return null;
  }
  mem[slot] = t;
  final hitters = [
    for (final a in r.hitters(t, byMine: true))
      if (withKing || !r.isType(a, ch.Chess.KING, mine: true)) a,
  ];
  return _goal(
    id,
    text(t, hitters.length.clamp(0, need)),
    hitters.length >= need,
    key: '${id.name}:$t',
    squares: {t},
    arrows: attackArrows(x.chess, [t], x.me, color: ArrowTone.plan),
  );
}

LiveTask _spaceWatch(ObjectiveContext x) {
  final mine = x.r.space(mine: true);
  final theirs = x.r.space(mine: false);
  final squeezed = theirs >= mine + 3;
  return _watch(
    TaskId.spaceWatch,
    squeezed
        ? 'Squeezed: their pawns guard $theirs squares in your half, yours '
              '$mine in theirs. Trade a piece or break out'
        : 'Space: you $mine, them $theirs',
    squeezed,
    squares: squeezed
        ? x.r.spaceSquares(mine: false)
        : x.r.spaceSquares(mine: true),
  );
}

LiveTask? _worstPiece(ObjectiveContext x, TaskMemory mem) {
  if (x.phase == GamePhase.opening) return null;
  final r = x.r;
  final was = mem['worst'];
  if (was is Map) {
    final sq = was['sq'] as String;
    final type = was['type'] as String;
    final room = was['room'] as int;
    final count = was['count'] as int;
    final pt = type == 'knight' ? ch.Chess.KNIGHT : ch.Chess.BISHOP;
    final left = r.piecesOf(pt, mine: true);
    if (r.isType(sq, pt, mine: true)) {
      final now = r.scan.mobility(sq).length;
      if (now >= room + 3) {
        return _goal(
          TaskId.worstPiece,
          'Your $type on $sq came to life ($now squares)',
          true,
          key: 'worstPiece:$sq',
          squares: {sq},
        );
      }
      return _goal(
        TaskId.worstPiece,
        'Free your worst piece: the $type on $sq has $now '
        '${now == 1 ? 'square' : 'squares'}',
        false,
        key: 'worstPiece:$sq',
        squares: {sq},
      );
    }
    if (left.length < count) {
      return _goal(
        TaskId.worstPiece,
        'Your stuck $type was traded off',
        true,
        key: 'worstPiece:$sq',
      );
    }
    final best = left
        .map((s) => (s, r.scan.mobility(s).length))
        .fold<(String, int)?>(null, (a, b) => a == null || b.$2 > a.$2 ? b : a);
    if (best != null && best.$2 >= room + 3) {
      return _goal(
        TaskId.worstPiece,
        'Your $type got out: ${best.$2} squares from ${best.$1}',
        true,
        key: 'worstPiece:$sq',
        squares: {best.$1},
      );
    }
    mem.remove('worst');
  }
  final stuck = r.stuckMinors(mine: true);
  if (stuck.isEmpty) return null;
  final (sq, room) = stuck.first;
  final type = r.nameAt(sq);
  mem['worst'] = {
    'sq': sq,
    'type': type,
    'room': room,
    'count': r
        .piecesOf(
          type == 'knight' ? ch.Chess.KNIGHT : ch.Chess.BISHOP,
          mine: true,
        )
        .length,
  };
  return _goal(
    TaskId.worstPiece,
    'Free your worst piece: the $type on $sq has $room '
    '${room == 1 ? 'square' : 'squares'}',
    false,
    key: 'worstPiece:$sq',
    squares: {sq},
  );
}

// --------------------------------------------------------------- attacking

LiveTask _mass(ObjectiveContext x, Wing wing) {
  final zone = x.r.camp(wing, mine: false);
  final aimed = x.r.aimedAt(zone, byMine: true);
  final defenders = _kingOn(x, wing) && wing != Wing.center
      ? _kingDefenders(x).length
      : 0;
  final done = aimed.length >= 3 && aimed.length > defenders;
  final versus = defenders > 0 ? ', $defenders defend their king' : '';
  return _goal(
    TaskId.massAttack,
    done
        ? '${aimed.length} of your pieces aim at their camp ${wing.where}'
              '$versus'
        : aimed.length >= 3
        ? 'Outnumber the defenders ${wing.where}: ${aimed.length} of yours '
              'aim there$versus'
        : 'Bring three pieces to the attack ${wing.where} '
              '(${aimed.length}/3 aim there$versus)',
    done,
    key: 'massAttack:${wing.name}',
    squares: {...aimed, ...zone},
  );
}

List<String> _freeFiles(ObjectiveContext x, Wing wing, {required bool mine}) {
  final free = x.r.filesFor(mine: mine);
  return [
    for (final f in wing.files)
      if (free.contains(f)) f,
  ];
}

LiveTask? _openRoute(ObjectiveContext x, Wing wing, TaskMemory mem) {
  final free = _freeFiles(x, wing, mine: true);
  final slot = 'route:${wing.name}';
  if (free.isEmpty) {
    mem[slot] = true;
    final levers = [
      for (final (a, b) in x.r.levers(mine: true))
        if (wing.files.contains(a[0])) (a, b),
    ];
    return _goal(
      TaskId.openRoute,
      levers.isEmpty
          ? 'Open a file ${wing.where} with a pawn lever'
          : 'Your ${levers.first.$1} pawn already hits ${levers.first.$2}: '
                'a trade there opens a file',
      false,
      key: 'openRoute:${wing.name}',
      squares: {
        for (final (a, b) in levers) ...[a, b],
      },
    );
  }
  if (mem[slot] != true) return null;
  return _goal(
    TaskId.openRoute,
    'The ${free.first}-file is open for you',
    true,
    key: 'openRoute:${wing.name}',
    squares: _file(free.first),
  );
}

LiveTask? _rookRoute(ObjectiveContext x, Wing wing) {
  final free = _freeFiles(x, wing, mine: true);
  if (free.isEmpty || x.r.piecesOf(ch.Chess.ROOK, mine: true).isEmpty) {
    return null;
  }
  final king = x.r.king(mine: false);
  final ordered = [...free]
    ..sort((a, b) {
      if (king == null) return 0;
      final k = king.codeUnitAt(0);
      return (a.codeUnitAt(0) - k).abs().compareTo((b.codeUnitAt(0) - k).abs());
    });
  final held = ordered
      .where((f) => x.r.heavyOn(f, mine: true).isNotEmpty)
      .firstOrNull;
  final f = held ?? ordered.first;
  return _goal(
    TaskId.rookRoute,
    held != null
        ? 'Your heavy piece is on the $f-file, the road in'
        : 'Turn the $f-file into a route: put a rook on it',
    held != null,
    key: 'rookRoute:$f',
    squares: _file(f),
    arrows: fileRuns(x.chess, [f]),
  );
}

LiveTask _counterplay(ObjectiveContext x, Wing wing) {
  final k = x.r.king(mine: true);
  final other = wing.other(kingWing: k == null ? null : Wing.of(k));
  final camp = x.r.camp(other, mine: true);
  final aimed = x.r.aimedAt(camp, byMine: false);
  final files = [
    for (final f in _freeFiles(x, other, mine: false))
      if (x.r.heavyOn(f, mine: false).isNotEmpty) f,
  ];
  final alert = aimed.length >= 2 || files.isNotEmpty;
  return _watch(
    TaskId.watchCounterplay,
    alert
        ? 'Counterplay ${other.where}: '
              '${files.isNotEmpty ? 'their heavy piece on the ${files.first}-file' : '${aimed.length} of their pieces aim there'}. '
              'Lock it or trade them'
        : 'Quiet ${other.where} (${aimed.length} of their pieces aim '
              'there)',
    alert,
    squares: {...aimed, ...camp},
  );
}

// --------------------------------------------------------------- defending

LiveTask? _entries(ObjectiveContext x, Wing? wing) {
  final r = x.r;
  final holes = r.holes(campMine: true, files: wing?.files);
  final entries = [
    for (final sq in holes)
      if (r
          .hitters(sq, byMine: false)
          .any((a) => !r.isType(a, ch.Chess.PAWN, mine: false)))
        sq,
  ].take(3).toList();
  if (entries.isEmpty) return null;
  bool covered(String sq) {
    final p = x.chess.get(sq);
    return (p != null && p.color == x.me) ||
        r.hitters(sq, byMine: true).isNotEmpty;
  }

  final done = entries.where(covered).length;
  return _goal(
    TaskId.coverEntry,
    done == entries.length
        ? 'Entry squares covered: ${entries.join(', ')}'
        : 'Cover the entry squares their pieces eye: ${entries.join(', ')} '
              '($done/${entries.length})',
    done == entries.length,
    key: 'coverEntry:${entries.join()}',
    squares: entries.toSet(),
    arrows: attackArrows(x.chess, entries, x.them),
  );
}

LiveTask? _contestFile(ObjectiveContext x, Wing wing) {
  final files = [
    for (final f in _freeFiles(x, wing, mine: false))
      if (x.r.heavyOn(f, mine: false).isNotEmpty) f,
  ];
  if (files.isEmpty) return null;
  final f = files.first;
  final mine = x.r.heavyOn(f, mine: true).isNotEmpty;
  return _goal(
    TaskId.contestFile,
    mine
        ? 'You contest the $f-file'
        : 'Contest the $f-file: their ${x.r.nameAt(x.r.heavyOn(f, mine: false).first)} is on it',
    mine,
    key: 'contestFile:$f',
    squares: _file(f),
    arrows: fileRuns(x.chess, [f]),
  );
}

LiveTask? _tradeAttacker(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final pressure = r.scan.kingPressure(x.playerIsWhite);
  final theirs = r.officers(mine: false).length;
  final armed = mem['attackers'];
  if (armed is int) {
    if (theirs < armed) {
      return _goal(
        TaskId.tradeAttacker,
        'One of their attackers came off',
        true,
      );
    }
    if (pressure.length <= 1) {
      return _goal(
        TaskId.tradeAttacker,
        'The pressure on your king eased',
        true,
      );
    }
  }
  if (pressure.length < 2) {
    mem.remove('attackers');
    return null;
  }
  mem['attackers'] = armed is int ? armed : theirs;
  return _goal(
    TaskId.tradeAttacker,
    'Trade one of their attackers: '
    '${[for (final p in pressure.take(3)) '${r.nameAt(p)} $p'].join(', ')}',
    false,
    squares: pressure,
  );
}

LiveTask? _kingWalk(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final k = r.king(mine: true);
  if (k == null) return null;
  final here = Wing.of(k);
  final from = Wing.byName(mem['walkFrom'] as String?);
  if (from != null && here != from) {
    return _goal(TaskId.kingWalk, 'Your king left the ${from.label}', true);
  }
  if (!r.queensOff) return null;
  final aimed = r.aimedAt(r.camp(here, mine: true), byMine: false);
  if (aimed.length < 2) return null;
  mem['walkFrom'] = here.name;
  return _goal(
    TaskId.kingWalk,
    'Queens are off: walk the king away ${here == Wing.center ? 'from the center' : 'from the ${here.label}'} '
    '(${aimed.length} of their pieces aim there)',
    false,
    squares: {k, ...aimed},
  );
}

LiveTask? _stopBreak(ObjectiveContext x, Wing? wing) {
  final r = x.r;
  final pushes = [
    for (final (to, hits) in r.breakPushes(mine: false))
      if (wing == null || wing.files.contains(to[0])) (to, hits),
  ];
  if (pushes.isEmpty) return null;
  final (to, hits) = pushes.first;
  final ours = r.hitters(to, byMine: true).length;
  final theirs = r.hitters(to, byMine: false).length;
  return _goal(
    TaskId.stopBreak,
    ours > theirs
        ? 'Their $to break is restrained ($ours vs $theirs on $to)'
        : 'Stop their $to break: you hit $to $ours×, they cover it '
              '$theirs×',
    ours > theirs,
    key: 'stopBreak:$to',
    squares: {to, ...hits},
  );
}

// ------------------------------------------------------------------- space

LiveTask _avoidTrades(ObjectiveContext x, TaskMemory mem) {
  final now = x.r.officerCount;
  final armed = mem['pieces'] is int ? mem['pieces'] as int : now;
  mem['pieces'] = armed;
  final traded = now < armed;
  return _watch(
    TaskId.avoidTrades,
    traded
        ? '${armed - now} pieces came off since your read: keep the rest on'
        : 'No trades since your read ($now pieces on the board)',
    traded,
  );
}

LiveTask? _gainSpace(ObjectiveContext x) {
  final r = x.r;
  final staked = [
    for (final p in r.piecesOf(ch.Chess.PAWN, mine: true))
      if (r.relRank(p, mine: true) >= 5 &&
          r
              .hitters(p, byMine: true)
              .any((a) => r.isType(a, ch.Chess.PAWN, mine: true)))
        p,
  ];
  return _goal(
    TaskId.gainSpace,
    staked.isNotEmpty
        ? 'Your pawn on ${staked.first} stakes out their half'
        : 'Stake a pawn in their half, guarded by another pawn',
    staked.isNotEmpty,
    squares: staked.isNotEmpty ? {staked.first} : const {},
  );
}

LiveTask? _claimHole(ObjectiveContext x) {
  final r = x.r;
  final holes = r.holes(campMine: false, ranks: const [3, 4]);
  if (holes.isEmpty) return null;
  holes.sort(
    (a, b) => ('cdef'.contains(b[0]) ? 1 : 0).compareTo(
      'cdef'.contains(a[0]) ? 1 : 0,
    ),
  );
  final on = holes.where((s) {
    final p = x.chess.get(s);
    return p != null && p.color == x.me && p.type != ch.Chess.PAWN;
  }).firstOrNull;
  final free = [
    for (final s in holes)
      if (x.chess.get(s) == null) s,
  ].take(3).toList();
  if (on == null && free.isEmpty) return null;
  return _goal(
    TaskId.claimHole,
    on != null
        ? 'Your ${r.nameAt(on)} holds the outpost on $on'
        : 'Claim an outpost in their camp: ${free.join(', ')}',
    on != null,
    squares: on != null ? {on} : free.toSet(),
    arrows: on != null ? const [] : routesTo(x.chess, free, x.me),
  );
}

LiveTask? _blockade(ObjectiveContext x) {
  final r = x.r;
  final weak = r.weakPawns(mine: false);
  for (final p in weak) {
    final stop = r.stopSquare(p, ofMine: false);
    if (stop == null) continue;
    final occupant = x.chess.get(stop);
    if (occupant != null && occupant.color != x.me) continue;
    final blocked =
        occupant != null &&
        occupant.color == x.me &&
        occupant.type != ch.Chess.PAWN;
    return _goal(
      TaskId.blockadePawn,
      blocked
          ? 'Your ${r.nameAt(stop)} blockades the weak pawn on $p'
          : 'Blockade the weak pawn on $p: a piece on $stop',
      blocked,
      key: 'blockadePawn:$p',
      squares: {p, stop},
    );
  }
  return null;
}

LiveTask? _tradeForAir(ObjectiveContext x, TaskMemory mem) {
  final mine = x.r.space(mine: true);
  final theirs = x.r.space(mine: false);
  final now = x.r.officerCount;
  final armed = mem['air'];
  if (armed is int) {
    if (now < armed) {
      return _goal(TaskId.tradeForAir, 'A trade gave you room', true);
    }
    if (theirs < mine + 2) {
      return _goal(
        TaskId.tradeForAir,
        'The squeeze is over (you $mine, them $theirs)',
        true,
      );
    }
  }
  if (theirs < mine + 2) {
    mem.remove('air');
    return null;
  }
  mem['air'] = armed is int ? armed : now;
  return _goal(
    TaskId.tradeForAir,
    'Trade a piece to make room (their pawns guard $theirs squares, '
    'yours $mine)',
    false,
    squares: x.r.spaceSquares(mine: false),
  );
}

// ----------------------------------------------------------------- endgame

LiveTask? _centralize(ObjectiveContext x, TaskMemory mem) {
  final k = x.r.king(mine: true);
  if (k == null) return null;
  final steps = BoardReads.stepsToCenter(k);
  if (steps >= 2) mem['king'] = true;
  if (mem['king'] != true) return null;
  return _goal(
    TaskId.centralizeKing,
    steps <= 1
        ? 'Your king is in the middle ($k)'
        : 'Centralize your king: $steps steps from the center',
    steps <= 1,
    squares: {k, 'd4', 'e4', 'd5', 'e5'},
  );
}

LiveTask? _opposition(ObjectiveContext x) {
  final r = x.r;
  if (r.officerCount > 0) return null;
  final k = r.king(mine: true);
  final tk = r.king(mine: false);
  if (k == null || tk == null) return null;
  final df = (k.codeUnitAt(0) - tk.codeUnitAt(0)).abs();
  final dr = (int.parse(k[1]) - int.parse(tk[1])).abs();
  final facing = (df == 0 && dr == 2) || (dr == 0 && df == 2);
  final theirMove = (x.chess.turn == ch.Color.WHITE) != x.playerIsWhite;
  return _goal(
    TaskId.takeOpposition,
    facing && theirMove
        ? 'You have the opposition'
        : 'Take the opposition: kings face each other, one square between, '
              'them to move',
    facing && theirMove,
    squares: {k, tk},
  );
}

LiveTask? _createPasser(ObjectiveContext x, TaskMemory mem) {
  final mine = x.r.passers(mine: true);
  if (mine.isEmpty) mem['passer'] = true;
  if (mem['passer'] != true) return null;
  return _goal(
    TaskId.createPasser,
    mine.isNotEmpty
        ? 'You have a passed pawn on ${mine.first}'
        : 'Create a passed pawn with your majority',
    mine.isNotEmpty,
    squares: mine.toSet(),
  );
}

LiveTask? _pushPasser(ObjectiveContext x) {
  final mine = x.r.passers(mine: true);
  if (mine.isEmpty) return null;
  final far = mine.where((p) => x.r.relRank(p, mine: true) >= 5).firstOrNull;
  return _goal(
    TaskId.pushPasser,
    far != null
        ? 'Your passer on $far is in their half'
        : 'Push your passer on ${mine.first} past the middle',
    far != null,
    squares: {far ?? mine.first},
    arrows: passerRuns(x.chess, [far ?? mine.first]),
  );
}

LiveTask? _rookBehind(ObjectiveContext x) {
  final r = x.r;
  final rooks = r.piecesOf(ch.Chess.ROOK, mine: true);
  final passers = [
    for (final p in r.passers(mine: true)) (p, true),
    for (final p in r.passers(mine: false)) (p, false),
  ];
  if (rooks.isEmpty || passers.isEmpty) return null;
  for (final (p, mine) in passers) {
    for (final rook in rooks) {
      if (rook[0] != p[0]) continue;
      if (r.relRank(rook, mine: mine) < r.relRank(p, mine: mine)) {
        return _goal(
          TaskId.rookBehindPasser,
          'Your rook stands behind the passer on $p',
          true,
          squares: {rook, p},
        );
      }
    }
  }
  final (p, _) = passers.first;
  return _goal(
    TaskId.rookBehindPasser,
    'Put a rook behind the passed pawn on $p',
    false,
    squares: {p, ...rooks},
  );
}

LiveTask? _tradeAhead(ObjectiveContext x, TaskMemory mem) {
  final now = x.r.officerCount;
  final armed = mem['ahead'];
  if (armed is int && now < armed && x.settledDelta >= 2) {
    return _goal(TaskId.tradeWhenAhead, 'Traded down while ahead', true);
  }
  if (x.settledDelta < 2) {
    mem.remove('ahead');
    return null;
  }
  mem['ahead'] = armed is int ? armed : now;
  return _goal(
    TaskId.tradeWhenAhead,
    'Up ${x.settledDelta}: trade pieces, not pawns',
    false,
  );
}

// --------------------------------------------------- deeper branches

LiveTask? _queenHome(ObjectiveContext x) {
  if (x.phase != GamePhase.opening || x.developed >= 3) return null;
  final home = x.playerIsWhite ? 'd1' : 'd8';
  final q = x.r.piecesOf(ch.Chess.QUEEN, mine: true).firstOrNull;
  if (q == null) return null;
  final out = q != home;
  return _watch(
    TaskId.queenHome,
    out
        ? 'Your queen is out early on $q: expect their pieces to hit it with '
              'tempo'
        : 'Queen at home while the minor pieces come out',
    out,
    squares: {q},
  );
}

LiveTask? _pawnStorm(ObjectiveContext x, Wing wing) {
  final r = x.r;
  final mine = r.king(mine: true);
  final theirs = r.king(mine: false);
  if (mine == null || theirs == null || wing == Wing.center) return null;
  if (Wing.of(theirs) != wing || Wing.of(mine) == wing) return null;
  final storm = [
    for (final p in r.piecesOf(ch.Chess.PAWN, mine: true))
      if (wing.files.contains(p[0]) && r.relRank(p, mine: true) >= 4) p,
  ];
  return _goal(
    TaskId.pawnStorm,
    storm.length >= 2
        ? 'Your pawns roll at their king: ${storm.join(', ')}'
        : 'Kings on opposite wings: storm with your pawns '
              '${wing.where} (${storm.length}/2 advanced)',
    storm.length >= 2,
    key: 'pawnStorm:${wing.name}',
    squares: {...storm, theirs},
  );
}

LiveTask? _activateRook(ObjectiveContext x) {
  final r = x.r;
  final rooks = r.piecesOf(ch.Chess.ROOK, mine: true);
  if (rooks.isEmpty) return null;
  final active = rooks.where(
    (q) => r.relRank(q, mine: true) == 7 || r.scan.mobility(q).length >= 7,
  );
  final best = active.firstOrNull;
  final worst = rooks.reduce(
    (a, b) => r.scan.mobility(a).length <= r.scan.mobility(b).length ? a : b,
  );
  return _goal(
    TaskId.activateRook,
    best != null
        ? 'Your rook on $best is active (${r.scan.mobility(best).length} '
              'squares)'
        : 'Activate your rook on $worst: '
              '${r.scan.mobility(worst).length} squares, aim for the 7th or '
              'an open file',
    best != null,
    squares: {best ?? worst},
  );
}

LiveTask? _cutOff(ObjectiveContext x) {
  final r = x.r;
  final rooks = r.piecesOf(ch.Chess.ROOK, mine: true);
  final passer = r.passers(mine: true).firstOrNull;
  final king = r.king(mine: false);
  if (rooks.isEmpty || passer == null || king == null) return null;
  final pf = passer.codeUnitAt(0), kf = king.codeUnitAt(0);
  final pr = r.relRank(passer, mine: true), kr = r.relRank(king, mine: true);
  bool between(String rook) {
    final f = rook.codeUnitAt(0), rr = r.relRank(rook, mine: true);
    final byFile = (f - pf) * (f - kf) < 0;
    final byRank = kr > pr && rr > pr && rr < kr;
    return byFile || byRank;
  }

  final cut = rooks.where(between).firstOrNull;
  return _goal(
    TaskId.cutOffKing,
    cut != null
        ? 'Your rook on $cut cuts their king off from the passer'
        : 'Cut off their king: a rook on a file between $king and your '
              'passer on $passer',
    cut != null,
    squares: {king, passer, ?cut},
  );
}

LiveTask _makeThreat(ObjectiveContext x) {
  final r = x.r;
  final targets = r.hanging(mine: false);
  final check =
      x.chess.in_check && (x.chess.turn == ch.Color.WHITE) != x.playerIsWhite;
  final done = targets.isNotEmpty || check;
  return _goal(
    TaskId.makeThreat,
    check
        ? 'Check: they must answer'
        : targets.isNotEmpty
        ? 'You threaten their ${r.nameAt(targets.first)} on ${targets.first}'
        : 'Make a threat: hit something they must answer',
    done,
    squares: targets.toSet(),
    arrows: attackArrows(x.chess, targets, x.me, color: ArrowTone.plan),
  );
}

LiveTask? _developLead(ObjectiveContext x) {
  if (x.phase == GamePhase.endgame || x.plies > 40) return null;
  final theirs = x.h.minorsDevelopedFor(!x.playerIsWhite);
  final behind = theirs > x.developed;
  return _watch(
    TaskId.developLead,
    behind
        ? 'They lead in development ($theirs vs ${x.developed}): catch up '
              'before you attack'
        : 'Development: you ${x.developed}, them $theirs',
    behind,
  );
}

LiveTask? _openCenter(ObjectiveContext x) {
  final r = x.r;
  final king = r.king(mine: false);
  if (king == null || r.castled(mine: false) || !'de'.contains(king[0])) {
    return null;
  }
  if (x.developed <= x.h.minorsDevelopedFor(!x.playerIsWhite)) return null;
  final open = x.h.openFiles.where((f) => f == 'd' || f == 'e').toList();
  return _goal(
    TaskId.openCenterLead,
    open.isNotEmpty
        ? 'The ${open.first}-file is open and their king is still on $king'
        : 'Their king is still on $king: open the d- or e-file while you '
              'lead in development',
    open.isNotEmpty,
    squares: {king, ..._file('d'), ..._file('e')},
  );
}

LiveTask? _castleNow(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  if (r.castled(mine: true)) {
    return mem['castle'] == true
        ? _goal(TaskId.castleNow, 'King castled: out of the center', true)
        : null;
  }
  if (!x.h.canCastleFor(x.playerIsWhite)) return null;
  mem['castle'] = true;
  return _goal(
    TaskId.castleNow,
    'Get your king out of the center: castle',
    false,
    squares: {?r.king(mine: true)},
  );
}

LiveTask _gather(ObjectiveContext x, Wing wing) {
  final r = x.r;
  final zone = {
    for (final f in wing.files)
      for (var rank = 1; rank <= 8; rank++)
        if (r.relRank('$f$rank', mine: true) >= 4) '$f$rank',
  };
  final aimed = r.aimedAt(zone, byMine: true);
  return _goal(
    TaskId.gatherPieces,
    aimed.length >= 3
        ? '${aimed.length} of your pieces work together ${wing.where}'
        : 'Point three pieces ${wing.where} (${aimed.length}/3 aim there)',
    aimed.length >= 3,
    key: 'gatherPieces:${wing.name}',
    squares: aimed.toSet(),
  );
}

LiveTask? _battery(ObjectiveContext x) {
  final r = x.r;
  final queens = r.piecesOf(ch.Chess.QUEEN, mine: true);
  final bishops = r.piecesOf(ch.Chess.BISHOP, mine: true);
  final rooks = r.piecesOf(ch.Chess.ROOK, mine: true);
  final heavy = [...rooks, ...queens];
  if (!((queens.isNotEmpty && bishops.isNotEmpty) || heavy.length >= 2)) {
    return null;
  }
  (String, String)? found;
  for (final b in bishops) {
    for (final q in queens) {
      if (r.scan.attacksFrom(b).contains(q)) found = (b, q);
    }
  }
  for (final a in heavy) {
    for (final b in heavy) {
      if (a != b && a[0] == b[0] && r.scan.attacksFrom(a).contains(b)) {
        found ??= (a, b);
      }
    }
  }
  return _goal(
    TaskId.formBattery,
    found != null
        ? 'Battery: ${r.nameAt(found.$1)} ${found.$1} and '
              '${r.nameAt(found.$2)} ${found.$2} on one line'
        : 'Line up a battery: queen and bishop on a diagonal, or two '
              'heavy pieces on a file',
    found != null,
    squares: found == null ? const {} : {found.$1, found.$2},
  );
}

LiveTask _noLoose(ObjectiveContext x) {
  final loose = x.r.undefended(mine: true);
  return _watch(
    TaskId.noLoosePieces,
    loose.isEmpty
        ? 'Every piece has a defender'
        : 'Loose, no defender: ${_pieceList(x.r, loose.take(3))}',
    loose.isNotEmpty,
    squares: loose.toSet(),
  );
}

LiveTask? _defendWeak(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final weak = r.weakPawns(mine: true);
  if (weak.isEmpty) return null;
  final bare = weak
      .where(
        (p) => r
            .hitters(p, byMine: true)
            .where((a) => !r.isType(a, ch.Chess.PAWN, mine: true))
            .isEmpty,
      )
      .toList();
  if (bare.isNotEmpty) mem['weak'] = true;
  if (bare.isEmpty && mem['weak'] != true) return null;
  return _goal(
    TaskId.defendWeakPawn,
    bare.isEmpty
        ? 'Your weak pawns are guarded: ${weak.join(', ')}'
        : 'Guard your weak pawn on ${bare.first} with a piece',
    bare.isEmpty,
    squares: weak.toSet(),
  );
}

LiveTask? _majority(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final (myQ, myK) = r.pawnSides(mine: true);
  final (thQ, thK) = r.pawnSides(mine: false);
  final side = myQ > thQ ? 'queenside' : (myK > thK ? 'kingside' : null);
  if (side == null) return null;
  final files = side == 'queenside' ? 'abcd' : 'efgh';
  final passer = r
      .passers(mine: true)
      .where((p) => files.contains(p[0]))
      .firstOrNull;
  if (passer == null) mem['majority'] = side;
  if (passer != null && mem['majority'] != side) return null;
  final (mine, theirs) = side == 'queenside' ? (myQ, thQ) : (myK, thK);
  return _goal(
    TaskId.useMajority,
    passer != null
        ? 'Your majority made a passer on $passer'
        : 'Roll your $side majority ($mine vs $theirs) into a passed pawn',
    passer != null,
    key: 'useMajority:$side',
    squares: {
      for (final p in r.piecesOf(ch.Chess.PAWN, mine: true))
        if (files.contains(p[0])) p,
    },
  );
}

LiveTask _keepStructure(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final now = r.pawnFaults(mine: true);
  final armed = mem['faults'] is int ? mem['faults'] as int : now;
  mem['faults'] = armed < now ? armed : now;
  final worse = now > armed;
  return _watch(
    TaskId.keepStructure,
    worse
        ? 'New pawn weakness: ${_list([...r.isolated(mine: true), ...r.doubled(mine: true)])}'
        : 'Pawn faults: $now, no new ones',
    worse,
    squares: {...r.isolated(mine: true), ...r.doubled(mine: true)},
  );
}

LiveTask? _saveLoose(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final hang = r.hanging(mine: true);
  if (hang.isNotEmpty) {
    mem['hang'] = true;
    return _goal(
      TaskId.saveLoose,
      'Save your ${r.nameAt(hang.first)} on ${hang.first}: they win it by '
      'exchange',
      false,
      squares: hang.toSet(),
      arrows: attackArrows(x.chess, hang, x.them),
    );
  }
  return mem['hang'] == true
      ? _goal(TaskId.saveLoose, 'Nothing of yours hangs now', true)
      : null;
}

LiveTask _coverChecks(ObjectiveContext x) {
  final checks = x.r.checks(byMine: false);
  final from = {for (final (a, _) in checks) a};
  return _watch(
    TaskId.coverChecks,
    checks.isEmpty
        ? 'They have no checks'
        : 'They have ${checks.length} '
              '${checks.length == 1 ? 'check' : 'checks'}, from '
              '${_pieceList(x.r, from.take(3))}',
    checks.isNotEmpty,
    squares: from,
    arrows: [
      for (final (a, b) in checks.take(3))
        BoardArrow(from: a, to: b, color: ArrowTone.threat),
    ],
  );
}

LiveTask _lineWatch(ObjectiveContext x) {
  final r = x.r;
  final king = r.king(mine: true);
  final queen = r.piecesOf(ch.Chess.QUEEN, mine: true).firstOrNull;
  final onKing = king == null
      ? const <String>[]
      : r.linesTo(king, byMine: false);
  final onQueen = queen == null
      ? const <String>[]
      : r.linesTo(queen, byMine: false);
  final first = onKing.isNotEmpty
      ? (onKing.first, 'king', king!)
      : onQueen.isNotEmpty
      ? (onQueen.first, 'queen', queen!)
      : null;
  return _watch(
    TaskId.lineWatch,
    first == null
        ? 'No enemy line runs to your king or queen'
        : 'Their ${r.nameAt(first.$1)} on ${first.$1} lines up with your '
              '${first.$2}: a pin or skewer waiting',
    first != null,
    squares: {...onKing, ...onQueen, ?king, ?queen},
    arrows: [
      if (first != null)
        BoardArrow(from: first.$1, to: first.$3, color: ArrowTone.threat),
    ],
  );
}

LiveTask _killCounterplay(ObjectiveContext x) {
  final r = x.r;
  final hang = r.hanging(mine: true);
  final pressure = r.scan.kingPressure(x.playerIsWhite);
  final runners = [
    for (final p in r.passers(mine: false))
      if (r.relRank(p, mine: false) >= 5) p,
  ];
  final alert = hang.isNotEmpty || pressure.length >= 2 || runners.isNotEmpty;
  return _watch(
    TaskId.killCounterplay,
    !alert
        ? 'No counterplay: nothing loose, king safe, no runners'
        : hang.isNotEmpty
        ? 'Counterplay: your ${r.nameAt(hang.first)} on ${hang.first} hangs'
        : runners.isNotEmpty
        ? 'Counterplay: their passer on ${runners.first} is running'
        : 'Counterplay: ${pressure.length} of their pieces press your king',
    alert,
    squares: {...hang, ...runners, ...pressure},
  );
}

LiveTask? _secondWeakness(ObjectiveContext x) {
  final weak = x.r.weakPawns(mine: false);
  if (weak.isEmpty) return null;
  final wings = {for (final p in weak) Wing.of(p)};
  final two = wings.length >= 2;
  return _goal(
    TaskId.secondWeakness,
    two
        ? 'Two targets on different wings: ${weak.take(3).join(', ')}'
        : 'One target (${weak.first}). Create a second on the other wing',
    two,
    squares: weak.toSet(),
  );
}

LiveTask _keepPawns(ObjectiveContext x, TaskMemory mem) {
  final now = x.r.piecesOf(ch.Chess.PAWN, mine: true).length;
  final armed = mem['pawns'] is int ? mem['pawns'] as int : now;
  mem['pawns'] = armed;
  final lost = now < armed;
  return _watch(
    TaskId.keepPawns,
    lost
        ? '${armed - now} of your pawns came off since your read: trade '
              'pieces instead'
        : 'Pawns kept: $now (trade pieces, not pawns)',
    lost,
  );
}

LiveTask? _oppositeBishops(ObjectiveContext x) {
  final mine = x.r.bishops(mine: true);
  final theirs = x.r.bishops(mine: false);
  if (mine.isEmpty || theirs.isEmpty) return null;
  final opposite =
      mine.length == 1 &&
      theirs.length == 1 &&
      mine.first.light != theirs.first.light;
  final heavy = [
    for (final t in const [ch.Chess.ROOK, ch.Chess.QUEEN])
      for (final m in const [true, false]) ...x.r.piecesOf(t, mine: m),
  ];
  final done = opposite && heavy.isEmpty;
  return _goal(
    TaskId.oppositeBishops,
    done
        ? 'Opposite-colored bishops: real drawing chances'
        : opposite
        ? 'Opposite bishops, but with heavy pieces on they favor the '
              'attacker: trade the rooks and queens too'
        : 'Steer toward opposite-colored bishops: trade so one bishop each '
              'is left, on different colors',
    done,
    squares: {
      for (final b in [...mine, ...theirs]) b.square,
    },
  );
}

LiveTask? _knightRim(ObjectiveContext x) {
  final knights = x.r.piecesOf(ch.Chess.KNIGHT, mine: true);
  if (knights.isEmpty) return null;
  final rim = [
    for (final n in knights)
      if ('ah'.contains(n[0])) n,
  ];
  return _watch(
    TaskId.knightRim,
    rim.isEmpty
        ? 'No knight on the rim'
        : 'Knight on the rim: ${rim.first} reaches only '
              '${x.r.scan.attacksFrom(rim.first).length} squares',
    rim.isNotEmpty,
    squares: rim.toSet(),
  );
}

/// The c- to f-file, on the player's 4th to 6th rank.
bool _centralSquare(ObjectiveContext x, String sq) {
  final rank = x.r.relRank(sq, mine: true);
  return 'cdef'.contains(sq[0]) && rank >= 4 && rank <= 6;
}

LiveTask? _centralKnight(ObjectiveContext x) {
  final knights = x.r.piecesOf(ch.Chess.KNIGHT, mine: true);
  if (knights.isEmpty) return null;
  final central = knights.where((n) => _centralSquare(x, n)).firstOrNull;
  return _goal(
    TaskId.centralKnight,
    central != null
        ? 'Your knight on $central reaches both wings'
        : 'Bring a knight to the center (c- to f-file, your 4th to 6th rank)',
    central != null,
    squares: {...knights},
  );
}

LiveTask? _rookSeventh(ObjectiveContext x) {
  if (x.phase == GamePhase.opening) return null;
  final rooks = x.r.piecesOf(ch.Chess.ROOK, mine: true);
  if (rooks.isEmpty) return null;
  final on = rooks.where((s) => x.r.relRank(s, mine: true) == 7).firstOrNull;
  return _goal(
    TaskId.rookSeventh,
    on != null
        ? 'Rook on the 7th: $on hits their home rank'
        : 'Get a rook to the 7th rank, where their pawns start',
    on != null,
    squares: {...rooks},
  );
}

// ---------------------------------------------------------- piece safety

/// The square f2 (white) or f7 (black) of [mine]: guarded only by the king
/// at the start.
String weakFSquare({required bool white}) => white ? 'f2' : 'f7';

LiveTask? _queenChecks(ObjectiveContext x) {
  if (x.r.piecesOf(ch.Chess.QUEEN, mine: false).isEmpty) return null;
  final checks = x.r.queenChecks(byMine: false);
  return _watch(
    TaskId.queenChecks,
    checks.isEmpty
        ? 'Their queen has no check'
        : 'Their queen can check from ${_list([for (final (_, b) in checks.take(3)) b])}',
    checks.isNotEmpty,
    squares: {
      for (final (a, b) in checks) ...[a, b],
    },
    arrows: [
      for (final (a, b) in checks.take(2))
        BoardArrow(from: a, to: b, color: ArrowTone.threat),
    ],
  );
}

LiveTask _forkWatch(ObjectiveContext x) {
  final forks = x.r.forks(byMine: false);
  final f = forks.firstOrNull;
  return _watch(
    TaskId.forkWatch,
    f == null
        ? 'No fork for them next move'
        : 'Their ${x.r.nameAt(f.from)} to ${f.to} forks '
              '${_pieceList(x.r, f.targets.take(2))}',
    f != null,
    squares: f == null ? const {} : {f.to, ...f.targets},
    arrows: [
      if (f != null)
        BoardArrow(from: f.from, to: f.to, color: ArrowTone.threat),
    ],
  );
}

LiveTask? _guardWeakSquare(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final sq = weakFSquare(white: x.playerIsWhite);
  if (!r.isType(sq, ch.Chess.PAWN, mine: true)) {
    return mem['weakSq'] == true
        ? _goal(TaskId.guardWeakSquare, 'Your f-pawn has moved on', true)
        : null;
  }
  final hits = r.hitters(sq, byMine: false);
  final guards = r.hitters(sq, byMine: true);
  if (hits.isEmpty && mem['weakSq'] != true) return null;
  mem['weakSq'] = true;
  return _goal(
    TaskId.guardWeakSquare,
    hits.length <= guards.length
        ? '$sq holds: ${guards.length} guards, ${hits.length} hitting it'
        : 'Guard $sq: ${hits.length} of theirs hit it, ${guards.length} guard it',
    hits.length <= guards.length,
    squares: {sq, ...hits},
    arrows: [
      for (final h in hits.take(2))
        BoardArrow(from: h, to: sq, color: ArrowTone.threat),
    ],
  );
}

LiveTask? _relieveDefender(ObjectiveContext x, TaskMemory mem) {
  final over = x.r.overloaded(mine: true);
  if (over.isEmpty) {
    return mem['overload'] == true
        ? _goal(TaskId.relieveDefender, 'No defender has two jobs now', true)
        : null;
  }
  mem['overload'] = true;
  final e = over.entries.first;
  return _goal(
    TaskId.relieveDefender,
    'Your ${x.r.nameAt(e.key)} on ${e.key} alone guards '
    '${_list(e.value.take(2))}: add a guard or move one',
    false,
    squares: {e.key, ...e.value},
  );
}

// ---------------------------------------------------- structures & motifs

/// [rel] ("g8": file plus rank counted from the player's side) as a board
/// square.
String _rel(ObjectiveContext x, String rel) {
  final rank = int.parse(rel[1]);
  return '${rel[0]}${x.playerIsWhite ? rank : 9 - rank}';
}

LiveTask? _freeIqp(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final isolated = r.isolated(mine: true);
  final d = r
      .piecesOf(ch.Chess.PAWN, mine: true)
      .where((p) => p[0] == 'd' && isolated.contains(p))
      .firstOrNull;
  if (d == null) {
    return mem['iqp'] == true
        ? _goal(TaskId.freeIqp, 'Your isolated pawn has moved on', true)
        : null;
  }
  mem['iqp'] = true;
  final stop = r.stopSquare(d, ofMine: true);
  if (r.relRank(d, mine: true) >= 5 || stop == null) {
    return _goal(TaskId.freeIqp, 'Your d-pawn reached $d: lines open', true);
  }
  final ours = r.hitters(stop, byMine: true).length;
  final theirs = r.hitters(stop, byMine: false).length;
  return _goal(
    TaskId.freeIqp,
    'Prepare $d-$stop: back the push with your pieces '
    '(you hit it $ours times, they $theirs)',
    false,
    squares: {d, stop},
  );
}

LiveTask _tradeDown(ObjectiveContext x, TaskMemory mem) {
  final now = x.r.officerCount;
  final armed = mem['down'] is int ? mem['down'] as int : now;
  mem['down'] = armed;
  final weak = x.r.weakPawns(mine: false);
  final traded = armed - now >= 2;
  return _goal(
    TaskId.tradeDown,
    traded
        ? 'A trade is in: their weak pawns have fewer friends'
        : 'Trade a pair of pieces: their weak pawns lose their activity '
              '(${weak.isEmpty ? 'none weak yet' : weak.join(', ')})',
    traded,
    squares: weak.toSet(),
  );
}

LiveTask? _minority(ObjectiveContext x) {
  final r = x.r;
  final bs = r.piecesOf(ch.Chess.PAWN, mine: true).where((p) => p[0] == 'b');
  if (bs.isEmpty) return null;
  final b = bs.reduce(
    (m, p) => r.relRank(p, mine: true) > r.relRank(m, mine: true) ? p : m,
  );
  final c = r
      .piecesOf(ch.Chess.PAWN, mine: false)
      .where((p) => p[0] == 'c')
      .firstOrNull;
  final target = _rel(x, 'b5');
  final done = c == null || r.relRank(b, mine: true) >= 5;
  return _goal(
    TaskId.minorityAttack,
    c == null
        ? 'Their c-pawn is gone: the c-file is yours to use'
        : done
        ? 'Your b-pawn reached $b: now hit $c'
        : 'Minority attack: push the b-pawn to $target to hit $c',
    done,
    squares: {b, target, ?c},
  );
}

const _knightJumps = [
  (1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2), //
];

bool _knightReaches(String from, String to) {
  final df = to.codeUnitAt(0) - from.codeUnitAt(0);
  final dr = to.codeUnitAt(1) - from.codeUnitAt(1);
  return _knightJumps.any((j) => j.$1 == df && j.$2 == dr);
}

LiveTask? _greekGift(ObjectiveContext x) {
  final r = x.r;
  final h7 = _rel(x, 'h7');
  final g5 = _rel(x, 'g5');
  if (r.king(mine: false) != _rel(x, 'g8')) return null;
  if (!r.isType(h7, ch.Chess.PAWN, mine: false)) return null;
  if (r.isType(_rel(x, 'f6'), ch.Chess.KNIGHT, mine: false)) return null;
  final bishop = r
      .hitters(h7, byMine: true)
      .where((s) => r.isType(s, ch.Chess.BISHOP, mine: true))
      .firstOrNull;
  final knight = r
      .piecesOf(ch.Chess.KNIGHT, mine: true)
      .where((n) => n == g5 || _knightReaches(n, g5))
      .firstOrNull;
  final done = bishop != null && knight != null;
  return _goal(
    TaskId.greekGift,
    done
        ? 'Greek gift setup: bishop $bishop on $h7, knight $knight in reach '
              'of $g5'
        : 'Greek gift setup: aim a bishop at $h7 '
              '(${bishop == null ? 'not yet' : 'ready'}) and bring a knight '
              'within reach of $g5 (${knight == null ? 'not yet' : 'ready'})',
    done,
    squares: {h7, g5, ?bishop, ?knight},
  );
}

LiveTask? _fianchettoLever(ObjectiveContext x) {
  final r = x.r;
  final king = r.king(mine: false);
  final g6 = _rel(x, 'g6');
  if (king == null || !{_rel(x, 'g8'), _rel(x, 'h8')}.contains(king)) {
    return null;
  }
  if (!r.isType(g6, ch.Chess.PAWN, mine: false)) return null;
  final mine = r.king(mine: true);
  if (mine != null && 'fgh'.contains(mine[0])) return null;
  final hs = r.piecesOf(ch.Chess.PAWN, mine: true).where((p) => p[0] == 'h');
  if (hs.isEmpty) return null;
  final h = hs.first;
  final target = _rel(x, 'h5');
  final done = r.relRank(h, mine: true) >= 5;
  return _goal(
    TaskId.fianchettoLever,
    done
        ? 'Your h-pawn on $h hits the fianchetto: open the h-file'
        : 'Pry open their fianchetto: push the h-pawn to $target to hit $g6',
    done,
    squares: {h, target, g6},
  );
}

// ------------------------------------------------------- shared additions

LiveTask? _bishopPawns(ObjectiveContext x) {
  final r = x.r;
  final bishops = r.bishops(mine: true);
  if (bishops.length != 1) return null;
  final b = bishops.first;
  final pawns = r.piecesOf(ch.Chess.PAWN, mine: true);
  if (pawns.isEmpty) return null;
  bool fixed(String p) {
    final stop = r.stopSquare(p, ofMine: true);
    return stop != null && x.chess.get(stop) != null;
  }

  bool pawnGuarded(String p) => r
      .hitters(p, byMine: true)
      .any((a) => r.isType(a, ch.Chess.PAWN, mine: true));
  final exposed = [
    for (final p in pawns)
      if (isLightSquare(p) != b.light && fixed(p) && !pawnGuarded(p)) p,
  ];
  if (x.settledDelta <= -1) {
    return _goal(
      TaskId.bishopGuardsPawns,
      exposed.isEmpty
          ? 'Fortress: your pawns stand where your bishop can guard them'
          : 'Holding: your pawns on ${_list(exposed.take(3))} are fixed '
                'where your bishop can\'t guard them. Keep pawns on its '
                'color, where it holds them',
      exposed.isEmpty,
      key: 'bishopGuardsPawns:hold',
      squares: {b.square, ...exposed},
    );
  }
  final blockers = [
    for (final p in pawns)
      if (isLightSquare(p) == b.light && fixed(p)) p,
  ];
  final done = exposed.isEmpty && blockers.length <= 1;
  return _goal(
    TaskId.bishopGuardsPawns,
    done
        ? 'Your bishop runs free and no fixed pawn hangs off its color'
        : exposed.isNotEmpty
        ? 'Your pawns on ${_list(exposed.take(3))} are fixed on the color '
              'your bishop can\'t guard: their king, bishop or knight picks '
              'them off. Guard them with the king or a pawn'
        : 'Capablanca: in the ending put your pawns on the other color from '
              'your bishop. ${_list(blockers.take(3))} on its color block it',
    done,
    key: 'bishopGuardsPawns:free',
    squares: {b.square, ...exposed, ...blockers},
  );
}

/// Pawn endings: the key squares two ranks in front of the player's most
/// advanced passer (its file and both neighbors).
LiveTask? _keySquares(ObjectiveContext x) {
  final r = x.r;
  if (r.officerCount > 0) return null;
  final passers = r.passers(mine: true);
  final k = r.king(mine: true);
  if (passers.isEmpty || k == null) return null;
  final p = passers.reduce(
    (a, b) => r.relRank(a, mine: true) >= r.relRank(b, mine: true) ? a : b,
  );
  final rel = r.relRank(p, mine: true) + 2;
  if (rel > 8) return null;
  final rank = x.playerIsWhite ? rel : 9 - rel;
  final f = p.codeUnitAt(0);
  final keys = [
    for (final d in const [-1, 0, 1])
      if (f + d >= 97 && f + d <= 104) '${String.fromCharCode(f + d)}$rank',
  ];
  final on = keys.contains(k);
  return _goal(
    TaskId.keySquares,
    on
        ? 'Your king stands on a key square ($k): the $p pawn promotes'
        : 'Reach a key square for your $p pawn: ${keys.join(', ')}. Take the '
              'opposition to get there, and triangulate to lose a tempo',
    on,
    key: 'keySquares:$p',
    squares: {p, ...keys},
  );
}

/// Nimzowitsch: a wing attack needs a secure center. Alerts when they have
/// a central pawn break and the center is not locked.
LiveTask? _centerSecure(ObjectiveContext x, Wing wing) {
  if (wing == Wing.center) return null;
  final r = x.r;
  final locked = r
      .lockedPairs()
      .where((pair) => 'cdef'.contains(pair.$1[0]))
      .isNotEmpty;
  final breaks = [
    for (final (to, hits) in r.breakPushes(mine: false))
      if ('cdef'.contains(to[0])) (to, hits),
  ];
  final opposite = () {
    final k = r.king(mine: true), tk = r.king(mine: false);
    return k != null && tk != null && Wing.of(k) != Wing.of(tk);
  }();
  final alert = breaks.isNotEmpty && !locked;
  return _watch(
    TaskId.centerSecure,
    alert
        ? 'Their central break to ${breaks.first.$1} can answer your wing '
              'attack: hold the center first'
              '${opposite ? ' (kings on opposite wings: count whose attack is faster)' : ''}'
        : locked
        ? 'The center is locked: the wing attack is safe from a central '
              'counter'
        : 'No central break for them: the center holds',
    alert,
    squares: {
      if (alert) ...{breaks.first.$1, ...breaks.first.$2},
    },
  );
}

/// A square for [knight] to head for (an outpost, else a central square
/// their pawns can't hit) within two jumps, and whether the way starts
/// with a step back.
(String, bool)? _knightTarget(ObjectiveContext x, String knight) {
  final r = x.r;
  bool safe(String sq) =>
      x.chess.get(sq) == null &&
      !r
          .hitters(sq, byMine: false)
          .any((a) => r.isType(a, ch.Chess.PAWN, mine: false));
  final goals = [
    ...r.outposts(mine: true).where(safe),
    for (final sq in BoardReads.squares)
      if (_centralSquare(x, sq) && safe(sq)) sq,
  ];
  for (final goal in goals) {
    if (goal == knight) continue;
    if (_knightReaches(knight, goal)) return (goal, false);
    for (final via in BoardReads.squares) {
      if (x.chess.get(via) != null) continue;
      if (_knightReaches(knight, via) && _knightReaches(via, goal)) {
        return (
          goal,
          r.relRank(via, mine: true) < r.relRank(knight, mine: true),
        );
      }
    }
  }
  return null;
}

LiveTask? _badKnight(ObjectiveContext x, TaskMemory mem) {
  if (x.phase == GamePhase.opening) return null;
  final r = x.r;
  final knights = [
    for (final n in r.piecesOf(ch.Chess.KNIGHT, mine: true))
      (n, r.scan.mobility(n).length),
  ];
  final bad = knights.where((e) => e.$2 <= 3 || 'ah'.contains(e.$1[0])).toList()
    ..sort((a, b) => a.$2.compareTo(b.$2));
  final was = mem['knight'];
  if (bad.isEmpty) {
    return was is String
        ? _goal(
            TaskId.badKnight,
            'Your knights are well placed again',
            true,
            key: 'badKnight:$was',
          )
        : null;
  }
  final (sq, room) = bad.first;
  mem['knight'] = sq;
  final target = _knightTarget(x, sq);
  final squares = room == 1 ? 'square' : 'squares';
  return _goal(
    TaskId.badKnight,
    target == null
        ? 'Your knight on $sq is bad ($room $squares): find it a road to '
              'the center or an outpost'
        : 'Your knight on $sq is bad ($room $squares): reroute it toward '
              '${target.$1}${target.$2 ? ', even if the way starts with a step back' : ''}',
    false,
    key: 'badKnight:$sq',
    squares: {sq, ?target?.$1},
  );
}

LiveTask? _oneMoveEach(ObjectiveContext x) {
  if (x.phase != GamePhase.opening) return null;
  final repeats = repeatMoves(x, mine: true);
  final first = repeats.firstOrNull;
  final alert = first != null && x.developed < 4;
  return _watch(
    TaskId.oneMoveEach,
    alert
        ? 'Your ${x.r.nameAt(first.$1)} on ${first.$1} has moved '
              '${first.$2} times: each extra move is a tempo they spend '
              'developing (you ${x.developed}, them ${x.theirDeveloped})'
        : 'One move per piece so far (${x.developed} minor pieces out)',
    alert,
    squares: {?first?.$1},
  );
}

LiveTask? _islandWatch(ObjectiveContext x) {
  final mine = x.r.islands(mine: true);
  final theirs = x.r.islands(mine: false);
  if (mine == 0 || theirs == 0) return null;
  final alert = mine > theirs;
  return _watch(
    TaskId.islandWatch,
    alert
        ? 'Pawn islands: you $mine, them $theirs. Each island is a target: '
              'don\'t split your pawns further'
        : 'Pawn islands: you $mine, them $theirs',
    alert,
  );
}

LiveTask? _stopInfiltration(ObjectiveContext x) {
  final r = x.r;
  final k = r.king(mine: true);
  final tk = r.king(mine: false);
  final pawns = r.piecesOf(ch.Chess.PAWN, mine: true);
  if (k == null || tk == null || pawns.isEmpty) return null;
  final target = pawns.reduce(
    (a, b) => squareDistance(tk, a) <= squareDistance(tk, b) ? a : b,
  );
  final theirs = squareDistance(tk, target);
  final ours = squareDistance(k, target);
  final alert = theirs < ours;
  return _watch(
    TaskId.stopInfiltration,
    alert
        ? 'Their king is $theirs steps from your pawn on $target, yours '
              '$ours: get your king between'
        : 'Your king guards the way in (their king $theirs steps from '
              '$target, yours $ours)',
    alert,
    squares: {k, tk, target},
  );
}

/// Pawns of [mine] that can step forward to a square no enemy pawn hits.
int _spareMoves(ObjectiveContext x, {required bool mine}) {
  final r = x.r;
  final up = (mine ? x.playerIsWhite : !x.playerIsWhite) ? 1 : -1;
  var n = 0;
  for (final p in r.piecesOf(ch.Chess.PAWN, mine: mine)) {
    final to = '${p[0]}${int.parse(p[1]) + up}';
    if (!'12345678'.contains(to.substring(1)) || to.length != 2) continue;
    if (x.chess.get(to) != null) continue;
    if (r
        .hitters(to, byMine: !mine)
        .any((a) => r.isType(a, ch.Chess.PAWN, mine: !mine))) {
      continue;
    }
    n++;
  }
  return n;
}

LiveTask? _spareTempi(ObjectiveContext x) {
  if (x.r.officerCount > 0) return null;
  final mine = _spareMoves(x, mine: true);
  final theirs = _spareMoves(x, mine: false);
  final alert = theirs > mine;
  return _watch(
    TaskId.spareTempi,
    alert
        ? 'Spare pawn moves: you $mine, them $theirs. Run out first and your '
              'king must give way (zugzwang): keep yours, use theirs up'
        : 'Spare pawn moves: you $mine, them $theirs (the side that runs '
              'out must give way)',
    alert,
  );
}

LiveTask? _avoidDraw(ObjectiveContext x) {
  if (x.settledDelta < 1) return null;
  final r = x.r;
  final pawns = r.piecesOf(ch.Chess.PAWN, mine: true);
  final heavy =
      r.piecesOf(ch.Chess.ROOK, mine: true).isNotEmpty ||
      r.piecesOf(ch.Chess.QUEEN, mine: true).isNotEmpty;
  final myB = r.bishops(mine: true);
  final theirB = r.bishops(mine: false);
  final myN = r.piecesOf(ch.Chess.KNIGHT, mine: true);
  final pair = myB.length >= 2 || (myB.isNotEmpty && myN.isNotEmpty);
  final onlyBishops =
      r.officers(mine: true).length == 1 &&
      r.officers(mine: false).length == 1 &&
      myB.length == 1 &&
      theirB.length == 1;
  final queening = x.playerIsWhite ? '8' : '1';
  final rookFile = pawns.isNotEmpty && pawns.every((p) => p[0] == pawns[0][0])
      ? pawns.first[0]
      : null;
  final wrongRook =
      !heavy &&
      myN.isEmpty &&
      myB.length == 1 &&
      rookFile != null &&
      'ah'.contains(rookFile) &&
      isLightSquare('$rookFile$queening') != myB.first.light;
  final trap = pawns.isEmpty && !heavy && !pair
      ? 'No pawns left and no mating force: that is a draw. Keep a pawn on'
      : onlyBishops && myB.first.light != theirB.first.light
      ? 'Opposite-colored bishops: even two pawns up is often a draw. Keep '
            'other pieces on, or make passers on both wings'
      : wrongRook
      ? 'Wrong rook pawn: your bishop doesn\'t cover $rookFile$queening, so '
            'their king in the corner draws'
      : null;
  return _watch(
    TaskId.avoidDraw,
    trap ??
        'No drawing trap in sight: go slowly, keep pawns on both wings, '
            'trade pieces',
    trap != null,
  );
}

LiveTask? _tradePawns(ObjectiveContext x, TaskMemory mem) {
  final theirs = x.r.piecesOf(ch.Chess.PAWN, mine: false).length;
  final armed = mem['theirPawns'];
  if (armed is int && theirs < armed) {
    return _goal(
      TaskId.tradePawns,
      'Their pawns are down to $theirs: the draw gets closer',
      true,
    );
  }
  if (x.settledDelta > -1) {
    mem.remove('theirPawns');
    return null;
  }
  mem['theirPawns'] = armed is int ? armed : theirs;
  return _goal(
    TaskId.tradePawns,
    'Behind: trade pawns, not pieces (they have $theirs; with none left '
    'they can\'t win)',
    false,
  );
}

LiveTask? _blockPasser(ObjectiveContext x) {
  final r = x.r;
  final passers = r.passers(mine: false);
  if (passers.isEmpty) return null;
  final p = passers.reduce(
    (a, b) => r.relRank(a, mine: false) >= r.relRank(b, mine: false) ? a : b,
  );
  final up = x.playerIsWhite ? -1 : 1;
  final ahead = [
    for (var rank = int.parse(p[1]) + up; rank >= 1 && rank <= 8; rank += up)
      '${p[0]}$rank',
  ];
  final blocker = ahead.where((sq) {
    final piece = x.chess.get(sq);
    return piece != null && piece.color == x.me;
  }).firstOrNull;
  return _goal(
    TaskId.blockPasser,
    blocker != null
        ? 'Your ${r.nameAt(blocker)} on $blocker stops their passer on $p'
        : 'Stop their passer on $p: put a piece in front of it (the king '
              'is best)',
    blocker != null,
    key: 'blockPasser:$p',
    squares: {p, ...ahead.take(2), ?blocker},
  );
}

/// Done for two plies each time [box] drops below the armed baseline, then
/// re-arms at the new size.
LiveTask _shrinkGoal(
  ObjectiveContext x,
  TaskMemory mem,
  TaskId id,
  Set<String> box, {
  required String open,
  required String Function(int was) shrank,
  Set<String> extra = const {},
}) {
  final n = box.length;
  final armed = mem['box'];
  final at = mem['boxAt'];
  if (armed is int && n < armed) {
    if (at is! int) mem['boxAt'] = x.plies;
    if (at is int && x.plies - at > 2) {
      mem
        ..['box'] = n
        ..remove('boxAt');
    } else {
      return _goal(
        id,
        shrank(armed),
        true,
        key: '${id.name}:$armed',
        squares: {...box, ...extra},
      );
    }
  }
  if (armed is! int || n > armed) mem['box'] = n;
  return _goal(
    id,
    open,
    false,
    key: '${id.name}:${mem['box']}',
    squares: {...box, ...extra},
  );
}

LiveTask? _mateBox(ObjectiveContext x, TaskMemory mem) {
  final kind = mateKind(x);
  if (kind == null) return null;
  final box = kingBox(x);
  final how = switch (kind) {
    MateKind.queen =>
      'keep the queen a knight\'s move from their king as it retreats',
    MateKind.rook =>
      'cut a line with the rook, bring your king, and check when the kings '
          'face each other',
    MateKind.ladder =>
      'one heavy piece fences a line while the other checks on the next',
    MateKind.bishops =>
      'the bishops on neighboring diagonals make a wall, your king takes '
          'the squares in front',
    MateKind.bishopKnight =>
      'your king leads, bishop and knight build the fence on both colors',
  };
  return _shrinkGoal(
    x,
    mem,
    TaskId.mateBox,
    box,
    open:
        'Their king has ${box.length} squares to roam: shrink the box '
        '($how)',
    shrank: (was) => 'The box shrank: ${box.length} squares left (it was $was)',
  );
}

/// Squares their king reaches within [steps] king moves: not through its
/// own pieces, not onto a square the player hits.
Set<String> _kingRoom(ObjectiveContext x, {int steps = 2}) {
  final r = x.r;
  final k = r.king(mine: false);
  if (k == null) return const {};
  final seen = <String>{k};
  var ring = [k];
  for (var i = 0; i < steps; i++) {
    final next = <String>[];
    for (final from in ring) {
      for (final n in _around(from)) {
        if (seen.contains(n)) continue;
        final p = x.chess.get(n);
        if (p != null && p.color != x.me) continue;
        if (r.hitters(n, byMine: true).isNotEmpty) continue;
        seen.add(n);
        next.add(n);
      }
    }
    ring = next;
  }
  return seen..remove(k);
}

/// Attacking: their king is out of its shelter (walked out, shield gone,
/// or under check) with two of the player's pieces on it. Checks alone
/// rarely mate a running king: take its flight squares first.
LiveTask? _mateNet(ObjectiveContext x, TaskMemory mem) {
  if (mateKind(x) != null) return null;
  final r = x.r;
  final tk = r.king(mine: false);
  if (tk == null) return null;
  final zone = {tk, ..._around(tk)};
  final near = [
    for (final sq in r.officers(mine: true))
      if (r.scan.attacksFrom(sq).any(zone.contains)) sq,
  ];
  final check = r.hitters(tk, byMine: true).isNotEmpty;
  final walked = r.relRank(tk, mine: false) >= 3;
  final bare = r.shieldPawns(mine: false).length <= 1 && !walked;
  final open =
      check ||
      walked ||
      (bare && !r.kingTucked(mine: false)) ||
      (bare && near.length >= 3);
  if (open && near.length >= 2) {
    mem['net'] = true;
  } else if (!check && r.kingTucked(mine: false) && !bare) {
    mem
      ..remove('net')
      ..remove('box')
      ..remove('boxAt');
  }
  if (mem['net'] != true) return null;
  final room = _kingRoom(x);
  final flights = [
    for (final s in _around(tk))
      if (room.contains(s)) s,
  ];
  final where = flights.isEmpty
      ? 'it has no flight square now: a check could be mate'
      : 'its flight squares: ${_list(flights.take(4))}';
  return _shrinkGoal(
    x,
    mem,
    TaskId.mateNet,
    room,
    open:
        'Their king is in the open: build a mating net. It reaches '
        '${room.length} squares in two steps ($where). Take squares before '
        'you check; a check that drives it home to its pieces wastes the '
        'attack',
    shrank: (was) =>
        'The net tightens: their king reaches ${room.length} squares in two '
        'steps (it was $was)',
    extra: {tk},
  );
}

LiveTask? _mateEdge(ObjectiveContext x) {
  final kind = mateKind(x);
  final tk = x.r.king(mine: false);
  if (kind == null || tk == null) return null;
  if (kind == MateKind.bishopKnight) {
    final light = x.r.bishops(mine: true).first.light;
    final corners = light ? const ['a8', 'h1'] : const ['a1', 'h8'];
    final near = corners.where((c) => squareDistance(tk, c) <= 1).firstOrNull;
    return _goal(
      TaskId.mateEdge,
      near != null
          ? 'Their king is in the $near corner, your bishop\'s color'
          : 'Drive their king to ${corners.join(' or ')}, the corners your '
                'bishop covers. From the wrong corner the knight walks a W '
                'along the edge; when no knight move helps, wait with the '
                'bishop',
      near != null,
      squares: {tk, ...corners},
    );
  }
  final edge = 'ah'.contains(tk[0]) || '18'.contains(tk[1]);
  return _goal(
    TaskId.mateEdge,
    edge
        ? kind == MateKind.queen
              ? 'Their king is on the edge: stop moving the queen and bring '
                    'your king'
              : 'Their king is on the edge: now the mate'
        : 'Drive their king to the edge: mate only happens there',
    edge,
    squares: {tk},
  );
}

LiveTask? _mateKing(ObjectiveContext x) {
  final kind = mateKind(x);
  if (kind == null || kind == MateKind.ladder) return null;
  final k = x.r.king(mine: true);
  final tk = x.r.king(mine: false);
  if (k == null || tk == null) return null;
  final d = squareDistance(k, tk);
  return _goal(
    TaskId.mateKing,
    d <= 2
        ? kind == MateKind.rook
              ? 'Your king is close: take the opposition (kings facing, one '
                    'square between), then check. If it sidesteps, wait '
                    'with the rook along its line'
              : 'Your king stands close to theirs ($d steps)'
        : 'Bring your king: it is $d steps from theirs, and your '
              '${kind.label} can\'t mate alone',
    d <= 2,
    squares: {k, tk},
  );
}

LiveTask? _noStalemate(ObjectiveContext x) {
  if (mateKind(x) == null) return null;
  final r = x.r;
  final tk = r.king(mine: false);
  if (tk == null) return null;
  final flights = [
    for (final s in _around(tk))
      if (r.hitters(s, byMine: true).isEmpty) s,
  ];
  final check = r.hitters(tk, byMine: true).isNotEmpty;
  final alert = flights.length <= 1 && !check;
  return _watch(
    TaskId.noStalemate,
    !alert
        ? 'Their king has ${flights.length} squares: no stalemate yet'
        : flights.isEmpty
        ? 'Their king has no square: your next move must give it one, or '
              'give check'
        : 'Their king has one square left (${flights.first}): don\'t take '
              'it without check',
    alert,
    squares: {tk, ...flights},
  );
}

// ------------------------------------------------------------- counterplay

LiveTask? _cashTempo(ObjectiveContext x, TaskMemory mem) {
  if (x.phase != GamePhase.opening) return null;
  final repeats = repeatMoves(x, mine: false);
  final lead = x.developed - x.theirDeveloped;
  if (repeats.isNotEmpty || lead >= x.flawBar) mem['cash'] = true;
  if (mem['cash'] != true) return null;
  final done = x.r.castled(mine: true) && x.developed >= 3;
  final first = repeats.firstOrNull;
  final flaw = first != null
      ? 'Their ${x.r.nameAt(first.$1)} on ${first.$1} has moved ${first.$2} '
            'times'
      : 'They are behind in development';
  return _goal(
    TaskId.cashTempo,
    done
        ? 'Developed and castled while they lost time: now open it up'
        : '$flaw: develop and castle before they catch up (you '
              '${x.developed}, them ${x.theirDeveloped})',
    done,
    squares: {?first?.$1},
  );
}

LiveTask? _hitEarlyQueen(ObjectiveContext x) {
  final q = _earlyQueen(x);
  if (q == null) return null;
  final r = x.r;
  final hit = r
      .hitters(q, byMine: true)
      .where(
        (a) =>
            r.isType(a, ch.Chess.KNIGHT, mine: true) ||
            r.isType(a, ch.Chess.BISHOP, mine: true),
      )
      .firstOrNull;
  return _goal(
    TaskId.hitEarlyQueen,
    hit != null
        ? 'Your ${r.nameAt(hit)} hits their queen: a tempo gained'
        : 'Their queen is out early on $q: first check what it threatens, '
              'then hit it with a developing piece, not pawns',
    hit != null,
    key: 'hitEarlyQueen:$q',
    squares: {q, ?hit},
  );
}

LiveTask? _stopCastling(ObjectiveContext x, TaskMemory mem) {
  if (x.phase == GamePhase.endgame) return null;
  final r = x.r;
  final tk = r.king(mine: false);
  if (tk == null || r.castled(mine: false)) return null;
  final home = _rel(x, 'e8');
  final rights = x.chess.fen.split(' ')[2];
  final short = rights.contains(x.playerIsWhite ? 'k' : 'K');
  final long = rights.contains(x.playerIsWhite ? 'q' : 'Q');
  if (tk != home || (!short && !long)) {
    return mem['castling'] == true
        ? _goal(
            TaskId.stopCastling,
            'Their king lost the right to castle',
            true,
            squares: {tk},
          )
        : null;
  }
  mem['castling'] = true;
  final rank = home[1];
  final paths = [
    if (short) ['f$rank', 'g$rank'],
    if (long) ['d$rank', 'c$rank'],
  ];
  bool hit(List<String> path) =>
      path.any((s) => r.hitters(s, byMine: true).isNotEmpty);
  final check = r.hitters(tk, byMine: true).isNotEmpty;
  final done = check || paths.every(hit);
  return _goal(
    TaskId.stopCastling,
    done
        ? 'Their king can\'t castle right now: you hit its path'
        : 'Keep their king in the center: hit '
              '${[for (final p in paths) p.join(' or ')].join(', and ')}',
    done,
    squares: {tk, for (final p in paths) ...p},
  );
}

LiveTask? _hitLoose(ObjectiveContext x) {
  final r = x.r;
  final loose = r.undefended(mine: false);
  final hit = [
    ...r.hanging(mine: false),
    ...loose.where((s) => r.hitters(s, byMine: true).isNotEmpty),
  ].firstOrNull;
  if (hit != null) {
    return _goal(
      TaskId.hitLoose,
      'You hit their ${r.nameAt(hit)} on $hit',
      true,
      key: 'hitLoose:$hit',
      squares: {hit},
    );
  }
  final first = loose.firstOrNull;
  if (first == null) return null;
  return _goal(
    TaskId.hitLoose,
    'Their ${r.nameAt(first)} on $first has no defender: hit it',
    false,
    key: 'hitLoose:$first',
    squares: loose.take(2).toSet(),
  );
}

LiveTask? _paralyze(ObjectiveContext x, TaskMemory mem) {
  final r = x.r;
  final was = mem['shut'];
  if (was is String) {
    if (r.officers(mine: false).contains(was)) {
      final room = r.scan.mobility(was).length;
      final out = room >= 3;
      return _watch(
        TaskId.paralyze,
        out
            ? 'Their ${r.nameAt(was)} on $was got out ($room squares): shut '
                  'it in again or trade it'
            : 'Their ${r.nameAt(was)} on $was has $room '
                  '${room == 1 ? 'square' : 'squares'}: keep it shut in',
        out,
        squares: {was},
      );
    }
    mem.remove('shut');
  }
  final stuck = r.stuckMinors(mine: false);
  if (stuck.isEmpty) return null;
  final (sq, room) = stuck.first;
  mem['shut'] = sq;
  return _watch(
    TaskId.paralyze,
    'Their ${r.nameAt(sq)} on $sq has $room '
    '${room == 1 ? 'square' : 'squares'}: keep it shut in',
    false,
    squares: {sq},
  );
}

// --------------------------------------------------------------- the king

/// Their pieces guarding their king or the squares around it.
List<String> _kingDefenders(ObjectiveContext x) {
  final r = x.r;
  final tk = r.king(mine: false);
  if (tk == null) return const [];
  final zone = {tk, ..._around(tk)};
  return [
    for (final sq in r.officers(mine: false))
      if (r.scan.attacksFrom(sq).any(zone.contains)) sq,
  ];
}

bool _kingOn(ObjectiveContext x, Wing wing) {
  final tk = x.r.king(mine: false);
  return tk != null && (wing == Wing.center || Wing.of(tk) == wing);
}

LiveTask? _removeDefender(ObjectiveContext x, Wing wing, TaskMemory mem) {
  if (!_kingOn(x, wing)) return null;
  final defs = _kingDefenders(x);
  final armed = mem['defenders'];
  if (armed is int && defs.length < armed) {
    return _goal(
      TaskId.removeDefender,
      'A defender of their king is gone (${defs.length} left)',
      true,
      squares: defs.toSet(),
    );
  }
  if (defs.isEmpty) {
    mem.remove('defenders');
    return null;
  }
  mem['defenders'] = armed is int ? armed : defs.length;
  return _goal(
    TaskId.removeDefender,
    'Remove a defender: ${_pieceList(x.r, defs.take(3))} guard their king. '
    'Trade it, chase it, or lure it away',
    false,
    squares: {...defs, ?x.r.king(mine: false)},
  );
}

LiveTask? _isolateKing(ObjectiveContext x, Wing wing, TaskMemory mem) {
  if (!_kingOn(x, wing)) return null;
  final tk = x.r.king(mine: false)!;
  final defs = _kingDefenders(x);
  if (defs.length >= 2) mem['isolate'] = true;
  if (mem['isolate'] != true) return null;
  final far = [
    for (final sq in x.r.officers(mine: false))
      if (squareDistance(sq, tk) >= 4) sq,
  ];
  final done = defs.length <= 1;
  return _goal(
    TaskId.isolateKing,
    done
        ? 'Their king stands nearly alone (${defs.length} '
              '${defs.length == 1 ? 'defender' : 'defenders'} near it)'
        : 'Cut their king off: ${defs.length} pieces guard it'
              '${far.isEmpty ? '' : ', ${far.length} more are far away. Keep those out'}',
    done,
    key: 'isolateKing:${wing.name}',
    squares: {tk, ...far},
  );
}

LiveTask? _undermine(ObjectiveContext x, Wing wing) {
  final r = x.r;
  if (!_kingOn(x, wing) || !r.kingTucked(mine: false)) return null;
  final shield = r.shieldPawns(mine: false);
  if (shield.isEmpty) return null;
  final lever = shield
      .where(
        (p) => r
            .hitters(p, byMine: true)
            .any((a) => r.isType(a, ch.Chess.PAWN, mine: true)),
      )
      .firstOrNull;
  final piled = shield
      .where((p) => r.hitters(p, byMine: true).length >= 2)
      .firstOrNull;
  final hit = lever ?? piled;
  return _goal(
    TaskId.undermineShield,
    hit != null
        ? 'You hit their shield pawn on $hit${lever != null ? ' with a pawn' : ''}'
        : 'Undermine their king\'s pawn cover (${shield.join(', ')}): hit a '
              'shield pawn with a pawn lever or two pieces',
    hit != null,
    key: 'undermineShield:${wing.name}',
    squares: shield.toSet(),
  );
}
