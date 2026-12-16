import 'package:chess/chess.dart' as ch;

import 'package:chessdex/engine/stockfish_analyst.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/i18n/i18n.dart';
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

/// Engine score (side to move) turned into words for the coach model (the
/// prompt stays English).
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

/// A piece letter (either case) as the noun the player reads.
String _pieceName(String? p) => switch (p?.toLowerCase()) {
  'p' => tr('pawn'),
  'n' => tr('knight'),
  'b' => tr('bishop'),
  'r' => tr('rook'),
  'q' => tr('queen'),
  'k' => tr('king'),
  _ => tr('piece'),
};

const _letterOf = {
  'pawn': 'p',
  'knight': 'n',
  'bishop': 'b',
  'rook': 'r',
  'queen': 'q',
  'king': 'k',
};

/// "a and b and c".
String _andAll(List<String> items) =>
    items.reduce((a, b) => tr('{list} and {item}', {'list': a, 'item': b}));

/// "a, b and c".
String _list(List<String> items) => items.length < 3
    ? _andAll(items)
    : tr('{list} and {item}', {
        'list': items
            .sublist(0, items.length - 1)
            .reduce((a, b) => tr('{list}, {item}', {'list': a, 'item': b})),
        'item': items.last,
      });

/// The piece and square named by a "Hangs the knight on e5" insight note.
(String, String)? _hung(String? note) {
  final m = RegExp(r'^Hangs the (\w+) on ([a-h][1-8])$').firstMatch(note ?? '');
  return m == null ? null : (_pieceName(_letterOf[m[1]]), m[2]!);
}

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
            ? tr(
                'Your {piece} on {square} is attacked and nothing defends it.',
                {'piece': _pieceName(p), 'square': sq},
              )
            : trn(
                hit,
                'Your {piece} on {square} is attacked once and defended only {defenders}.',
                'Your {piece} on {square} is attacked {n} times and '
                    'defended only {defenders}.',
                {'piece': _pieceName(p), 'square': sq, 'defenders': guard},
              ),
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
            tr('They are threatening a mating attack on your king.'),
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
              tr('Their {attacker} is threatening your {piece} on {square}.', {
                'attacker': _pieceName(scan.at(from)),
                'piece': _pieceName(victim),
                'square': to,
              }),
              95,
              squares: {from, to},
            ),
          );
        }
      } else if (gain >= 200) {
        out.add(
          CoachPoint('threat', switch (_region(to)) {
            'queenside' => tr(
              'They have a strong idea brewing on the queenside. '
              'Ask what they want to do next.',
            ),
            'center' => tr(
              'They have a strong idea brewing in the center. '
              'Ask what they want to do next.',
            ),
            _ => tr(
              'They have a strong idea brewing on the kingside. '
              'Ask what they want to do next.',
            ),
          }, 90),
        );
      }
    }

    final second = best.length > 1 ? best[1] : null;
    final m = top.move;
    final capture = theirs(scan.at(m.substring(2, 4)));
    if (top.mate != null && top.mate! > 0) {
      out.add(
        CoachPoint(
          'critical',
          tr(
            'Their king is in real danger right now. Look at every forcing '
            'idea before anything else.',
          ),
          92,
        ),
      );
    } else if (second != null && top.score - second.score >= 150) {
      out.add(
        CoachPoint(
          'critical',
          capture
              ? tr(
                  'There is something to win on the board right now. Count '
                  'what defends each of their pieces.',
                )
              : tr(
                  'This is a critical moment: one idea is much stronger than '
                  'the rest. Take your time.',
                ),
          85,
        ),
      );
    } else if (best.length >= 3 &&
        (best.first.score - best.last.score).abs() <= 40) {
      out.add(
        CoachPoint(
          'calm',
          tr(
            'Several plans work here. No rush: Aagaard\'s question, which '
            'piece is worst? Improve it.',
          ),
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
      final side = _region(quiet.first.substring(2, 4));
      if (regions.every((r) => r == region)) {
        out.add(
          CoachPoint('plan', switch (side) {
            'queenside' => tr(
              'The important play is on the queenside. How many of your '
              'pieces can reach it?',
            ),
            'center' => tr(
              'The important play is in the center. How many of your '
              'pieces can reach it?',
            ),
            _ => tr(
              'The important play is on the kingside. How many of your '
              'pieces can reach it?',
            ),
          }, 55),
        );
      }
      final kind = pieces.first?.toLowerCase();
      if (kind != null &&
          'rqb'.contains(kind) &&
          pieces.every((p) => p?.toLowerCase() == kind)) {
        out.add(
          CoachPoint('plan', switch (kind) {
            'r' => tr('Your rooks are the pieces that want more activity.'),
            'q' => tr('Your queens are the pieces that want more activity.'),
            _ => tr('Your bishops are the pieces that want more activity.'),
          }, 50),
        );
      }
      if (pieces.every((p) => p?.toLowerCase() == 'p')) {
        out.add(
          CoachPoint('plan', switch (side) {
            'queenside' => tr(
              'This position is about pawn moves on the queenside, not '
              'piece moves.',
            ),
            'center' => tr(
              'This position is about pawn moves in the center, not piece '
              'moves.',
            ),
            _ => tr(
              'This position is about pawn moves on the kingside, not '
              'piece moves.',
            ),
          }, 50),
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
        trn(
          onMe.length,
          '{n} enemy piece is aiming at the squares around your king.',
          '{n} enemy pieces are aiming at the squares around your king.',
        ),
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
        trn(
          onThem.length,
          '{n} of your pieces already aims at the squares around their king.',
          '{n} of your pieces already aim at the squares around their king.',
        ),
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
            blockers.length == 1
                ? trn(
                    moves,
                    'Your bishop on {square} has only {n} square; your own '
                        'pawn on {pawn} is in its way.',
                    'Your bishop on {square} has only {n} squares; your own '
                        'pawn on {pawn} is in its way.',
                    {'square': sq, 'pawn': blockers.first},
                  )
                : trn(
                    moves,
                    'Your bishop on {square} has only {n} square; your own '
                        'pawns on {pawns} are in its way.',
                    'Your bishop on {square} has only {n} squares; your own '
                        'pawns on {pawns} are in its way.',
                    {'square': sq, 'pawns': _andAll(blockers)},
                  ),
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
            trn(
              moves,
              'Your knight on {square} is on the edge and reaches only {n} '
                  'square.',
              'Your knight on {square} is on the edge and reaches only {n} '
                  'squares.',
              {'square': sq},
            ),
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
        for (final sq in home)
          tr('{piece} on {square}', {
            'piece': _pieceName(scan.at(sq)),
            'square': sq,
          }),
      ];
      out.add(
        CoachPoint(
          'develop',
          tr('Your {pieces} have not moved yet.', {'pieces': _list(named)}),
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
          tr(
            'Their passed pawn on {square} is getting close to promoting. '
            'Who stops it?',
            {'square': sq},
          ),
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
          tr(
            'Your passed pawn on {square} is far up the board, and no enemy '
            'pawn can stop it.',
            {'square': sq},
          ),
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
        trn(
          hitters.length,
          'Their pawn on {square} has no pawn to protect it, and you already '
              'hit it once.',
          'Their pawn on {square} has no pawn to protect it, and you already '
              'hit it {n} times.',
          {'square': sq},
        ),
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
            tr(
              'The {file}-file has none of your pawns on it, and none of your '
              'rooks either.',
              {'file': f},
            ),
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
          tr('No enemy pawn can ever chase a piece away from {square}.', {
            'square': outposts.first,
          }),
          35,
          squares: {outposts.first},
        ),
      );
    }
  }

  out.add(
    CoachPoint(
      'general',
      tr('Find your least active piece. What would it take to wake it up?'),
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
        tr('That move let them start a mating attack on your king.'),
        100,
        squares: {?scan.kingSquare(playerWhite)},
      );
    }
    if (victim != null && scan.isWhite(victim) == playerWhite) {
      return CoachPoint(
        'slip',
        tr('That left your {piece} on {square} without enough defenders.', {
          'piece': _pieceName(victim),
          'square': to,
        }),
        100,
        squares: {to},
      );
    }
  }
  final note = insight?.note;
  if (_hung(note) case (final piece, final sq)) {
    return CoachPoint(
      'slip',
      tr('That move left your {piece} on {square} undefended.', {
        'piece': piece,
        'square': sq,
      }),
      100,
      squares: {sq},
    );
  }
  if (note == 'Allows mate in 1') {
    return CoachPoint(
      'slip',
      tr('That move left your king open to a quick mate.'),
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
  if (move.flags & ch.Chess.BITS_KSIDE_CASTLE != 0) {
    return tr('castled kingside');
  }
  if (move.flags & ch.Chess.BITS_QSIDE_CASTLE != 0) {
    return tr('castled queenside');
  }
  final light = (from.codeUnitAt(0) + from.codeUnitAt(1)) % 2 == 1;
  final piece = switch (move.piece) {
    ch.PieceType.PAWN => tr('{file}-pawn', {'file': from[0]}),
    ch.PieceType.BISHOP =>
      light
          ? tr('light-squared bishop on {square}', {'square': from})
          : tr('dark-squared bishop on {square}', {'square': from}),
    final t => tr('{piece} on {square}', {
      'piece': _pieceName(t.name),
      'square': from,
    }),
  };
  final promoted = move.promotion?.name;
  final args = {
    'piece': piece,
    'square': to,
    'captured': _pieceName(move.captured?.name),
    'promoted': _pieceName(promoted),
  };
  if (move.captured != null) {
    return promoted == null
        ? tr('took their {captured} on {square} with your {piece}', args)
        : tr(
            'took their {captured} on {square} with your {piece} and made a '
            '{promoted}',
            args,
          );
  }
  if (move.piece == ch.PieceType.PAWN) {
    return promoted == null
        ? tr('pushed your {piece} to {square}', args)
        : tr('pushed your {piece} to {square} and made a {promoted}', args);
  }
  return tr('moved your {piece} to {square}', args);
}

/// The review's first sentence: [n] big slips, the first played as [move]
/// (a [describeMove] phrase, when known), and why it mattered, in plain
/// words (no engine numbers).
String _slipSentence(int n, String? move, String? note) {
  final hung = _hung(note);
  final mate = hung == null && note == 'Allows mate in 1';
  final args = {'move': move, 'piece': hung?.$1, 'square': hung?.$2};
  if (n == 1) {
    if (move == null) {
      if (hung != null) {
        return tr(
          'One big slip changed the game, which left your {piece} on '
          '{square} undefended.',
          args,
        );
      }
      if (mate) {
        return tr(
          'One big slip changed the game, which let them mate next move.',
        );
      }
      return tr('One big slip changed the game.');
    }
    if (hung != null) {
      return tr(
        'One big slip changed the game on the turn where you {move}, which '
        'left your {piece} on {square} undefended.',
        args,
      );
    }
    if (mate) {
      return tr(
        'One big slip changed the game on the turn where you {move}, which '
        'let them mate next move.',
        args,
      );
    }
    return tr(
      'One big slip changed the game on the turn where you {move}.',
      args,
    );
  }
  if (move == null) {
    if (hung != null) {
      return trn(
        n,
        '{n} big slip, the first, which left your {piece} on {square} '
            'undefended.',
        '{n} big slips, the first, which left your {piece} on {square} '
            'undefended.',
        args,
      );
    }
    if (mate) {
      return trn(
        n,
        '{n} big slip, the first, which let them mate next move.',
        '{n} big slips, the first, which let them mate next move.',
      );
    }
    return trn(n, '{n} big slip, the first.', '{n} big slips, the first.');
  }
  if (hung != null) {
    return trn(
      n,
      '{n} big slip, the first on the turn where you {move}, which left your '
          '{piece} on {square} undefended.',
      '{n} big slips, the first on the turn where you {move}, which left '
          'your {piece} on {square} undefended.',
      args,
    );
  }
  if (mate) {
    return trn(
      n,
      '{n} big slip, the first on the turn where you {move}, which let them '
          'mate next move.',
      '{n} big slips, the first on the turn where you {move}, which let them '
          'mate next move.',
      args,
    );
  }
  return trn(
    n,
    '{n} big slip, the first on the turn where you {move}.',
    '{n} big slips, the first on the turn where you {move}.',
    args,
  );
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
    parts.add(_slipSentence(blunders.length, what, first.note));
  } else if (mistakes > 0) {
    parts.add(
      trn(
        mistakes,
        'No big blunders, but {n} move gave away material.',
        'No big blunders, but {n} moves gave away material.',
      ),
    );
  } else {
    parts.add(tr('No pieces were given away all game.'));
  }
  if (tactics.isNotEmpty) {
    final landed = tactics.reduce(
      (a, b) => tr('{list}, {item}', {'list': a, 'item': b}),
    );
    parts.add(tr('You landed: {tactics}.', {'tactics': landed}));
  } else if (great > 0) {
    parts.add(
      trn(great, 'You found {n} strong move.', 'You found {n} strong moves.'),
    );
  }
  if (readsMade == 1) {
    parts.add(
      readsAgreed == 1
          ? tr('The board agreed with your read.')
          : tr('The board read it differently from you once.'),
    );
  } else if (readsMade > 1) {
    parts.add(
      trn(
        readsMade,
        'The board agreed with {agreed} of your {n} read.',
        'The board agreed with {agreed} of your {n} reads.',
        {'agreed': readsAgreed},
      ),
    );
  }
  if (tasksDone > 0) {
    parts.add(trn(tasksDone, '{n} task done.', '{n} tasks done.'));
  }
  final gap = I18n.instance.language.isChinese ? '' : ' ';
  return CoachPoint('review', parts.join(gap), 100);
}
