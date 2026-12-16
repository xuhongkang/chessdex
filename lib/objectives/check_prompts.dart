// i18n: content

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/objectives/board_reads.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/pawn_structures.dart';

/// One ask of a quick check. An objective's def holds its main question;
/// prompts vary it by game stage and by the last read (the player's, or the
/// board's when they differed) so the same question doesn't come back
/// every time.
class CheckPrompt {
  CheckPrompt({
    required this.id,
    required this.question,
    required this.options,
    required this.board,
    required this.tipFor,
    this.steer = const {},
    this.main = false,
    this.focus = false,
  });

  final String id;
  final String question;
  final List<CheckOption> options;

  /// The board's own answer to this prompt, right now.
  final BoardRead board;

  /// Branch an answer steers to; answers not listed keep the branch.
  final Map<String, String> steer;

  /// Asks the objective's own question (its answer is the objective's read).
  final bool main;

  /// Options are live tasks: the answer pins one to the top.
  final bool focus;

  /// A tip for an answer, given the board's answer.
  final String Function(String you, String? board) tipFor;

  String tip(String you) => tipFor(you, board.answer);

  String label(String? id) =>
      options.where((o) => o.id == id).firstOrNull?.label ?? '';
}

/// Feedback after an answer: your read beside the board's, and a tip.
class CheckFeedback {
  const CheckFeedback({
    required this.question,
    required this.you,
    required this.board,
    required this.agrees,
    required this.tip,
    required this.facts,
    required this.squares,
    required this.ply,
  });

  final String question;
  final String you;

  /// The board's answer as its option label (null: in between).
  final String? board;
  final bool? agrees;
  final String tip;
  final String facts;
  final Set<String> squares;
  final int ply;
}

/// Prompt ids [c] can ask now, best first. [basis] is the last structure
/// read that counts (maneuvering); [answered] is false before the first
/// answer this game.
List<String> promptIds(
  Lens c,
  ObjectiveContext x, {
  required bool answered,
  String? basis,
  int openTasks = 0,
}) {
  final r = x.r;
  switch (c) {
    case Lens.pieceSafety:
      final theirQueen = r.piecesOf(ch.Chess.QUEEN, mine: false).isNotEmpty;
      final fPawnHome = r.isType(
        weakFSquare(white: x.playerIsWhite),
        ch.Chess.PAWN,
        mine: true,
      );
      return switch (x.phase) {
        GamePhase.opening => [
          'lastMove',
          if (theirQueen) 'queenCheck',
          'fork',
          if (fPawnHome) 'weakSquare',
        ],
        GamePhase.middlegame => [
          'lastMove',
          'overload',
          'hanging',
          'direction',
          'fork',
        ],
        GamePhase.endgame => ['hanging', 'checks', 'fork', 'lastMove'],
      };
    case Lens.maneuvering:
      if (!answered || basis == null) return ['structure'];
      if (x.phase == GamePhase.endgame) {
        return [
          'improve',
          if (r.bishops(mine: true).length == 1) 'bishopEnding',
          if (_minorsMixed(r)) 'minorPiece',
        ];
      }
      final bishop = r.bishops(mine: true).isNotEmpty;
      final minors = _minorsMixed(r);
      final files = x.h.openFiles.isNotEmpty;
      final chain = _chainWing(x) != null;
      return switch (basis) {
        'closed' => [
          'closedStill',
          if (minors) 'minorPiece',
          if (chain) 'chainWing',
          if (bishop) 'bishopKind',
          'improve',
        ],
        // Open lines rarely close again, so nothing asks whether they did.
        'open' => [
          if (files) 'fileOwner',
          if (bishop) 'bishopKind',
          if (minors) 'minorPiece',
          'improve',
        ],
        _ => [
          'semiStill',
          if (files) 'fileOwner',
          if (minors) 'minorPiece',
          if (chain) 'chainWing',
          'improve',
        ],
      };
    case Lens.pawnStructure:
      return [
        if (readStructure(r) != null) 'named',
        'main',
        if (answered && openTasks >= 2) 'focus',
      ];
    case Lens.counterplay:
      final theirKingHome =
          !r.castled(mine: false) && x.h.canCastleFor(!x.playerIsWhite);
      return [
        'main',
        if (answered)
          ...switch (x.phase) {
            GamePhase.opening => [
              'develop',
              if (theirKingHome) 'castling',
              'loose',
            ],
            GamePhase.middlegame => [
              'islands',
              'loose',
              if (theirKingHome) 'castling',
            ],
            GamePhase.endgame => ['islands', 'loose'],
          },
        if (answered && openTasks >= 2) 'focus',
      ];
    case Lens.endgame:
      return [
        'main',
        if (answered && _pawnEnding(r)) 'opposition',
        if (answered && openTasks >= 2) 'focus',
      ];
    default:
      return ['main', if (answered && openTasks >= 2) 'focus'];
  }
}

