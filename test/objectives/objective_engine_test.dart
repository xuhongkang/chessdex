import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/board_reads.dart';
import 'package:chessdex/objectives/check_prompts.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

/// French Advance: d4/d5 and e5/e6 locked, no open files.
const french =
    'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R w KQkq - 0 6';

/// Central pawns gone, d- and e-files open.
const openCenter =
    'r1bq1rk1/pp3ppp/2n2n2/2b5/2B5/2N2N2/PP3PPP/R1BQ1RK1 w - - 0 9';

/// King's Indian bind: white pawns c4/d5/e4 against d6/e5.
const bind =
    'r1bq1rk1/ppp1npbp/3p1np1/3Pp3/2P1P3/2N2N2/PP2BPPP/R1BQ1RK1 w - - 0 9';

ch.Chess board(String fen) => ch.Chess()..load(fen);

ObjectiveContext ctx(
  String fen, {
  bool white = true,
  GamePhase phase = GamePhase.middlegame,
  int plies = 20,
  int delta = 0,
}) {
  final chess = board(fen);
  return ObjectiveContext(
    chess: chess,
    h: analyzePosition(chess),
    playerIsWhite: white,
    phase: phase,
    plies: plies,
    settledDelta: delta,
  );
}

List<LiveTask> tasks(Lens c, String branch, ObjectiveContext x) =>
    tasksFor(c, branch, x, {});

