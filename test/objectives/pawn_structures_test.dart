import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/board_reads.dart';
import 'package:chessdex/objectives/check_prompts.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/pawn_structures.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

/// Queen's Gambit Accepted: White's d4 has no c- or e-pawn beside it.
const iqp = 'r1bq1rk1/pp2bppp/2n1pn2/8/3P4/2NB1N2/PP3PPP/R1BQ1RK1 w - - 0 10';

/// Queen's Gambit Declined, Exchange: d4/e3 against c6/d5.
const carlsbad =
    'r1bq1rk1/pp1nbppp/2p2n2/3p4/3P4/2NBPN2/PP3PPP/R2QKB1R w KQ - 0 9';

/// Accelerated Dragon: c4/e4 against d6, no d-pawn for White.
const maroczy =
    'r1bq1rk1/pp2ppbp/3p1np1/8/2P1P3/2N1B3/PP2BPPP/R2QK2R w KQ - 0 10';

/// Hanging c4/d4 with no b- or e-pawn.
const hanging = 'r2q1rk1/p3bppp/1p2pn2/8/2PP4/5N2/P4PPP/R2Q1RK1 w - - 0 14';

/// French Advance chain (d4-e5 against d5-e6).
const french =
    'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R w KQkq - 0 6';

ch.Chess board(String fen) => ch.Chess()..load(fen);

ObjectiveContext ctx(String fen, {bool white = true, int plies = 20}) {
  final chess = board(fen);
  return ObjectiveContext(
    chess: chess,
    h: analyzePosition(chess),
    playerIsWhite: white,
    phase: GamePhase.middlegame,
    plies: plies,
    settledDelta: 0,
  );
}

StructureRead? read(String fen, {bool white = true}) =>
    readStructure(BoardReads(board(fen), white: white));

void main() {
  test('named structures are read from either side', () {
    expect(read(iqp)!.kind, PawnStructureKind.iqp);
    expect(read(iqp)!.branch, 'iqp');
    expect(read(iqp, white: false)!.branch, 'vsIqp');
    expect(read(carlsbad)!.branch, 'minority');
    expect(read(carlsbad, white: false)!.branch, 'vsMinority');
    expect(read(maroczy)!.branch, 'maroczy');
    expect(read(maroczy, white: false)!.branch, 'vsMaroczy');
    expect(read(hanging)!.branch, 'hanging');
    expect(read(hanging, white: false)!.branch, 'vsHanging');
    expect(read(french)!.branch, 'chain');
    expect(read(french, white: false)!.branch, 'chain');
    expect(readStructure(BoardReads(ch.Chess(), white: true)), isNull);
  });

  test('naming the structure steers the objective to its plan', () {
    final x = ctx(carlsbad);
    expect(
      promptIds(Objective.pawnStructure, x, answered: false).first,
      'named',
    );
    final p = buildPrompt(Objective.pawnStructure, 'named', x)!;
    expect(p.options.map((o) => o.id), contains('carlsbad'));
    expect(p.options.last.id, 'none');
    expect(p.board.answer, 'carlsbad');
    expect(p.steer, {'carlsbad': 'minority'});
    expect(
      branchFor(Objective.pawnStructure, x, 'minority', p.board),
      'minority',
    );
    // Once the structure is gone, the plan goes with it.
    final start = ctx(
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    );
    expect(
      branchFor(Objective.pawnStructure, start, 'minority', p.board),
      isNot('minority'),
    );
  });

  test('the minority attack asks for b4-b5 against c6', () {
    final t = tasksFor(
      Objective.pawnStructure,
      'minority',
      ctx(carlsbad),
      {},
    ).firstWhere((t) => t.id == TaskId.minorityAttack);
    expect(t.done, isFalse);
    expect(t.text, contains('b5'));
    expect(t.text, contains('c6'));
  });

  test('the isolated pawn owner prepares d4-d5', () {
    final t = tasksFor(
      Objective.pawnStructure,
      'iqp',
      ctx(iqp),
      {},
    ).firstWhere((t) => t.id == TaskId.freeIqp);
    expect(t.done, isFalse);
    expect(t.text, contains('d4-d5'));
    final vs = tasksFor(
      Objective.pawnStructure,
      'vsIqp',
      ctx(iqp, white: false),
      {},
    ).map((t) => t.id);
    expect(vs, containsAll([TaskId.blockadePawn, TaskId.tradeDown]));
  });

  test('attack setups: Greek gift and the fianchetto lever', () {
    // Bd3 aims at h7, Nf3 reaches g5, no knight on f6.
    const greek =
        'r1bq1rk1/pp1nbppp/2p1p3/3pP3/3P4/2NB1N2/PP3PPP/R2QK2R w KQ - 0 10';
    final gift = tasksFor(
      Objective.attacking,
      'kingside',
      ctx(greek),
      {},
    ).firstWhere((t) => t.id == TaskId.greekGift);
    expect(gift.done, isTrue);

    // Dragon: their king behind g6, ours on c1, h-pawn still home.
    const dragon =
        'r1bq1rk1/pp2ppbp/2np1np1/8/3NP3/2N1BP2/PPPQ2PP/2KR1B1R w - - 0 10';
    final lever = tasksFor(
      Objective.attacking,
      'kingside',
      ctx(dragon),
      {},
    ).firstWhere((t) => t.id == TaskId.fianchettoLever);
    expect(lever.done, isFalse);
    expect(lever.text, contains('h5'));
  });
}