/// A knight and a bishop both on the board, so comparing them means
/// something.
bool _minorsMixed(BoardReads r) =>
    [
      ...r.piecesOf(ch.Chess.KNIGHT, mine: true),
      ...r.piecesOf(ch.Chess.KNIGHT, mine: false),
    ].isNotEmpty &&
    [...r.bishops(mine: true), ...r.bishops(mine: false)].isNotEmpty;

bool _pawnEnding(BoardReads r) =>
    r.officerCount == 0 &&
    r.king(mine: true) != null &&
    r.king(mine: false) != null;

/// Builds [id] for [c] on the live board. [tasks] feeds the focus prompt.
CheckPrompt? buildPrompt(
  Lens c,
  String id,
  ObjectiveContext x, {
  List<LiveTask> tasks = const [],
}) {
  if (id == 'main') return _main(c, x);
  if (id == 'focus') return _focus(tasks);
  if (c == Lens.pieceSafety) return _safety(id, x);
  if (c == Lens.maneuvering) return _maneuver(id, x);
  if (c == Lens.pawnStructure && id == 'named') return _named(x);
  if (c == Lens.counterplay) return _counter(id, x);
  if (c == Lens.endgame && id == 'opposition') return _opposition(x);
  return null;
}

// --------------------------------------------------------- pawn structure

/// "Which structure is this?": the one on the board plus two others (they
/// rotate with the move count), or none of them. Naming it arms its plan.
CheckPrompt? _named(ObjectiveContext x) {
  final read = readStructure(x.r);
  if (read == null) return null;
  final others = [
    for (final k in PawnStructureKind.values)
      if (k != read.kind) k,
  ];
  final shown = {
    read.kind,
    others[x.plies % others.length],
    others[(x.plies + 1) % others.length],
  }.toList()..sort((a, b) => a.index.compareTo(b.index));
  final plan = Lens.pawnStructure.def.branch(read.branch);
  return CheckPrompt(
    id: 'named',
    question: tr('Which pawn structure is this?'),
    options: [
      for (final k in shown) CheckOption(k.name, k.label),
      const CheckOption('none', 'None of these'),
    ],
    board: BoardRead(read.kind.name, read.facts, squares: read.squares),
    steer: {read.kind.name: read.branch},
    tipFor: (you, b) =>
        tr('{title}. {theory}', {'title': plan.title, 'theory': plan.theory}),
  );
}

const _yesNo = [CheckOption('yes', 'Yes'), CheckOption('no', 'No')];

String _say(bool yes) => yes ? 'yes' : 'no';

String _squares(Iterable<String> sqs) =>
    sqs.isEmpty ? tr('none') : sqs.join(', ');

String _pieceOn(BoardReads r, String sq) =>
    tr('{piece} {square}', {'piece': r.nameAt(sq), 'square': sq});

CheckPrompt _main(Lens c, ObjectiveContext x) {
  final def = c.def;
  final board = readBoard(c, x);
  return CheckPrompt(
    id: 'main',
    question: def.check.question,
    options: def.check.options,
    board: board,
    main: true,
    steer: {for (final o in def.check.options) o.id: o.id},
    tipFor: (you, b) => def.branch(b ?? you).theory,
  );
}