void main() {
  group('board reads', () {
    test('space counts squares pawns guard in the other half', () {
      final r = BoardReads(board(bind), white: true);
      expect(r.space(mine: true), greaterThan(r.space(mine: false) + 1));
      final start = BoardReads(ch.Chess(), white: true);
      expect(start.space(mine: true), 0);
      expect(start.space(mine: false), 0);
    });

    test('bishops are judged by their pawns and their diagonals', () {
      final white = {
        for (final b in BoardReads(
          board(french),
          white: true,
        ).bishops(mine: true))
          b.square: b,
      };
      // c3, d4, e5 stand on dark squares, but c1-h6 is open: bad on paper.
      expect(white['c1']!.kind, BishopKind.active);
      expect(white['f1']!.kind, BishopKind.good);
      // d5 and e6 hem in c8, and it has no diagonal to work on.
      final black = {
        for (final b in BoardReads(
          board(french),
          white: false,
        ).bishops(mine: true))
          b.square: b,
      };
      expect(black['c8']!.kind, BishopKind.bad);
    });

    test('the Dragon bishop rakes the long diagonal: active, not bad', () {
      // Yugoslav Attack: d6 and e7 share g7's color, but g7-a1 runs through
      // the knights to b2.
      const dragon =
          'r1bq1rk1/pp2ppbp/2np1np1/8/3NP3/2N1BP2/PPPQ2PP/R3KB1R w KQ - 4 9';
      final g7 = BoardReads(
        board(dragon),
        white: false,
      ).bishops(mine: true).firstWhere((b) => b.square == 'g7');
      expect(g7.kind, BishopKind.active);
      expect(g7.reach, greaterThanOrEqualTo(BoardReads.workingReach));
    });

    test('a bishop aimed at a pawn their pawns protect bites on granite', () {
      // d4 is held by c3 and e3; g7 has two squares before it.
      const london =
          'rnbq1rk1/ppp1ppbp/3p1np1/8/3P1B2/2P1PN2/PP3PPP/RN1QKB1R b KQ - 0 6';
      final g7 = BoardReads(
        board(london),
        white: false,
      ).bishops(mine: true).firstWhere((b) => b.square == 'g7');
      expect(g7.kind, BishopKind.granite);
      expect(g7.granite, 'd4');
    });

    test('outposts are holes their pawns can never reach, guarded by ours', () {
      final r = BoardReads(board(french), white: true);
      expect(r.outposts(mine: true), contains('d6'));
      expect(r.outposts(mine: true), isNot(contains('f6')));
    });

    test('a pawn left behind its neighbors with its stop square hit is '
        'backward', () {
      // Black d6 pawn: c- and e-pawns have advanced, white c5? no: d5 is
      // guarded by the e4 pawn.
      final r = BoardReads(
        board('4k3/8/3p4/2p1p3/4P3/8/8/4K3 w - - 0 1'),
        white: true,
      );
      expect(r.backward(mine: false), ['d6']);
      expect(r.isolated(mine: false), isEmpty);
    });

    test('levers and break pushes find pawn contact', () {
      final r = BoardReads(board(french), white: true);
      expect(r.levers(mine: true), [('d4', 'c5')]);
      final pushes = r.breakPushes(mine: true).map((p) => p.$1);
      expect(pushes, contains('c4'));
      final black = BoardReads(board(french), white: false);
      expect(black.breakPushes(mine: true).map((p) => p.$1), contains('f6'));
    });

    test('locked pairs and long diagonals', () {
      final r = BoardReads(board(french), white: true);
      expect(r.lockedPairs(), [('d4', 'd5'), ('e5', 'e6')]);
      expect(BoardReads.onLongDiagonal('g2'), isTrue);
      expect(BoardReads.onLongDiagonal('c4'), isFalse);
    });
  });

  group('maneuvering', () {
    test('the board reads a locked center as closed, open files as open', () {
      expect(readBoard(Lens.maneuvering, ctx(french)).answer, 'closed');
      expect(readBoard(Lens.maneuvering, ctx(openCenter)).answer, 'open');
    });

    test('closed branch arms knight, break and space tasks', () {
      final ids = tasks(
        Lens.maneuvering,
        'closed',
        ctx(french),
      ).map((t) => t.id).toSet();
      expect(ids, containsAll([TaskId.occupyOutpost, TaskId.prepareBreak]));
      expect(ids, contains(TaskId.spaceWatch));
      expect(ids, isNot(contains(TaskId.longDiagonal)));
      final outpost = tasks(
        Lens.maneuvering,
        'closed',
        ctx(french),
      ).firstWhere((t) => t.id == TaskId.occupyOutpost);
      expect(outpost.text, contains('d6'));
      expect(outpost.status, TaskStatus.open);
    });

    test('open branch arms bishop tasks; a bad bishop is named', () {
      final open = tasks(Lens.maneuvering, 'open', ctx(french));
      expect(open.map((t) => t.id), isNot(contains(TaskId.occupyOutpost)));
      final bad = tasks(
        Lens.maneuvering,
        'open',
        ctx(french, white: false),
      ).firstWhere((t) => t.id == TaskId.fixBadBishop);
      expect(bad.text, contains('c8'));
      expect(bad.done, isFalse);
      final diag = tasks(
        Lens.maneuvering,
        'open',
        ctx(openCenter),
      ).firstWhere((t) => t.id == TaskId.longDiagonal);
      expect(diag.status, TaskStatus.open);
    });

    test('the read picks the branch; without one the board does', () {
      final x = ctx(french);
      final board = readBoard(Lens.maneuvering, x);
      expect(branchFor(Lens.maneuvering, x, null, board), 'closed');
      expect(branchFor(Lens.maneuvering, x, 'open', board), 'open');
    });

    test('a knight landing on the outpost completes the task', () {
      final mem = <String, Object?>{};
      final before = tasksFor(
        Lens.maneuvering,
        'closed',
        ctx(french),
        mem,
      ).firstWhere((t) => t.id == TaskId.occupyOutpost);
      expect(before.done, isFalse);
      final after = tasksFor(
        Lens.maneuvering,
        'closed',
        ctx('r1bqkbnr/pp3ppp/2nNp3/2ppP3/3P4/2P5/PP3PPP/RNBQKB1R b KQkq - 0 6'),
        mem,
      ).firstWhere((t) => t.id == TaskId.occupyOutpost);
      expect(after.done, isTrue);
    });

    test('a stuck piece is remembered until it comes to life', () {
      final mem = <String, Object?>{};
      const boxed = '4k3/8/8/8/8/8/1P6/B3K3 w - - 0 1';
      final stuck = tasksFor(
        Lens.maneuvering,
        'open',
        ctx(boxed),
        mem,
      ).firstWhere((t) => t.id == TaskId.worstPiece);
      expect(stuck.text, contains('a1'));
      expect(stuck.done, isFalse);
      const freed = '4k3/8/8/8/8/1P6/8/B3K3 w - - 0 1';
      final free = tasksFor(
        Lens.maneuvering,
        'open',
        ctx(freed),
        mem,
      ).firstWhere((t) => t.id == TaskId.worstPiece);
      expect(free.done, isTrue);
    });
  });

  group('space', () {
    test('the board compares pawn territory', () {
      expect(readBoard(Lens.space, ctx(bind)).answer, 'more');
      expect(readBoard(Lens.space, ctx(bind, white: false)).answer, 'less');
      expect(readBoard(Lens.space, ctx(openCenter)).answer, 'even');
    });

    test('more space watches trades; cramped asks for one', () {
      final mem = <String, Object?>{};
      final keep = tasksFor(
        Lens.space,
        'more',
        ctx(bind),
        mem,
      ).firstWhere((t) => t.id == TaskId.avoidTrades);
      expect(keep.status, TaskStatus.ok);
      // A knight pair comes off.
      final traded = tasksFor(
        Lens.space,
        'more',
        ctx(
          'r1bq1rk1/ppp1npbp/3p2p1/3Pp3/2P1P3/2N5/PP2BPPP/R1BQ1RK1 w - - 0 10',
        ),
        mem,
      ).firstWhere((t) => t.id == TaskId.avoidTrades);
      expect(traded.status, TaskStatus.alert);

      final cramped = tasks(
        Lens.space,
        'less',
        ctx(bind, white: false),
      ).firstWhere((t) => t.id == TaskId.tradeForAir);
      expect(cramped.done, isFalse);
    });
  });

  group('attacking and defending', () {
    // White pieces gather on the black king; black has a rook on the open
    // c-file aiming at white's queenside.
    const kingside =
        '2r2rk1/pp3ppp/4p3/3pP1N1/3P1Q2/3B4/PP3PPP/R4RK1 w - - 0 18';

    test('the attack read follows their king', () {
      expect(readBoard(Lens.attacking, ctx(kingside)).answer, 'kingside');
    });

    test('a kingside attack counts pieces, routes, and the other wing', () {
      final ts = tasks(Lens.attacking, 'kingside', ctx(kingside));
      final mass = ts.firstWhere((t) => t.id == TaskId.massAttack);
      expect(mass.done, isTrue, reason: mass.text);
      final watch = ts.firstWhere((t) => t.id == TaskId.watchCounterplay);
      expect(watch.status, TaskStatus.alert, reason: watch.text);
      expect(watch.text, contains('c-file'));
    });

    test('defending reads where their pieces aim', () {
      expect(
        readBoard(Lens.defending, ctx(kingside, white: false)).answer,
        'kingside',
      );
      expect(readBoard(Lens.defending, ctx(french)).answer, 'quiet');
    });

    test('entry squares: holes in your camp their pieces hit', () {
      // After g3 the h3 square can never be covered by a pawn, and the
      // black bishop on c8 already eyes it.
      const fianchetto = '2b1k3/8/8/8/8/6P1/5P1P/6K1 w - - 0 1';
      final cover = tasks(
        Lens.defending,
        'kingside',
        ctx(fianchetto),
      ).firstWhere((t) => t.id == TaskId.coverEntry);
      expect(cover.text, contains('h3'));
      expect(cover.done, isFalse);
      const covered = '2b1k3/8/8/8/8/6P1/5P1P/5BK1 w - - 0 1';
      final done = tasks(
        Lens.defending,
        'kingside',
        ctx(covered),
      ).firstWhere((t) => t.id == TaskId.coverEntry);
      expect(done.done, isTrue);
    });

    test('prophylaxis names their freeing break', () {
      final stop = tasks(
        Lens.defending,
        'quiet',
        ctx(french),
      ).firstWhere((t) => t.id == TaskId.stopBreak);
      expect(stop.text, anyOf(contains('f6'), contains('c4')));
    });
  });

  group('fundamentals and endgame', () {
    test('the king read follows the side with a clear path', () {
      const ready =
          'rnbqkbnr/pppp1ppp/8/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 2 3';
      final x = ctx(ready, phase: GamePhase.opening, plies: 4);
      expect(readBoard(Lens.fundamentals, x).answer, 'short');
      expect(checkRelevant(Lens.fundamentals, x), isTrue);
      final castle = tasksFor(
        Lens.fundamentals,
        'develop',
        x,
        {},
        read: 'short',
      ).firstWhere((t) => t.id == TaskId.castle);
      expect(castle.text, contains('path is clear'));
    });

    test('opposition in a pawn ending', () {
      const facing = '8/8/4k3/8/4K3/4P3/8/8 b - - 0 1';
      final mine = tasks(
        Lens.endgame,
        'king',
        ctx(facing, phase: GamePhase.endgame),
      ).firstWhere((t) => t.id == TaskId.takeOpposition);
      expect(mine.done, isTrue);
      final theirs = tasks(
        Lens.endgame,
        'king',
        ctx(facing, white: false, phase: GamePhase.endgame),
      ).firstWhere((t) => t.id == TaskId.takeOpposition);
      expect(theirs.done, isFalse);
    });

    test('endgame wakes only in the endgame', () {
      expect(objectiveAwake(Lens.endgame, ctx(french)), isFalse);
      expect(
        objectiveAwake(Lens.endgame, ctx(french, phase: GamePhase.endgame)),
        isTrue,
      );
      expect(objectiveAwake(Lens.attacking, ctx(french)), isTrue);
    });
  });

  LiveTask task(
    Lens c,
    String branch,
    ObjectiveContext x,
    TaskId id, [
    TaskMemory? mem,
  ]) => tasksFor(c, branch, x, mem ?? {}).firstWhere((t) => t.id == id);

  const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  group('piece safety', () {
    /// 3.Ne5?: the knight hangs to Nc6 and nothing guards it.
    const loose =
        'r1bqkbnr/pppp1ppp/2n5/4N3/4P3/8/PPPP1PPP/RNBQKB1R b KQkq - 0 4';

    test('a piece they win by exchange is the read and the task', () {
      final x = ctx(loose, phase: GamePhase.opening, plies: 6);
      expect(readBoard(Lens.pieceSafety, x).answer, 'piece');
      final save = task(Lens.pieceSafety, 'piece', x, TaskId.saveLoose);
      expect(save.done, isFalse);
      expect(save.squares, contains('e5'));
      final watch = task(Lens.pieceSafety, 'piece', x, TaskId.noLoosePieces);
      expect(watch.status, TaskStatus.alert);
    });

    test('untouched home pieces are not loose', () {
      final x = ctx(start, phase: GamePhase.opening, plies: 2);
      expect(
        task(Lens.pieceSafety, 'nothing', x, TaskId.noLoosePieces).status,
        TaskStatus.ok,
      );
      expect(
        task(Lens.pieceSafety, 'nothing', x, TaskId.forkWatch).status,
        TaskStatus.ok,
      );
      final later = ctx(start, phase: GamePhase.middlegame, plies: 2);
      expect(
        task(Lens.pieceSafety, 'nothing', later, TaskId.lineWatch).status,
        TaskStatus.ok,
      );
      expect(readBoard(Lens.pieceSafety, x).answer, 'nothing');
    });

    test('the opening watches queen checks; the middlegame swaps them out', () {
      const f3 =
          'rnbqkbnr/pppp1ppp/8/4p3/4P3/5P2/PPPP2PP/RNBQKBNR w KQkq - 0 3';
      final x = ctx(f3, phase: GamePhase.opening, plies: 3);
      final queen = task(Lens.pieceSafety, 'nothing', x, TaskId.queenChecks);
      expect(queen.status, TaskStatus.alert);
      expect(queen.text, contains('h4'));
      final mid = tasksFor(
        Lens.pieceSafety,
        'nothing',
        ctx(f3, phase: GamePhase.middlegame, plies: 3),
        {},
      ).map((t) => t.id);
      expect(mid, isNot(contains(TaskId.queenChecks)));
    });

    test('a knight fork on the king and rook is found', () {
      const fen = '4k3/8/8/8/1n6/8/8/R3K3 w - - 0 1';
      final x = ctx(fen, phase: GamePhase.endgame, plies: 40);
      final forks = x.r.forks(byMine: false);
      expect(forks.map((f) => f.to), contains('c2'));
      expect(
        forks.firstWhere((f) => f.to == 'c2').targets,
        containsAll(['a1', 'e1']),
      );
      expect(
        task(Lens.pieceSafety, 'fork', x, TaskId.forkWatch).status,
        TaskStatus.alert,
      );
    });

    test('a defender guarding two attacked pawns alone is overloaded', () {
      const fen = '3qk2r/8/8/8/3P3P/5N2/8/6K1 w - - 0 1';
      final x = ctx(fen, phase: GamePhase.middlegame, plies: 30);
      expect(x.r.overloaded(mine: true)['f3'], containsAll(['d4', 'h4']));
      final t = task(Lens.pieceSafety, 'overload', x, TaskId.relieveDefender);
      expect(t.done, isFalse);
      expect(t.squares, containsAll(['f3', 'd4', 'h4']));
    });

    test('questions follow the stage and never ask the same thing twice', () {
      final opening = promptIds(
        Lens.pieceSafety,
        ctx(start, phase: GamePhase.opening, plies: 2),
        answered: true,
      );
      expect(opening, containsAll(['queenCheck', 'fork', 'weakSquare']));
      expect(opening, isNot(contains('overload')));
      final middle = promptIds(
        Lens.pieceSafety,
        ctx(french, phase: GamePhase.middlegame, plies: 20),
        answered: true,
      );
      expect(middle, containsAll(['overload', 'hanging', 'direction']));
      expect(middle, isNot(contains('queenCheck')));

      final x = ctx(french, phase: GamePhase.middlegame, plies: 20);
      expect(promptIds(Lens.maneuvering, x, answered: false), ['structure']);
      expect(
        promptIds(Lens.maneuvering, x, answered: true, basis: 'closed'),
        contains('closedStill'),
      );
      expect(
        promptIds(Lens.maneuvering, x, answered: true, basis: 'open'),
        allOf(isNot(contains('openStill')), contains('minorPiece')),
      );
      for (final id in [...opening, ...middle]) {
        expect(buildPrompt(Lens.pieceSafety, id, x), isNotNull, reason: id);
      }
    });

    test('their checks are counted; 2.f3 allows Qh4+', () {
      const f3 =
          'rnbqkbnr/pppp1ppp/8/4p3/4P3/5P2/PPPP2PP/RNBQKBNR w KQkq - 0 3';
      final x = ctx(f3, phase: GamePhase.opening, plies: 3);
      final checks = task(Lens.pieceSafety, 'king', x, TaskId.coverChecks);
      expect(checks.status, TaskStatus.alert);
      expect(checks.text, contains('1 check'));
      expect(checks.arrows.single.to, 'h4');
      expect(readBoard(Lens.pieceSafety, x).answer, 'king');
    });

    test('a rook lined up on the king through one piece is a pin waiting', () {
      const pin = '4r1k1/8/8/8/8/8/4B3/4K3 w - - 0 1';
      final line = task(Lens.pieceSafety, 'king', ctx(pin), TaskId.lineWatch);
      expect(line.status, TaskStatus.alert);
      expect(line.squares, containsAll(['e8', 'e1']));
    });
  });

  group('coordination', () {
    test('queen and bishop on one diagonal are a battery', () {
      const battery =
          'r1bq1rk1/ppp2ppp/2n2n2/3p4/3P4/2PQ1N2/PPB2PPP/RN3RK1 w - - 0 10';
      final t = task(
        Lens.coordination,
        'kingside',
        ctx(battery),
        TaskId.formBattery,
      );
      expect(t.done, isTrue);
      expect(t.squares, {'c2', 'd3'});
    });

    test('knights: off the rim, into the center', () {
      const rim = 'rnbqkbnr/pppppppp/8/8/8/N4N2/PPPPPPPP/R1BQKB1R w KQkq - 0 3';
      final x = ctx(rim, phase: GamePhase.opening);
      final watch = task(Lens.coordination, 'center', x, TaskId.knightRim);
      expect(watch.status, TaskStatus.alert);
      expect(watch.squares, {'a3'});
      expect(
        task(Lens.coordination, 'center', x, TaskId.centralKnight).done,
        isFalse,
      );

      const central =
          'rnbqkb1r/pppp1ppp/5n2/4N3/4P3/8/PPPP1PPP/RNBQKB1R w - - 0 4';
      final y = ctx(central, phase: GamePhase.opening);
      expect(
        task(Lens.coordination, 'center', y, TaskId.centralKnight).done,
        isTrue,
      );
      expect(
        task(Lens.coordination, 'center', y, TaskId.knightRim).status,
        TaskStatus.ok,
      );
      // For Black, d4 is the 5th rank: central.
      const blackKnight =
          'r1bqkbnr/pppp1ppp/8/4p3/3nP3/5N2/PPPP1PPP/RNBQKB1R w - - 0 4';
      expect(
        task(
          Lens.coordination,
          'center',
          ctx(blackKnight, white: false, phase: GamePhase.opening),
          TaskId.centralKnight,
        ).done,
        isTrue,
      );
    });

    test('a rook on their second rank is on the 7th, for either side', () {
      const seventh = '6k1/1R3ppp/8/8/8/8/1r3PPP/6K1 w - - 0 30';
      expect(
        task(
          Lens.coordination,
          'kingside',
          ctx(seventh),
          TaskId.rookSeventh,
        ).done,
        isTrue,
      );
      expect(
        task(
          Lens.coordination,
          'kingside',
          ctx(seventh, white: false),
          TaskId.rookSeventh,
        ).done,
        isTrue,
      );
      // Not in the opening.
      expect(
        tasks(
          Lens.coordination,
          'kingside',
          ctx(start, phase: GamePhase.opening),
        ).where((t) => t.id == TaskId.rookSeventh),
        isEmpty,
      );
    });
  });

  group('pawn structure', () {
    /// Black: three islands, doubled isolated f-pawns, isolated h-pawn.
    const wrecked = '4k3/pp3p1p/5p2/8/8/8/PPP2PPP/4K3 w - - 0 30';

    test('the read counts islands and weak pawns for each side', () {
      expect(readBoard(Lens.pawnStructure, ctx(wrecked)).answer, 'better');
      expect(
        readBoard(Lens.pawnStructure, ctx(wrecked, white: false)).answer,
        'worse',
      );
    });

    test('a new weakness after the read raises the watch', () {
      final mem = <String, Object?>{};
      const healthy = '4k3/pp3ppp/8/8/8/8/PPP2PPP/4K3 w - - 0 30';
      // gxf3: doubled, isolated f-pawns and a lone h-pawn.
      const broken = '4k3/pp3ppp/8/8/8/5P2/PPP2P1P/4K3 w - - 0 31';
      expect(
        task(
          Lens.pawnStructure,
          'even',
          ctx(healthy),
          TaskId.keepStructure,
          mem,
        ).status,
        TaskStatus.ok,
      );
      final after = task(
        Lens.pawnStructure,
        'even',
        ctx(broken),
        TaskId.keepStructure,
        mem,
      );
      expect(after.status, TaskStatus.alert);
      expect(after.squares, containsAll(['f2', 'f3', 'h2']));
    });

    test('a majority asks to be rolled; a bare weak pawn asks for a guard', () {
      const majority = '4k3/pp3ppp/8/8/8/8/PPP2PPP/4K3 w - - 0 30';
      final roll = task(
        Lens.pawnStructure,
        'even',
        ctx(majority),
        TaskId.useMajority,
      );
      expect(roll.done, isFalse);
      expect(roll.text, contains('queenside majority (3 vs 2)'));

      const iqp = '4k3/pp3ppp/8/8/3P4/8/PP3PPP/4K3 w - - 0 30';
      final guard = task(
        Lens.pawnStructure,
        'worse',
        ctx(iqp),
        TaskId.defendWeakPawn,
      );
      expect(guard.done, isFalse);
      expect(guard.text, contains('d4'));
    });
  });

  group('initiative', () {
    /// Three white minors out, none of Black's, Black king on e8.
    const lead =
        'rnbqkbnr/pppp1ppp/8/4p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 4 4';
    const openE =
        'rnbqkbnr/pppp1ppp/8/8/2B5/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 0 5';

    test('a development lead is the initiative', () {
      final x = ctx(lead, phase: GamePhase.opening, plies: 6);
      expect(readBoard(Lens.initiative, x).answer, 'mine');
      expect(
        readBoard(
          Lens.initiative,
          ctx(lead, white: false, phase: GamePhase.opening, plies: 6),
        ).answer,
        'theirs',
      );
    });

    test('open the center while their king is in it', () {
      final shut = task(
        Lens.initiative,
        'mine',
        ctx(lead, phase: GamePhase.opening, plies: 6),
        TaskId.openCenterLead,
      );
      expect(shut.done, isFalse);
      final open = task(
        Lens.initiative,
        'mine',
        ctx(openE, phase: GamePhase.opening, plies: 8),
        TaskId.openCenterLead,
      );
      expect(open.done, isTrue);
      expect(open.text, contains('e-file'));
    });

    test('a hit on a piece they would lose is a threat', () {
      const loose =
          'r1bqkbnr/pppp1ppp/2n5/4N3/4P3/8/PPPP1PPP/RNBQKB1R b KQkq - 0 4';
      final t = task(
        Lens.initiative,
        'mine',
        ctx(loose, white: false, phase: GamePhase.opening, plies: 6),
        TaskId.makeThreat,
      );
      expect(t.done, isTrue);
      expect(t.text, contains('knight on e5'));
    });

    test('castle against their initiative', () {
      final mem = <String, Object?>{};
      final x = ctx(lead, white: false, phase: GamePhase.opening, plies: 6);
      expect(
        task(Lens.initiative, 'theirs', x, TaskId.castleNow, mem).done,
        isFalse,
      );
      const castled =
          'rnbq1rk1/pppp1ppp/5n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQ - 6 6';
      final y = ctx(castled, white: false, phase: GamePhase.opening, plies: 10);
      expect(
        task(Lens.initiative, 'theirs', y, TaskId.castleNow, mem).done,
        isTrue,
      );
    });
  });

  group('converting', () {
    test('settled material decides the read', () {
      expect(readBoard(Lens.advantage, ctx(french, delta: 3)).answer, 'ahead');
      expect(
        readBoard(Lens.advantage, ctx(french, delta: -2)).answer,
        'behind',
      );
      expect(readBoard(Lens.advantage, ctx(french, delta: 1)).answer, 'even');
    });

    test('two weak pawns on different wings make the second weakness', () {
      const one = '4k3/p6p/8/8/8/8/PPP2PPP/4K3 w - - 0 30';
      final x = ctx(one, delta: 2);
      expect(
        task(Lens.advantage, 'ahead', x, TaskId.secondWeakness).done,
        isTrue,
      );
      const single = '4k3/pp5p/8/8/8/8/PPP2PPP/4K3 w - - 0 30';
      final y = ctx(single, delta: 2);
      expect(
        task(Lens.advantage, 'ahead', y, TaskId.secondWeakness).done,
        isFalse,
      );
    });

    test('a pawn lost after the read raises the keep-pawns watch', () {
      final mem = <String, Object?>{};
      const before = '4k3/pp3ppp/8/8/8/8/PPP2PPP/R3K3 w - - 0 30';
      const after = '4k3/pp3ppp/8/8/8/8/PP3PPP/R3K3 w - - 0 31';
      expect(
        task(
          Lens.advantage,
          'ahead',
          ctx(before, delta: 3),
          TaskId.keepPawns,
          mem,
        ).status,
        TaskStatus.ok,
      );
      expect(
        task(
          Lens.advantage,
          'ahead',
          ctx(after, delta: 2),
          TaskId.keepPawns,
          mem,
        ).status,
        TaskStatus.alert,
      );
    });

    test('behind: one bishop each on opposite colors', () {
      // f1 is light, f8 dark.
      const ocb = '5bk1/5ppp/8/8/8/8/5PPP/5BK1 w - - 0 30';
      expect(
        task(
          Lens.advantage,
          'behind',
          ctx(ocb, delta: -2),
          TaskId.oppositeBishops,
        ).done,
        isTrue,
      );
      const same = '2b3k1/5ppp/8/8/8/8/5PPP/5BK1 w - - 0 30';
      expect(
        task(
          Lens.advantage,
          'behind',
          ctx(same, delta: -2),
          TaskId.oppositeBishops,
        ).done,
        isFalse,
      );
    });

    test('a runner of theirs is counterplay', () {
      const runner = '6k1/8/8/8/2p5/8/5PPP/R5K1 w - - 0 30';
      final t = task(
        Lens.advantage,
        'ahead',
        ctx(runner, delta: 3),
        TaskId.killCounterplay,
      );
      expect(t.status, TaskStatus.alert);
      expect(t.text, contains('c4'));
    });
  });

  test('an early queen raises the queen-home watch', () {
    const early =
        'rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2';
    final t = task(
      Lens.fundamentals,
      'develop',
      ctx(early, phase: GamePhase.opening, plies: 3),
      TaskId.queenHome,
    );
    expect(t.status, TaskStatus.alert);
    expect(t.squares, {'h5'});
  });

  test('a rook between their king and the passer cuts it off', () {
    const cut = '8/8/4k3/P7/8/8/8/2R1K3 w - - 0 50';
    final t = task(
      Lens.endgame,
      'winning',
      ctx(cut, phase: GamePhase.endgame),
      TaskId.cutOffKing,
    );
    expect(t.done, isTrue);
  });

  group('textbook rules', () {
    // Capablanca: in the ending, pawns off your bishop's color.
    const blocked = '6k1/8/8/2p1p3/2P1P3/3B4/8/6K1 w - - 0 40';

    test('fixed pawns on the bishop\'s color block it when not holding', () {
      final t = task(
        Lens.maneuvering,
        'open',
        ctx(blocked, phase: GamePhase.endgame),
        TaskId.bishopGuardsPawns,
      );
      expect(t.done, isFalse);
      expect(t.text, contains('Capablanca'));
    });

    test('holding, pawns on the bishop\'s color make a fortress', () {
      final t = task(
        Lens.maneuvering,
        'open',
        ctx(blocked, phase: GamePhase.endgame, delta: -2),
        TaskId.bishopGuardsPawns,
      );
      expect(t.done, isTrue, reason: t.text);
    });

    test('an early queen counts as hit only by a developing piece', () {
      const pawnHit =
          'rnb1kbnr/ppp1pppp/8/3q4/2P5/8/PP1P1PPP/RNBQKBNR b KQkq - 0 3';
      const knightHit =
          'rnb1kbnr/ppp1pppp/8/3q4/8/2N5/PPPP1PPP/R1BQKBNR b KQkq - 1 3';
      LiveTask hit(String fen) => task(
        Lens.counterplay,
        'tempo',
        ctx(fen, phase: GamePhase.opening, plies: 5),
        TaskId.hitEarlyQueen,
      );
      expect(hit(pawnHit).done, isFalse);
      expect(hit(knightHit).done, isTrue);
    });

    test('a king on a key square of its passer', () {
      const behind = '8/8/4k3/8/4P3/4K3/8/8 w - - 0 50';
      final open = task(
        Lens.endgame,
        'level',
        ctx(behind, phase: GamePhase.endgame),
        TaskId.keySquares,
      );
      expect(open.done, isFalse);
      expect(open.squares, containsAll(['d6', 'e6', 'f6']));
      const ahead = '8/8/3K4/8/4P3/8/8/6k1 w - - 0 50';
      expect(
        task(
          Lens.endgame,
          'level',
          ctx(ahead, phase: GamePhase.endgame),
          TaskId.keySquares,
        ).done,
        isTrue,
      );
    });

    test('opposite bishops with rooks on are no draw yet', () {
      const rooks = '5bk1/r4ppp/8/8/8/8/R4PPP/5BK1 w - - 0 30';
      final t = task(
        Lens.advantage,
        'behind',
        ctx(rooks, delta: -2),
        TaskId.oppositeBishops,
      );
      expect(t.done, isFalse);
      expect(t.text, contains('heavy'));
    });

    test('the side not to move holds the opposition', () {
      const toMove = '8/8/8/4k3/8/4K3/4P3/8 w - - 0 50';
      const waiting = '8/8/8/4k3/8/4K3/4P3/8 b - - 0 50';
      String? read(String fen) => buildPrompt(
        Lens.endgame,
        'opposition',
        ctx(fen, phase: GamePhase.endgame),
      )!.board.answer;
      expect(read(toMove), 'theirs');
      expect(read(waiting), 'mine');
    });

    test('a king in the open asks for a mating net that tightens', () {
      const hunt = '5rr1/ppp2p1p/8/5k2/3Q4/6N1/PPP2PPP/4R1K1 b - - 0 20';
      const tighter = '5rr1/ppp2p1p/R7/5k2/3Q4/6N1/PPP2PPP/6K1 b - - 0 21';
      final mem = <String, Object?>{};
      final first = task(
        Lens.attacking,
        'kingside',
        ctx(hunt, plies: 40),
        TaskId.mateNet,
        mem,
      );
      expect(first.done, isFalse, reason: first.text);
      expect(first.text, contains('mating net'));
      final next = task(
        Lens.attacking,
        'kingside',
        ctx(tighter, plies: 42),
        TaskId.mateNet,
        mem,
      );
      expect(next.done, isTrue, reason: next.text);
    });

    test('a sheltered king asks for no mating net', () {
      expect(
        tasks(
          Lens.attacking,
          'kingside',
          ctx('2r2rk1/pp3ppp/4p3/3p4/3P4/3B4/PP3PPP/R4RK1 w - - 0 18'),
        ).map((t) => t.id),
        isNot(contains(TaskId.mateNet)),
      );
    });

    test('counterplay asks about development in the opening', () {
      final x = ctx(start, phase: GamePhase.opening, plies: 6);
      expect(
        promptIds(Lens.counterplay, x, answered: true),
        containsAll(['main', 'develop', 'castling']),
      );
    });
  });

  test('every objective and branch reads any position without failing', () {
    const fens = [
      start,
      french,
      openCenter,
      bind,
      '8/8/4k3/8/4K3/4P3/8/8 b - - 0 1',
      '6k1/1R3ppp/8/8/8/8/1r3PPP/6K1 w - - 0 30',
      '4k3/8/8/8/8/8/8/4K3 w - - 0 60',
    ];
    for (final fen in fens) {
      for (final white in const [true, false]) {
        for (final phase in GamePhase.values) {
          final x = ctx(fen, white: white, phase: phase);
          for (final c in Lens.values) {
            objectiveAwake(c, x);
            final read = readBoard(c, x);
            expect(read.facts, isNotEmpty, reason: '${c.name} $fen');
            final mem = <String, Object?>{};
            for (final b in c.def.branches) {
              for (final t in tasksFor(c, b.id, x, mem, read: read.answer)) {
                expect(t.text, isNotEmpty, reason: '${c.name}/${b.id}');
              }
            }
          }
        }
      }
    }
  });

  test('every branch task has documentation and every objective a check', () {
    for (final c in Lens.values) {
      expect(c.def.check.options.length, inInclusiveRange(2, 4));
      expect(c.def.branches, isNotEmpty);
      for (final b in c.def.branches) {
        expect(b.tasks, isNotEmpty, reason: '${c.name}/${b.id}');
      }
    }
    for (final t in TaskId.values) {
      expect(t.title, isNotEmpty);
      expect(t.arms, isNotEmpty);
      expect(t.done, isNotEmpty);
    }
    final used = {
      for (final c in Lens.values)
        for (final b in c.def.branches) ...[
          ...b.tasks,
          ...b.opening,
          ...b.endgame,
        ],
    };
    expect(used, containsAll(TaskId.values));
  });
}
