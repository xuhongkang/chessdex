import 'package:chess/chess.dart' as ch;

import 'package:chessdex/engine/stockfish_analyst.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/position_heuristics.dart';
import 'package:chessdex/tactics/move_insight.dart';

/// Something true about the position the coach may talk about. Every point
/// is checked by code (attack maps, exchanges, an engine search); the LLM
/// only rephrases it, so a small model can't misread the board.
class CoachPoint {
  const CoachPoint(
    this.kind,
    this.text,
    this.weight, {
    this.squares = const {},
  });

  final String kind;

  /// Plain, precise sentence. Shown as is when there is no LLM.
  final String text;
  final int weight;
  final Set<String> squares;

  @override
  String toString() => '$kind($weight): $text';
}

/// Engine output for one position, from the player's side.
class EngineView {
  const EngineView({this.best = const [], this.threat = const []});

  /// Best lines for the side to move.
  final List<EngineLine> best;

  /// The other side's best line if it could move now (its threat).
  final List<EngineLine> threat;

  bool get isEmpty => best.isEmpty;
}

/// Engine score (side to move) turned into words for the player.
String evalWords(int score, {required bool playerToMove}) {
  final s = playerToMove ? score : -score;
  if (s.abs() >= 9000) {
    return s > 0 ? 'you have a winning attack' : 'you are in serious danger';
  }
  final a = s.abs();
  final side = s > 0 ? 'better' : 'worse';
  if (a < 40) return 'the position is roughly equal';
  if (a < 120) return 'you are slightly $side';
  if (a < 300) return 'you are clearly $side';
  return s > 0 ? 'you are winning' : 'you are losing';
}

String _region(String sq) => switch (sq[0]) {
  'a' || 'b' || 'c' => 'queenside',
  'd' || 'e' => 'center',
  _ => 'kingside',
};

String _where(String sq) =>
    _region(sq) == 'center' ? 'in the center' : 'on the ${_region(sq)}';

String _pieceName(String? p) => BoardScan.name(p);