CheckPrompt? _focus(List<LiveTask> tasks) {
  final open = [
    for (final t in tasks)
      if (t.status == TaskStatus.open || t.status == TaskStatus.alert) t,
  ].take(3).toList();
  if (open.length < 2) return null;
  final urgent =
      open.where((t) => t.status == TaskStatus.alert).firstOrNull ?? open.first;
  return CheckPrompt(
    id: 'focus',
    question: tr('Which task comes first?'),
    options: [for (final t in open) CheckOption(t.key, t.id.title)],
    board: BoardRead(urgent.key, urgent.text, squares: urgent.squares),
    focus: true,
    tipFor: (you, b) {
      final pick = open.where((t) => t.key == (b ?? you)).firstOrNull;
      return pick?.id.why ?? '';
    },
  );
}

// ---------------------------------------------------------- piece safety

CheckPrompt? _safety(String id, ObjectiveContext x) {
  final r = x.r;
  switch (id) {
    case 'lastMove':
      final board = readBoard(Lens.pieceSafety, x);
      final def = Lens.pieceSafety.def;
      return CheckPrompt(
        id: id,
        question: def.check.question,
        options: def.check.options,
        board: board,
        main: true,
        steer: const {'piece': 'piece', 'king': 'king', 'nothing': 'nothing'},
        tipFor: (you, b) => switch (b ?? you) {
          'piece' => tr(
            'Something of yours can be taken. Move it, guard it, or trade '
            'it, then check the move doesn\'t loosen something else.',
          ),
          'king' => tr(
            'Checks come first in every calculation. Count theirs before '
            'you look at your own plans.',
          ),
          _ => tr(
            'Quiet moves prepare the next threat. Ask what it wants to do '
            'next move.',
          ),
        },
      );
    case 'queenCheck':
      final checks = r.queenChecks(byMine: false);
      return CheckPrompt(
        id: id,
        question: tr('Can their queen give check next move?'),
        options: _yesNo,
        board: BoardRead(
          _say(checks.isNotEmpty),
          tr('Queen checks: {squares}', {
            'squares': _squares([for (final (_, b) in checks) b]),
          }),
          squares: {
            for (final (a, b) in checks) ...[a, b],
          },
        ),
        steer: const {'yes': 'king'},
        tipFor: (you, b) => b == 'yes'
            ? tr(
                'An early queen check can fork the king and a loose piece. '
                'Know every square it lands on.',
              )
            : tr(
                'No queen check now. Keep pieces off squares the queen can '
                'hit with check next.',
              ),
      );
    case 'fork':
      final forks = r.forks(byMine: false);
      final f = forks.firstOrNull;
      return CheckPrompt(
        id: id,
        question: tr('Do they have a fork next move?'),
        options: _yesNo,
        board: BoardRead(
          _say(f != null),
          f == null
              ? tr('No forking move for them')
              : tr('Their {piece} to {square} hits {targets}', {
                  'piece': r.nameAt(f.from),
                  'square': f.to,
                  'targets': _squares(f.targets),
                }),
          squares: f == null ? const {} : {f.from, f.to, ...f.targets},
        ),
        steer: const {'yes': 'fork'},
        tipFor: (you, b) => b == 'yes'
            ? tr(
                'A fork needs two targets. Move one, guard the landing square, '
                'or cover it with a pawn.',
              )
            : tr(
                'No fork now. Knights and queens fork loose pieces: keep '
                'yours guarded and off squares one piece can hit together.',
              ),
      );
    case 'weakSquare':
      final sq = weakFSquare(white: x.playerIsWhite);
      final hits = r.hitters(sq, byMine: false);
      final guards = r.hitters(sq, byMine: true);
      final n = hits.length;
      return CheckPrompt(
        id: id,
        question: tr('How many of their pieces hit {square}?', {'square': sq}),
        options: const [
          CheckOption('0', 'None'),
          CheckOption('1', 'One'),
          CheckOption('2', 'Two+'),
        ],
        board: BoardRead(
          n == 0 ? '0' : (n == 1 ? '1' : '2'),
          tr('Hitting {square}: {hits} · guarding it: {guards}', {
            'square': sq,
            'hits': _squares(hits),
            'guards': _squares(guards),
          }),
          squares: {sq, ...hits},
        ),
        steer: const {'2': 'weak'},
        tipFor: (you, b) => tr(
          '{square} is guarded only by the king at the start. Match every '
          'attacker with a defender, or castle and close the line.',
          {'square': sq},
        ),
      );
    case 'overload':
      final over = r.overloaded(mine: true);
      final e = over.entries.firstOrNull;
      return CheckPrompt(
        id: id,
        question: tr('Is one of your pieces guarding two things alone?'),
        options: _yesNo,
        board: BoardRead(
          _say(e != null),
          e == null
              ? tr('Every attacked piece has its own guard')
              : tr('{piece} {square} alone guards {squares}', {
                  'piece': r.nameAt(e.key),
                  'square': e.key,
                  'squares': _squares(e.value),
                }),
          squares: e == null ? const {} : {e.key, ...e.value},
        ),
        steer: const {'yes': 'overload'},
        tipFor: (you, b) => b == 'yes'
            ? tr(
                'An overloaded defender can\'t do both jobs: one capture and '
                'the other falls. Add a second guard.',
              )
            : tr(
                'No defender has two jobs. Before you move a guard, check '
                'what else it was holding.',
              ),
      );
    case 'hanging':
      final hang = r.hanging(mine: true);
      return CheckPrompt(
        id: id,
        question: tr('Can they win anything of yours right now?'),
        options: _yesNo,
        board: BoardRead(
          _say(hang.isNotEmpty),
          tr('They win by exchange: {pieces}', {
            'pieces': _squares([for (final sq in hang) _pieceOn(r, sq)]),
          }),
          squares: hang.toSet(),
        ),
        steer: const {'yes': 'piece', 'no': 'nothing'},
        tipFor: (you, b) => b == 'yes'
            ? tr(
                'Count attackers and defenders on each piece: more attackers, '
                'or a cheaper attacker, wins it.',
              )
            : tr(
                'Nothing hangs. Nunn: loose pieces drop off, so keep every '
                'piece guarded.',
              ),
      );
    case 'direction':
      final board = readBoard(Lens.defending, x);
      final king = r.king(mine: true);
      final home = king == null ? null : Wing.of(king).name;
      return CheckPrompt(
        id: id,
        question: tr('Where is their attack heading?'),
        options: const [
          CheckOption('queenside', 'Queenside'),
          CheckOption('center', 'Center'),
          CheckOption('kingside', 'Kingside'),
          CheckOption('quiet', 'Nowhere'),
        ],
        board: board,
        steer: {'quiet': 'nothing', ?home: 'king'},
        tipFor: (you, b) {
          final wing = Wing.byName(b ?? you);
          return wing == null
              ? tr(
                  'Nothing is coming yet. Ask what they want next and cover '
                  'it first.',
                )
              : tr(
                  'Their pieces aim {where}. Cover the entry squares there '
                  'before they arrive, or hit back on the other wing.',
                  {'where': wing.where},
                );
        },
      );
    case 'checks':
      final checks = r.checks(byMine: false);
      return CheckPrompt(
        id: id,
        question: tr('Do they have a check?'),
        options: _yesNo,
        board: BoardRead(
          _say(checks.isNotEmpty),
          tr('Their checks: {count}', {'count': checks.length}),
          squares: {
            for (final (a, b) in checks) ...[a, b],
          },
        ),
        steer: const {'yes': 'king'},
        tipFor: (you, b) => b == 'yes'
            ? tr(
                'In the endgame a check often wins a loose pawn or piece with '
                'it. Know every one.',
              )
            : tr(
                'No checks. Keep your king close to your pawns and off open '
                'lines.',
              ),
      );
  }
  return null;
}

