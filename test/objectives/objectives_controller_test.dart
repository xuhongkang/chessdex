import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objectives_controller.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/openings/opening_repository.dart';

import '../support/fake_session.dart';

const french =
    'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R w KQkq - 0 6';
const openCenter =
    'r1bq1rk1/pp3ppp/2n2n2/2b5/2B5/2N2N2/PP3PPP/R1BQ1RK1 w - - 0 9';

void main() {
  late ObjectivesController objs;
  final openings = OpeningRepository();

  Future<void> start(List<Objective> objectives) async {
    objs = ObjectivesController(store: MemObjectivesStore())
      ..trained = objectives;
    await objs.beginGame();
  }

  void at(
    String fen,
    int plies, {
    GamePhase phase = GamePhase.middlegame,
    bool white = true,
  }) => objs.refresh(
    chess: ch.Chess()..load(fen),
    phase: phase,
    playerIsWhite: white,
    uciMoves: List.filled(plies, 'a1a1'),
    openings: openings,
  );

  test(
    'a quick check comes up once the objective wakes, one at a time',
    () async {
      await start([Objective.control, Objective.pressure]);
      at(ch.Chess.DEFAULT_POSITION, 0, phase: GamePhase.opening);
      expect(objs.dueCheck, isNull);
      expect(objs.stateOf(Objective.control).awake, isFalse);

      at(french, 12);
      expect(objs.dueCheck, Objective.control);
      expect(objs.stateOf(Objective.pressure).due, isFalse);
    },
  );

  test('the endgame asks less often and shows fewer tasks', () async {
    const rooks = '8/5pk1/6p1/8/3R4/6P1/5PK1/3r4 w - - 0 40';
    final every = Objective.fundamentals.everyPlies;
    await start([Objective.fundamentals]);
    at(rooks, 60, phase: GamePhase.endgame);
    final s = objs.stateOf(Objective.fundamentals);
    expect(s.due, isTrue);
    objs.answerCheck(Objective.fundamentals, s.prompt!.options.first.id);

    at(rooks, 60 + every, phase: GamePhase.endgame);
    expect(s.due, isFalse, reason: 'the middlegame pace would ask here');
    final later = 60 + max<int>(2 * every, ObjectivesController.endgameGap);
    at(rooks, later, phase: GamePhase.endgame);
    expect(s.due, isTrue);

    for (final st in objs.states.values) {
      expect(
        st.tasks.length,
        lessThanOrEqualTo(ObjectivesController.endgameTasks),
      );
    }
  });

  test('answers steer the branch; open and closed swap the tasks', () async {
    await start([Objective.control]);
    at(french, 12);
    final s = objs.stateOf(Objective.control);
    expect(s.boardBranch, isTrue);
    expect(s.branch, 'closed');

    objs.answerCheck(Objective.control, 'open');
    expect(s.branch, 'open');
    expect(s.boardBranch, isFalse);
    expect(s.tasks.map((t) => t.id), contains(TaskId.aimGoodBishop));
    expect(s.tasks.map((t) => t.id), isNot(contains(TaskId.occupyOutpost)));
    expect(s.boardAtRead!.agrees('open'), isFalse);

    objs.answerCheck(Objective.control, 'closed');
    expect(s.branch, 'closed');
    expect(s.tasks.map((t) => t.id), contains(TaskId.occupyOutpost));
    expect(s.boardAtRead!.agrees('closed'), isTrue);
  });

  test('each ask is a different question that builds on the last', () async {
    await start([Objective.fundamentals]);
    final asked = <String>[];
    var ply = 20;
    for (var i = 0; i < 6; i++) {
      at(french, ply);
      final s = objs.stateOf(Objective.fundamentals);
      expect(s.due, isTrue, reason: 'ask $i at ply $ply');
      asked.add(s.prompt!.id);
      objs.answerCheck(Objective.fundamentals, s.prompt!.options.first.id);
      ply += Objective.fundamentals.everyPlies;
    }
    for (var i = 1; i < asked.length; i++) {
      expect(asked[i], isNot(asked[i - 1]), reason: asked.join(', '));
    }
    expect(asked.toSet().length, greaterThanOrEqualTo(4), reason: '$asked');
  });

  test(
    'an answer leaves "you said / board says" feedback with a tip',
    () async {
      await start([Objective.control]);
      at(french, 12);
      objs.answerCheck(Objective.control, 'open');
      final f = objs.stateOf(Objective.control).feedback!;
      expect(f.you, 'Open');
      expect(f.board, 'Closed');
      expect(f.agrees, isFalse);
      expect(f.tip, contains('knights'));
    },
  );

  test('objectives with the latest task activity come first', () async {
    await start([Objective.control, Objective.pressure, Objective.counter]);
    expect(objs.ordered, objs.trained, reason: 'no activity yet');
    final (a, b, c) = (
      Objective.control,
      Objective.pressure,
      Objective.counter,
    );
    objs.stateOf(a).activity = 1; // a task from A arrives
    objs.stateOf(b).activity = 2; // then one from B
    expect(objs.ordered, [b, a, c]);
    objs.stateOf(a).activity = 3; // A's task done
    expect(objs.ordered, [a, b, c]);
    objs.stateOf(b).activity = 4; // then B's
    expect(objs.ordered, [b, a, c]);

    // A real refresh stamps the objective whose tasks arrived.
    await start([Objective.pressure, Objective.control]);
    at(french, 12);
    final m = objs.stateOf(Objective.control);
    expect(m.tasks, isNotEmpty);
    expect(m.activity, greaterThan(0));
  });

  test(
    'read feedback stays in task mode until dismissed or a move later',
    () async {
      await start([Objective.control]);
      at(french, 12);
      objs.answerCheck(Objective.control, 'open');
      expect(objs.actions, [Objective.control]);
      objs.dismissFeedback(Objective.control);
      expect(objs.actions, isEmpty);

      objs.askNow(Objective.control);
      objs.answerCheck(Objective.control, 'closed');
      at(french, 13);
      expect(objs.actions, [Objective.control]);
      at(french, 12 + ObjectivesController.feedbackPlies);
      expect(objs.actions, isEmpty);
    },
  );

  test('checks recur every few moves, not every move', () async {
    await start([Objective.control]);
    at(french, 12);
    objs.answerCheck(Objective.control, 'closed');
    final every = Objective.control.everyPlies;
    for (var p = 13; p < 12 + every; p++) {
      at(french, p);
      expect(objs.dueCheck, isNull, reason: 'ply $p');
    }
    at(french, 12 + every);
    expect(objs.dueCheck, Objective.control);
    expect(objs.stateOf(Objective.control).dueReason, contains('A few moves'));
  });

  test('a changed structure asks again early, but not right away', () async {
    await start([Objective.control]);
    at(french, 12);
    objs.answerCheck(Objective.control, 'closed');
    at(openCenter, 14);
    expect(objs.dueCheck, isNull);
    at(openCenter, 12 + ObjectivesController.minGap);
    expect(objs.dueCheck, Objective.control);
    expect(
      objs.stateOf(Objective.control).dueReason,
      contains('position changed'),
    );
  });

  test('later steps a check aside; an unanswered check lapses', () async {
    await start([Objective.control, Objective.pressure]);
    at(french, 12);
    objs.snoozeCheck(Objective.control);
    expect(objs.stateOf(Objective.control).due, isFalse);
    // The next objective may ask in its place.
    expect(objs.dueCheck, Objective.pressure);
    objs.snoozeCheck(Objective.pressure);
    at(french, 13);
    expect(objs.dueCheck, isNull);
    at(french, 12 + ObjectivesController.minGap);
    expect(objs.dueCheck, Objective.control);
    at(
      french,
      12 + ObjectivesController.minGap + ObjectivesController.lapsePlies,
    );
    expect(objs.stateOf(Objective.control).due, isFalse);
  });

  test('checks off: the branch follows the board, nothing is asked', () async {
    await start([Objective.control]);
    objs.store.questsEnabled = false;
    at(french, 12);
    expect(objs.dueCheck, isNull);
    expect(objs.stateOf(Objective.control).branch, 'closed');
  });

  test('a finished task counts once, flashes, then makes room', () async {
    await start([Objective.control]);
    objs.store.questsEnabled = false;
    at(french, 12);
    final s = objs.stateOf(Objective.control);
    expect(
      s.tasks.where((t) => t.id == TaskId.occupyOutpost).single.done,
      isFalse,
    );
    const knightIn =
        'r1bqkbnr/pp3ppp/2nNp3/2ppP3/3P4/2P5/PP3PPP/RNBQKB1R b KQkq - 0 6';
    at(knightIn, 13);
    expect(objs.completedNow, contains('occupyOutpost'));
    final done = s.done;
    expect(done, objs.completedNow.length);
    expect(objs.tasksDone, done);
    expect(objs.doneByObjective[Objective.control], done);
    expect(
      s.tasks.where((t) => t.id == TaskId.occupyOutpost).single.done,
      isTrue,
    );

    at(knightIn, 13 + ObjectivesController.flashPlies + 1);
    expect(objs.completedNow, isEmpty);
    expect(s.tasks.map((t) => t.id), isNot(contains(TaskId.occupyOutpost)));

    // The knight leaves: the task re-arms, and finishing again does not
    // count twice.
    at(french, 20);
    expect(
      s.tasks.where((t) => t.id == TaskId.occupyOutpost).single.done,
      isFalse,
    );
    at(knightIn, 21);
    expect(s.done, done);
  });

  test('never more than three tasks per card', () async {
    await start([Objective.control]);
    objs.store.questsEnabled = false;
    at(french, 12);
    final s = objs.stateOf(Objective.control);
    expect(s.tasks.length, lessThanOrEqualTo(ObjectivesController.maxTasks));
  });

  test('reads are tallied and stored for later', () async {
    await start([Objective.control]);
    at(french, 12);
    objs.answerCheck(Objective.control, 'open');
    expect(objs.readTally, (made: 1, agreed: 0));
    expect(objs.store.reads.single.objective, Objective.control);
    expect(objs.store.reads.single.board, 'closed');
  });

  test('coaches set the objectives; no coach gets a pair for the level', () {
    expect(
      objectivesFor(CoachId.priya, CoachLevel.club),
      CoachId.priya.objectives,
    );
    expect(objectivesFor(null, CoachLevel.club), defaultObjectives);
    expect(
      objectivesFor(null, CoachLevel.beginner),
      contains(Objective.fundamentals),
    );
  });

  test('a half-finished exchange does not read as an imbalance', () async {
    await start([Objective.control]);
    final chess = ch.Chess();
    for (final san in ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5', 'a6', 'Bxc6']) {
      chess.move(san);
    }
    objs.refresh(
      chess: chess,
      phase: GamePhase.opening,
      playerIsWhite: true,
      uciMoves: List.filled(7, 'a1a1'),
      openings: openings,
    );
    expect(objs.settledDelta, 0);
  });

  group('store', () {
    test('old quest saves load without crashing and are dropped', () {
      final store = ObjectivesStore()
        ..loadJson({
          'questsEnabled': false,
          'preferredStance': 'attack',
          'lastPositionCharacter': 'closed',
          'questHistory': {
            'g1:chooseStance': {'id': 'chooseStance', 'status': 'answered'},
          },
          'reads': [
            {'game': 'g', 'objective': 'maneuvering', 'read': 'open', 'ply': 9},
            {'game': 'g', 'objective': 'theory', 'read': 'open', 'ply': 3},
            'garbage',
            {'objective': 'space'},
          ],
        });
      expect(store.questsEnabled, isFalse);
      expect(store.reads.single.read, 'open');
      final json = store.toJson();
      expect(json.containsKey('questHistory'), isFalse);
      expect(json.containsKey('preferredStance'), isFalse);
      expect((json['reads'] as List).length, 1);
    });

    test('read history is capped', () {
      final store = ObjectivesStore();
      for (var i = 0; i < ObjectivesStore.maxReads + 5; i++) {
        store.addRead(
          ReadRecord(
            game: 'g',
            objective: Objective.pressure,
            read: 'more',
            ply: i,
          ),
        );
      }
      expect(store.reads.length, ObjectivesStore.maxReads);
      expect(store.reads.first.ply, 5);
    });
  });

  test('task statuses map watch tasks to ok or alert', () {
    expect(TaskId.spaceWatch.kind, TaskKind.watch);
    expect(TaskId.occupyOutpost.kind, TaskKind.goal);
    const t = LiveTask(TaskId.spaceWatch, 'spaceWatch', 'x', TaskStatus.ok);
    expect(t.watch, isTrue);
    expect(t.done, isFalse);
  });
}