/// Ranked talking points for the current position, best first.
List<CoachPoint> coachPoints({
  required String fen,
  required bool playerWhite,
  required GamePhase phase,
  required PositionHeuristics h,
  EngineView engine = const EngineView(),
}) {
  final scan = BoardScan(fen);
  final me = playerWhite;
  final myTurn = scan.whiteToMove == me;
  final out = <CoachPoint>[];
  bool mine(String? p) => p != null && scan.isWhite(p) == me;
  bool theirs(String? p) => p != null && scan.isWhite(p) != me;

  // Pieces of yours that lose material to an exchange right now.
  for (final sq in scan.loose(me).take(2)) {
    final p = scan.at(sq);
    final hit = scan.attackers(sq, !me).length;
    final guard = scan.attackers(sq, me).length;
    out.add(
      CoachPoint(
        'loose',
        guard == 0
            ? 'Your ${_pieceName(p)} on $sq is attacked and nothing defends it.'
            : 'Your ${_pieceName(p)} on $sq is attacked $hit times and '
                  'defended only $guard.',
        myTurn ? 100 : 70,
        squares: {sq},
      ),
    );
  }

  // Engine reads (only meaningful with the player to move).
  if (myTurn && !engine.isEmpty) {
    final best = engine.best;
    final top = best.first;
    final threat = engine.threat.firstOrNull;
    if (threat != null) {
      final gain = threat.score + top.score;
      final move = threat.move;
      final from = move.substring(0, 2);
      final to = move.substring(2, 4);
      final victim = scan.at(to);
      if (threat.mate != null && threat.mate! > 0 && threat.mate! <= 4) {
        final k = scan.kingSquare(me);
        out.add(
          CoachPoint(
            'threat',
            'They are threatening a mating attack on your king.',
            97,
            squares: {?k},
          ),
        );
      } else if (gain >= 150 && mine(victim)) {
        final saidLoose = out.any((o) => o.squares.contains(to));
        if (!saidLoose) {
          out.add(
            CoachPoint(
              'threat',
              'Their ${_pieceName(scan.at(from))} is threatening your '
                  '${_pieceName(victim)} on $to.',
              95,
              squares: {from, to},
            ),
          );
        }
      } else if (gain >= 200) {
        out.add(
          CoachPoint(
            'threat',
            'They have a strong idea brewing ${_where(to)}. '
                'Ask what they want to do next.',
            90,
          ),
        );
      }
    }

    final second = best.length > 1 ? best[1] : null;
    final m = top.move;
    final capture = theirs(scan.at(m.substring(2, 4)));
    if (top.mate != null && top.mate! > 0) {
      out.add(
        const CoachPoint(
          'critical',
          'Their king is in real danger right now. Look at every forcing '
              'idea before anything else.',
          92,
        ),
      );
    } else if (second != null && top.score - second.score >= 150) {
      out.add(
        CoachPoint(
          'critical',
          capture
              ? 'There is something to win on the board right now. Count '
                    'what defends each of their pieces.'
              : 'This is a critical moment: one idea is much stronger than '
                    'the rest. Take your time.',
          85,
        ),
      );
    } else if (best.length >= 3 &&
        (best.first.score - best.last.score).abs() <= 40) {
      out.add(
        const CoachPoint(
          'calm',
          'Several plans work here. No rush: Aagaard\'s question, which '
              'piece is worst? Improve it.',
          30,
        ),
      );
    }

    // Where the good ideas are, when they agree.
    final quiet = [
      for (final l in best)
        if (top.score - l.score <= 60) l.move,
    ];
    if (quiet.length >= 2) {
      final regions = [for (final q in quiet) _where(q.substring(2, 4))];
      final pieces = [for (final q in quiet) scan.at(q.substring(0, 2))];
      final region = regions.first;
      if (regions.every((r) => r == region)) {
        out.add(
          CoachPoint(
            'plan',
            'The important play is $region. How many of your pieces can '
                'reach it?',
            55,
          ),
        );
      }
      final kind = pieces.first?.toLowerCase();
      if (kind != null &&
          'rqb'.contains(kind) &&
          pieces.every((p) => p?.toLowerCase() == kind)) {
        out.add(
          CoachPoint(
            'plan',
            'Your ${_pieceName(kind)}s are the pieces that want more '
                'activity.',
            50,
          ),
        );
      }
      if (pieces.every((p) => p?.toLowerCase() == 'p')) {
        out.add(
          CoachPoint(
            'plan',
            'This position is about pawn moves $region, not piece moves.',
            50,
          ),
        );
      }
    }
  }

  // Pressure around each king.
  final onMe = scan.kingPressure(me);
  if (onMe.length >= 3) {
    out.add(
      CoachPoint(
        'king',
        '${onMe.length} enemy pieces are aiming at the squares around '
            'your king.',
        75,
        squares: {?scan.kingSquare(me), ...onMe},
      ),
    );
  }
  final onThem = scan.kingPressure(!me);
  if (onThem.length >= 3) {
    out.add(
      CoachPoint(
        'king',
        '${onThem.length} of your pieces already aim at the squares around '
            'their king.',
        55,
        squares: {?scan.kingSquare(!me), ...onThem},
      ),
    );
  }

  // Passive minor pieces, by how many squares they really have.
  for (var i = 0; i < 64; i++) {
    final sq = '${String.fromCharCode(97 + i % 8)}${i ~/ 8 + 1}';
    final p = scan.at(sq);
    if (!mine(p)) continue;
    final kind = p!.toLowerCase();
    if (kind == 'b') {
      final moves = scan.mobility(sq).length;
      final blockers = [
        for (final t in scan.attacksFrom(sq))
          if (scan.at(t) case final o? when mine(o) && o.toLowerCase() == 'p')
            t,
      ];
      final home = sq[1] == (me ? '1' : '8');
      if (moves <= 2 && blockers.isNotEmpty && !home) {
        out.add(
          CoachPoint(
            'passive',
            'Your bishop on $sq has only $moves '
                '${moves == 1 ? 'square' : 'squares'}; your own '
                '${blockers.length == 1 ? 'pawn on ${blockers.first} is' : 'pawns on ${blockers.join(' and ')} are'} '
                'in its way.',
            45,
            squares: {sq, ...blockers},
          ),
        );
      }
    } else if (kind == 'n') {
      final moves = scan.mobility(sq).length;
      if ((sq[0] == 'a' || sq[0] == 'h') && moves <= 3) {
        out.add(
          CoachPoint(
            'passive',
            'Your knight on $sq is on the edge and reaches only $moves '
                '${moves == 1 ? 'square' : 'squares'}.',
            40,
            squares: {sq},
          ),
        );
      }
    }
  }

  if (phase == GamePhase.opening) {
    final rank = me ? '1' : '8';
    final home = [
      for (final f in const ['b', 'c', 'f', 'g'])
        if (scan.at('$f$rank') case final p?
            when mine(p) && 'nb'.contains(p.toLowerCase()))
          '$f$rank',
    ];
    if (home.length >= 2) {
      final named = [
        for (final sq in home) '${_pieceName(scan.at(sq))} on $sq',
      ];
      final list = named.length == 2
          ? named.join(' and ')
          : '${named.sublist(0, named.length - 1).join(', ')} and ${named.last}';
      out.add(
        CoachPoint(
          'develop',
          'Your $list have not moved yet.',
          50,
          squares: home.toSet(),
        ),
      );
    }
  }

  // Passed pawns that are already far up the board.
  final passers = {
    true: playerWhite ? h.whitePassedPawns : h.blackPassedPawns,
    false: playerWhite ? h.blackPassedPawns : h.whitePassedPawns,
  };
  for (final sq in passers[false]!) {
    final rel = me ? 9 - int.parse(sq[1]) : int.parse(sq[1]);
    if (rel >= 5) {
      out.add(
        CoachPoint(
          'passer',
          'Their passed pawn on $sq is getting close to promoting. Who '
              'stops it?',
          65,
          squares: {sq},
        ),
      );
    }
  }
  for (final sq in passers[true]!) {
    final rel = me ? int.parse(sq[1]) : 9 - int.parse(sq[1]);
    if (rel >= 5) {
      out.add(
        CoachPoint(
          'passer',
          'Your passed pawn on $sq is far up the board, and no enemy pawn '
              'can stop it.',
          45,
          squares: {sq},
        ),
      );
    }
  }

  // Their isolated or backward pawns that you can already hit.
  for (final sq in h.weakPawnSquares) {
    if (!theirs(scan.at(sq))) continue;
    final hitters = scan.attackers(sq, me);
    if (hitters.isEmpty) continue;
    out.add(
      CoachPoint(
        'target',
        'Their pawn on $sq has no pawn to protect it, and you already hit '
            'it ${hitters.length == 1 ? 'once' : '${hitters.length} times'}.',
        42,
        squares: {sq, ...hitters},
      ),
    );
    break;
  }

  bool has(String kind) => [
    for (var i = 0; i < 64; i++)
      scan.at('${String.fromCharCode(97 + i % 8)}${i ~/ 8 + 1}'),
  ].any((p) => mine(p) && p!.toLowerCase() == kind);

  if (phase != GamePhase.opening) {
    final semi = playerWhite ? h.semiOpenFilesWhite : h.semiOpenFilesBlack;
    for (final f in [...h.openFiles, ...semi]) {
      final file = [for (var r = 1; r <= 8; r++) '$f$r'];
      final rook = file.any((s) {
        final p = scan.at(s);
        return mine(p) && 'rq'.contains(p!.toLowerCase());
      });
      if (!rook && has('r')) {
        out.add(
          CoachPoint(
            'file',
            'The $f-file has none of your pawns on it, and none of your '
                'rooks either.',
            35,
            squares: file.toSet(),
          ),
        );
        break;
      }
    }
    final outposts = h.outpostsFor(playerWhite);
    if (outposts.isNotEmpty && has('n')) {
      out.add(
        CoachPoint(
          'outpost',
          'No enemy pawn can ever chase a piece away from ${outposts.first}.',
          35,
          squares: {outposts.first},
        ),
      );
    }
  }

  out.add(
    const CoachPoint(
      'general',
      'Find your least active piece. What would it take to wake it up?',
      5,
    ),
  );
  out.sort((a, b) => b.weight.compareTo(a.weight));
  return out;
}