// ------------------------------------------------------------ maneuvering

const _structureOptions = [
  CheckOption('open', 'Open'),
  CheckOption('semi', 'Semi'),
  CheckOption('closed', 'Closed'),
];

String _structureTip(String key) => switch (key) {
  'open' => tr(
    'Open: bishops and rooks rule. Long diagonals, open files, and aim at '
    'the weak squares.',
  ),
  'closed' => tr(
    'Closed: knights beat bishops. Find an outpost, chain your pieces, and '
    'prepare the pawn break.',
  ),
  _ => tr(
    'Semi-open: one file or diagonal decides. Rooks to the half-open file, '
    'and watch for the break that tips it.',
  ),
};

CheckPrompt _structure(
  String id,
  String question,
  List<String> labels,
  ObjectiveContext x,
) {
  final board = readBoard(Lens.maneuvering, x);
  return CheckPrompt(
    id: id,
    question: question,
    options: [
      for (final (i, o) in _structureOptions.indexed)
        CheckOption(o.id, labels[i]),
    ],
    board: board,
    main: true,
    steer: const {'open': 'open', 'semi': 'semi', 'closed': 'closed'},
    tipFor: (you, b) => _structureTip(b ?? you),
  );
}

/// The wing the player's pawn chain points to: the file of their most
/// advanced locked pawn.
Wing? _chainWing(ObjectiveContext x) {
  final r = x.r;
  String? head;
  for (final (a, b) in r.lockedPairs()) {
    for (final p in [a, b]) {
      if (!r.isType(p, ch.Chess.PAWN, mine: true)) continue;
      if (head == null ||
          r.relRank(p, mine: true) > r.relRank(head, mine: true)) {
        head = p;
      }
    }
  }
  if (head == null) return null;
  return 'efgh'.contains(head[0]) ? Wing.kingside : Wing.queenside;
}