/// What the player's last move allowed, read after it was played (the
/// opponent is to move in [fen]).
CoachPoint? slipPoint({
  required String fen,
  required bool playerWhite,
  MoveInsight? insight,
  EngineView engine = const EngineView(),
}) {
  final scan = BoardScan(fen);
  final reply = engine.best.firstOrNull;
  if (reply != null) {
    final to = reply.move.substring(2, 4);
    final victim = scan.at(to);
    if (reply.mate != null && reply.mate! > 0) {
      return CoachPoint(
        'slip',
        'That move let them start a mating attack on your king.',
        100,
        squares: {?scan.kingSquare(playerWhite)},
      );
    }
    if (victim != null && scan.isWhite(victim) == playerWhite) {
      return CoachPoint(
        'slip',
        'That left your ${_pieceName(victim)} on $to without enough '
            'defenders.',
        100,
        squares: {to},
      );
    }
  }
  final note = insight?.note;
  if (note != null && note.startsWith('Hangs the ')) {
    final sq = RegExp(r'[a-h][1-8]$').firstMatch(note)?.group(0);
    return CoachPoint(
      'slip',
      'That move left your ${note.substring(10)} undefended.',
      100,
      squares: {?sq},
    );
  }
  if (note == 'Allows mate in 1') {
    return const CoachPoint(
      'slip',
      'That move left your king open to a quick mate.',
      100,
    );
  }
  return null;
}

/// The move at [ply] of the game, described from the position before it.
String? _moveAt(List<String> uciMoves, int ply, String uci) {
  if (ply >= uciMoves.length || uciMoves[ply] != uci) return null;
  final board = ch.Chess();
  for (final m in uciMoves.take(ply)) {
    final ok = board.move({
      'from': m.substring(0, 2),
      'to': m.substring(2, 4),
      if (m.length > 4) 'promotion': m.substring(4),
    });
    if (!ok) return null;
  }
  return describeMove(board.fen, uci);
}

/// [uci] from the position [fen], in words that follow "the turn where
/// you": which piece, from where, and what it did. Null when [uci] isn't
/// legal there.
String? describeMove(String fen, String uci) {
  final board = ch.Chess();
  if (uci.length < 4 || !board.load(fen)) return null;
  final from = uci.substring(0, 2);
  final to = uci.substring(2, 4);
  final move = board
      .generate_moves()
      .where(
        (m) =>
            m.fromAlgebraic == from &&
            m.toAlgebraic == to &&
            (uci.length < 5 || m.promotion?.name == uci.substring(4)),
      )
      .firstOrNull;
  if (move == null) return null;
  String name(ch.PieceType t) => switch (t) {
    ch.PieceType.KNIGHT => 'knight',
    ch.PieceType.BISHOP => 'bishop',
    ch.PieceType.ROOK => 'rook',
    ch.PieceType.QUEEN => 'queen',
    ch.PieceType.KING => 'king',
    _ => 'pawn',
  };
  final light = (from.codeUnitAt(0) + from.codeUnitAt(1)) % 2 == 1;
  final piece = switch (move.piece) {
    ch.PieceType.PAWN => '${from[0]}-pawn',
    ch.PieceType.BISHOP =>
      '${light ? 'light' : 'dark'}-squared bishop on $from',
    final t => '${name(t)} on $from',
  };
  if (move.flags & ch.Chess.BITS_KSIDE_CASTLE != 0) return 'castled kingside';
  if (move.flags & ch.Chess.BITS_QSIDE_CASTLE != 0) return 'castled queenside';
  final promo = move.promotion == null
      ? ''
      : ' and made a ${name(move.promotion!)}';
  if (move.captured case final taken?) {
    return 'took their ${name(taken)} on $to with your $piece$promo';
  }
  if (move.piece == ch.PieceType.PAWN) {
    return 'pushed your $piece to $to$promo';
  }
  return 'moved your $piece to $to';
}

/// Why a slip mattered, in plain words (no engine numbers).
String _slipWhy(String? note) {
  if (note == null) return '';
  if (note.startsWith('Hangs the ')) {
    return ', which left your ${note.substring(10)} undefended';
  }
  if (note == 'Allows mate in 1') return ', which let them mate next move';
  return '';
}

/// The one takeaway from a finished game, for the results screen.
/// [uciMoves] (the whole game from the start) lets it say which move went
/// wrong in words rather than by number.
CoachPoint gameReview({
  required List<(int, MoveInsight)> mine,
  required int readsMade,
  required int readsAgreed,
  required int tasksDone,
  List<String> uciMoves = const [],
}) {
  final blunders = [
    for (final (ply, i) in mine)
      if (i.grade == MoveGrade.blunder) (ply, i),
  ];
  final mistakes = mine.where((e) => e.$2.grade == MoveGrade.mistake).length;
  final tactics = {
    for (final (_, i) in mine)
      for (final t in i.tactics) t.kind.label.toLowerCase(),
  };
  final great = mine
      .where(
        (e) =>
            e.$2.grade == MoveGrade.great || e.$2.grade == MoveGrade.brilliant,
      )
      .length;
  final parts = <String>[];
  if (blunders.isNotEmpty) {
    final (ply, first) = blunders.first;
    final what = _moveAt(uciMoves, ply, first.uci);
    final when = what == null ? '' : ' on the turn where you $what';
    final why = _slipWhy(first.note);
    parts.add(
      blunders.length == 1
          ? 'One big slip changed the game$when$why.'
          : '${blunders.length} big slips, the first$when$why.',
    );
  } else if (mistakes > 0) {
    parts.add(
      'No big blunders, but $mistakes '
      '${mistakes == 1 ? 'move' : 'moves'} gave away material.',
    );
  } else {
    parts.add('No pieces were given away all game.');
  }
  if (tactics.isNotEmpty) {
    parts.add('You landed: ${tactics.join(', ')}.');
  } else if (great > 0) {
    parts.add('You found $great strong ${great == 1 ? 'move' : 'moves'}.');
  }
  if (readsMade == 1) {
    parts.add(
      readsAgreed == 1
          ? 'The board agreed with your read.'
          : 'The board read it differently from you once.',
    );
  } else if (readsMade > 1) {
    parts.add('The board agreed with $readsAgreed of your $readsMade reads.');
  }
  if (tasksDone > 0) {
    parts.add('$tasksDone ${tasksDone == 1 ? 'task' : 'tasks'} done.');
  }
  return CoachPoint('review', parts.join(' '), 100);
}