CheckPrompt? _maneuver(String id, ObjectiveContext x) {
  final r = x.r;
  switch (id) {
    case 'structure':
      return _structure(id, tr('How open is the center?'), const [
        'Open',
        'Semi',
        'Closed',
      ], x);
    case 'closedStill':
      return _structure(id, tr('Is the center still locked?'), const [
        'Open now',
        'Loosening',
        'Still locked',
      ], x);
    case 'semiStill':
      return _structure(id, tr('Which way is the center going?'), const [
        'Opening up',
        'Staying',
        'Locking',
      ], x);
    case 'minorPiece':
      final s = readBoard(Lens.maneuvering, x).answer;
      return CheckPrompt(
        id: id,
        question: tr('Knight or bishop: which is stronger here?'),
        options: const [
          CheckOption('knight', 'Knight'),
          CheckOption('even', 'Equal'),
          CheckOption('bishop', 'Bishop'),
        ],
        board: BoardRead(
          switch (s) {
            'closed' => 'knight',
            'open' => 'bishop',
            _ => 'even',
          },
          tr(
            'The center reads {structure}: {files} open files, {pairs} '
            'locked pawn pairs',
            {
              'structure': switch (s) {
                null => tr('in between'),
                'open' => tr('open'),
                'semi' => tr('semi'),
                'closed' => tr('closed'),
                _ => s,
              },
              'files': x.h.openFiles.length,
              'pairs': r.lockedPairs().length,
            },
          ),
        ),
        tipFor: (you, b) => switch (b ?? you) {
          'knight' => tr(
            'Locked pawns block bishops and knights jump over them. A bad '
            'bishop is a fair trade for a knight.',
          ),
          'bishop' => tr(
            'Open lines favor bishops: keep the pair, and trade knights '
            'when you can.',
          ),
          _ => tr(
            'Half the lines are open: judge each piece by its squares, not '
            'its name.',
          ),
        },
      );
    case 'chainWing':
      final wing = _chainWing(x);
      return CheckPrompt(
        id: id,
        question: tr('Which way does your pawn chain point?'),
        options: const [
          CheckOption('queenside', 'Queenside'),
          CheckOption('kingside', 'Kingside'),
        ],
        board: BoardRead(
          wing?.name,
          wing == null
              ? tr('No locked chain yet')
              : tr('Your most advanced locked pawn is on the {wing}', {
                  'wing': wing.label,
                }),
        ),
        tipFor: (you, b) => tr(
          'Nimzowitsch: play on the side your chain points to, and break '
          'at the base of theirs.',
        ),
      );
    case 'fileOwner':
      final open = x.h.openFiles;
      int heavy(bool mine) =>
          [for (final f in open) ...r.heavyOn(f, mine: mine)].length;
      final mine = heavy(true), theirs = heavy(false);
      return CheckPrompt(
        id: id,
        question: tr('Who owns the open files?'),
        options: const [
          CheckOption('mine', 'Me'),
          CheckOption('none', 'Nobody'),
          CheckOption('theirs', 'Them'),
        ],
        board: BoardRead(
          mine > theirs ? 'mine' : (theirs > mine ? 'theirs' : 'none'),
          tr(
            'Open files: {files} · your rooks/queens on them: {mine}, '
            'theirs: {theirs}',
            {'files': _squares(open), 'mine': mine, 'theirs': theirs},
          ),
          squares: {
            for (final f in open)
              for (var rank = 1; rank <= 8; rank++) '$f$rank',
          },
        ),
        steer: const {'mine': 'open', 'theirs': 'open'},
        tipFor: (you, b) => switch (b ?? you) {
          'mine' => tr('You own it. Next stop: the 7th rank.'),
          'theirs' => tr(
            'Contest it: put a rook on it, or cover the squares it enters on.',
          ),
          _ => tr('Nobody owns it yet. The first rook there usually keeps it.'),
        },
      );
    case 'improve':
      final pieces = [
        for (final sq in r.officers(mine: true))
          if (!r.isType(sq, ch.Chess.QUEEN, mine: true))
            (sq, r.scan.mobility(sq).length),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      if (pieces.length < 2) return null;
      final shown = pieces.take(3).toList();
      final worst = shown.first;
      return CheckPrompt(
        id: id,
        question: tr('Which piece would you improve first?'),
        options: [
          for (final (sq, _) in shown) CheckOption(sq, _pieceOn(r, sq)),
        ],
        board: BoardRead(
          worst.$1,
          [
            for (final (sq, n) in shown)
              tr('{piece} {square}: {count} squares', {
                'piece': r.nameAt(sq),
                'square': sq,
                'count': n,
              }),
          ].join(' · '),
          squares: {for (final (sq, _) in shown) sq},
        ),
        tipFor: (you, b) => tr(
          'Aagaard: how can I improve this position? Find the worst piece and '
          'give it a job: a post, a file, a diagonal. The way there can run '
          'backward.',
        ),
      );
    case 'bishopEnding':
      final b = r.bishops(mine: true).firstOrNull;
      if (b == null) return null;
      final pawns = r.piecesOf(ch.Chess.PAWN, mine: true);
      final on = pawns.where((p) => isLightSquare(p) == b.light).length;
      final holding = x.settledDelta <= -1;
      final want = holding ? 'same' : 'other';
      return CheckPrompt(
        id: id,
        question: holding
            ? tr('Holding this ending: which color should your pawns stand on?')
            : tr('In this ending, which color should your pawns stand on?'),
        options: const [
          CheckOption('same', 'My bishop\'s color'),
          CheckOption('other', 'The other color'),
        ],
        board: BoardRead(
          want,
          tr('{count} of your {total} pawns stand on your bishop\'s color', {
            'count': on,
            'total': pawns.length,
          }),
          squares: {b.square, ...pawns},
        ),
        tipFor: (you, bo) => holding
            ? tr(
                'Defending, pawns on your bishop\'s color are pawns it can '
                'guard: the fortress idea.',
              )
            : tr(
                'Capablanca: pawns on the other color let your bishop roam and '
                'cover the squares your pawns can\'t. Any pawn fixed there '
                'needs a guard.',
              ),
      );
    case 'bishopKind':
      final bishops = r.bishops(mine: true);
      final bad = bishops.where((b) => b.kind.poor).firstOrNull;
      final good = bishops.where((b) => b.kind.working).firstOrNull;
      String why(BishopRead b) => switch (b.kind) {
        BishopKind.granite => tr('bites on granite at {square}', {
          'square': b.granite,
        }),
        BishopKind.active => tr(
          '{count} center pawns on its color, but it has a working diagonal',
          {'count': b.sameColorCenter},
        ),
        BishopKind.bad => tr(
          '{count} center pawns on its color and no working diagonal',
          {'count': b.sameColorCenter},
        ),
        BishopKind.good => tr('its color is free of your center pawns'),
        BishopKind.neutral => tr('reaches {count} squares forward', {
          'count': b.reach,
        }),
      };
      return CheckPrompt(
        id: id,
        question: tr('Is your bishop good or bad?'),
        options: const [
          CheckOption('good', 'Good'),
          CheckOption('neutral', 'In between'),
          CheckOption('bad', 'Bad'),
        ],
        board: BoardRead(
          bad != null ? 'bad' : (good != null ? 'good' : 'neutral'),
          [
            for (final b in bishops)
              tr('bishop {square}: {why}', {'square': b.square, 'why': why(b)}),
          ].join(' · '),
          squares: {
            for (final b in bishops) b.square,
            for (final b in bishops) ?b.granite,
          },
        ),
        tipFor: (you, b) => switch (b ?? you) {
          'bad' =>
            bad?.kind == BishopKind.granite
                ? tr(
                    'It bites on granite: its diagonal runs into a pawn their '
                    'pawns protect. Reroute it, or break the chain.',
                  )
                : tr(
                    'Silman: your own center pawns sit on its color and block '
                    'it. Trade it, or get it outside the chain.',
                  ),
          'good' =>
            good?.kind == BishopKind.active
                ? tr(
                    'Pawns on its color, but its diagonal works: a bad bishop '
                    'only on paper. Keep that diagonal open.',
                  )
                : tr(
                    'Its color is free of your pawns: aim it at their weak '
                    'squares.',
                  ),
          _ => tr(
            'It\'s neither: one pawn move can make it good or bad. Choose '
            'your pawn moves with it in mind.',
          ),
        },
      );
  }
  return null;
}

// ------------------------------------------------------------- counterplay

CheckPrompt? _counter(String id, ObjectiveContext x) {
  final r = x.r;
  switch (id) {
    case 'develop':
      final mine = x.developed, theirs = x.theirDeveloped;
      return CheckPrompt(
        id: id,
        question: tr('Who is ahead in development?'),
        options: const [
          CheckOption('mine', 'Me'),
          CheckOption('even', 'Even'),
          CheckOption('theirs', 'Them'),
        ],
        board: BoardRead(
          mine > theirs ? 'mine' : (theirs > mine ? 'theirs' : 'even'),
          tr('Minor pieces out: yours {mine}, theirs {theirs}', {
            'mine': mine,
            'theirs': theirs,
          }),
        ),
        steer: const {'mine': 'tempo'},
        tipFor: (you, b) => switch (b ?? you) {
          'mine' => tr(
            'Steinitz: a lead in development is temporary. Open lines toward '
            'their king before they catch up.',
          ),
          'theirs' => tr(
            'Catch up first: develop and castle before you look for their '
            'flaws.',
          ),
          _ => tr('Even: watch for the move that loses them a tempo.'),
        },
      );
    case 'castling':
      final can = x.h.canCastleFor(!x.playerIsWhite);
      final k = r.king(mine: false);
      return CheckPrompt(
        id: id,
        question: tr('Can their king still castle?'),
        options: _yesNo,
        board: BoardRead(
          _say(can),
          can
              ? tr('Their king on {square} keeps its castling rights', {
                  'square': k,
                })
              : tr('Their king on {square} lost its castling rights', {
                  'square': k,
                }),
          squares: {?k},
        ),
        steer: const {'yes': 'king', 'no': 'king'},
        tipFor: (you, b) => b == 'no'
            ? tr(
                'A king stuck in the center is a target: open the center files '
                'while it sits there.',
              )
            : tr(
                'Keep it from castling: a check, or a piece on the square it '
                'crosses, buys you time.',
              ),
      );
    case 'islands':
      final mine = r.islands(mine: true), theirs = r.islands(mine: false);
      return CheckPrompt(
        id: id,
        question: tr('Who has more pawn islands?'),
        options: const [
          CheckOption('mine', 'Me'),
          CheckOption('even', 'Even'),
          CheckOption('theirs', 'Them'),
        ],
        board: BoardRead(
          mine > theirs ? 'mine' : (theirs > mine ? 'theirs' : 'even'),
          tr('Pawn islands: yours {mine}, theirs {theirs}', {
            'mine': mine,
            'theirs': theirs,
          }),
          squares: {
            ...r.piecesOf(ch.Chess.PAWN, mine: true),
            ...r.piecesOf(ch.Chess.PAWN, mine: false),
          },
        ),
        steer: const {'theirs': 'pawns'},
        tipFor: (you, b) => tr(
          'Capablanca: fewer pawn islands is usually better, since each '
          'island needs its own guard. Their extra islands are targets.',
        ),
      );
    case 'loose':
      final loose = r.undefended(mine: false);
      return CheckPrompt(
        id: id,
        question: tr('Do they have a loose piece?'),
        options: _yesNo,
        board: BoardRead(
          _say(loose.isNotEmpty),
          loose.isEmpty
              ? tr('Every piece of theirs is guarded')
              : tr('Unguarded: {squares}', {'squares': _squares(loose)}),
          squares: loose.toSet(),
        ),
        steer: const {'yes': 'pieces'},
        tipFor: (you, b) => tr(
          'Nunn: loose pieces drop off. A double attack on two of them, or one '
          'with a check, wins material.',
        ),
      );
  }
  return null;
}

// --------------------------------------------------------------- endgame

/// Kings on one file or rank with an odd number of squares between: the
/// side not to move holds the opposition.
CheckPrompt? _opposition(ObjectiveContext x) {
  final r = x.r;
  final k = r.king(mine: true), tk = r.king(mine: false);
  if (k == null || tk == null) return null;
  final df = (k.codeUnitAt(0) - tk.codeUnitAt(0)).abs();
  final dr = (k.codeUnitAt(1) - tk.codeUnitAt(1)).abs();
  final gap = df == 0 ? dr : (dr == 0 ? df : 0);
  final facing = gap >= 2 && gap.isEven;
  final playerToMove = (x.chess.turn == ch.Color.WHITE) == x.playerIsWhite;
  final answer = !facing ? 'none' : (playerToMove ? 'theirs' : 'mine');
  return CheckPrompt(
    id: 'opposition',
    question: tr('Who has the opposition?'),
    options: const [
      CheckOption('mine', 'Me'),
      CheckOption('none', 'Nobody'),
      CheckOption('theirs', 'Them'),
    ],
    board: BoardRead(
      answer,
      !facing
          ? tr(
              'Kings on {mine} and {theirs} are not on one file or rank with '
              'an odd gap',
              {'mine': k, 'theirs': tk},
            )
          : playerToMove
          ? tr(
              'Kings on {mine} and {theirs} face each other with {count} '
              'squares between; you are to move',
              {'mine': k, 'theirs': tk, 'count': gap - 1},
            )
          : tr(
              'Kings on {mine} and {theirs} face each other with {count} '
              'squares between; they are to move',
              {'mine': k, 'theirs': tk, 'count': gap - 1},
            ),
      squares: {k, tk},
    ),
    tipFor: (you, b) => tr(
      'Kings facing with an odd number of squares between: the side NOT '
      'to move holds the opposition, and the other king must give way. '
      'With spare pawn moves you can hand the move back.',
    ),
  );
}
