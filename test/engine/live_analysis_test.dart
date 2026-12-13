import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/live_analysis.dart';
import 'package:chessdex/tactics/move_insight.dart';

import '../support/fake_session.dart';

/// Engine double: records commands; the test says what it prints.
class FakePipe implements UciPipe {
  final sent = <String>[];
  final _out = StreamController<String>.broadcast(sync: true);
  bool closed = false;

  @override
  Stream<String> get lines => _out.stream;

  @override
  void send(String command) {
    sent.add(command);
    if (command == 'isready') scheduleMicrotask(() => _out.add('readyok'));
  }

  void say(String line) => _out.add(line);

  void info(int depth, int cp) =>
      say('info depth $depth multipv 1 score cp $cp nodes 1 pv e2e4');

  List<String> get searched => [
    for (final c in sent)
      if (c.startsWith('position fen ')) c.substring(13),
  ];

  int get stops => sent.where((c) => c == 'stop').length;

  @override
  Future<void> close() async => closed = true;
}

String fenAfter(List<String> sans) {
  final g = ch.Chess();
  for (final s in sans) {
    g.move(s);
  }
  return g.fen;
}

void main() {
  late FakePipe pipe;
  late LiveAnalysis live;

  setUp(() {
    pipe = FakePipe();
    live = LiveAnalysis(connect: () async => pipe);
  });

  tearDown(() => live.dispose());

  test('keeps the deepest evaluation, from White\'s side', () async {
    final fen = fenAfter(['e4']);
    live.watch(fen);
    await pumpEventQueue();
    expect(pipe.searched, [fen]);
    expect(pipe.sent.last, 'go depth 22');

    pipe.info(8, 30);
    pipe.say(
      'info depth 9 seldepth 12 multipv 1 score cp 40 lowerbound pv e7e5',
    );
    expect(live.evalOf(fen)!.white, -30, reason: 'Black to move');
    expect(live.evalOf(fen)!.depth, 8);
    expect(live.evalOf(fen)!.sure, isFalse);

    pipe.info(18, 20);
    expect(live.evalOf(fen)!.depth, 18);
    expect(live.evalOf(fen)!.sure, isTrue);

    pipe.say('info depth 19 multipv 1 score mate 2 pv d8h4');
    expect(live.evalOf(fen)!.white, -9998);
  });

  test('a new position stops the old search before the next one', () async {
    final a = fenAfter(['e4']);
    final b = fenAfter(['e4', 'e5']);
    final c = fenAfter(['e4', 'e5', 'Nf3']);
    final d = fenAfter(['e4', 'e5', 'Nf3', 'Nc6']);
    live.watch(a);
    await pumpEventQueue();
    pipe.info(6, 25);

    live
      ..watch(b)
      ..watch(c)
      ..watch(d);
    await pumpEventQueue();
    expect(pipe.searched, [a], reason: 'nothing starts until a has stopped');
    expect(pipe.stops, greaterThan(0));

    pipe.info(7, 26);
    expect(live.evalOf(a)!.depth, 7, reason: 'late lines belong to a');
    expect(live.evalOf(d), isNull);

    pipe.say('bestmove e7e5');
    expect(pipe.searched, [a, d], reason: 'b and c were passed by');
    pipe.info(5, 10);
    expect(live.evalOf(d)!.depth, 5);
    expect(live.evalOf(a)!.depth, 7);
  });

  test('watching the position already searched sends nothing', () async {
    final a = fenAfter(['d4']);
    live
      ..watch(a)
      ..watch(a);
    await pumpEventQueue();
    expect(pipe.searched, [a]);
    expect(pipe.stops, 0);
  });

  test('finished games need no search', () async {
    final mate = fenAfter(['f3', 'e5', 'g4', 'Qh4#']);
    live.watch(mate);
    await pumpEventQueue();
    expect(pipe.searched, isEmpty);
    expect(live.evalOf(mate)!.white, -10000);
    expect(live.evalOf(mate)!.sure, isTrue);
  });

  test('dispose closes the engine', () async {
    live.watch(fenAfter(['e4']));
    await pumpEventQueue();
    live.dispose();
    expect(pipe.closed, isTrue);
    live = LiveAnalysis(connect: () async => FakePipe());
  });

  group('engine grades', () {
    const quiet = MoveInsight(uci: 'e2e4', byWhite: true);

    test('the quick read is unsure until the engine is deep enough', () {
      expect(quiet.unsure, isFalse, reason: 'no engine: the read is final');
      expect(quiet.withDepth(0).unsure, isTrue);
      expect(quiet.withEngine(before: 20, after: 10, depth: 12).unsure, isTrue);
      expect(
        quiet.withEngine(before: 20, after: 10, depth: 18).unsure,
        isFalse,
      );
    });

    test('the engine finds what the quick read missed', () {
      final g = quiet.withEngine(before: 30, after: -400, depth: 18);
      expect(g.grade, MoveGrade.blunder);
      expect(g.note, isNotNull);
      final black = const MoveInsight(
        uci: 'e7e5',
        byWhite: false,
      ).withEngine(before: 0, after: 150, depth: 18);
      expect(black.grade, MoveGrade.mistake);
    });

    test('the engine clears criticism of a sound move', () {
      const harsh = MoveInsight(
        uci: 'f3e5',
        byWhite: true,
        grade: MoveGrade.blunder,
        note: 'Hangs the knight',
      );
      final g = harsh.withEngine(before: 50, after: 45, depth: 20);
      expect(g.grade, isNull);
      expect(g.note, isNull);
      expect(
        harsh.withEngine(before: 50, after: -500, depth: 20).note,
        'Hangs the knight',
      );
    });

    test('praise needs the engine to agree; book stays book', () {
      const praised = MoveInsight(
        uci: 'd1h5',
        byWhite: true,
        grade: MoveGrade.great,
      );
      expect(
        praised.withEngine(before: 0, after: 5, depth: 20).grade,
        MoveGrade.great,
      );
      expect(
        praised.withEngine(before: 0, after: -40, depth: 20).grade,
        isNull,
      );
      const book = MoveInsight(
        uci: 'e2e4',
        byWhite: true,
        grade: MoveGrade.book,
      );
      final b = book.withEngine(before: 0, after: -300, depth: 4);
      expect(b.grade, MoveGrade.book);
      expect(b.unsure, isFalse);
    });
  });

  test('the session regrades moves as the live search deepens', () async {
    final h = await SessionHarness.start(live: live);
    final s = h.session;
    Future<void> move(List<String> sans) async {
      await h.play(sans);
      pipe.say('bestmove 0000');
      await pumpEventQueue();
    }

    await move(['e4', 'e5', 'Qh5', 'Nc6']);
    expect(pipe.searched.last, s.chess.fen);
    expect(
      pipe.searched,
      isNot(contains(fenAfter(['e4', 'e5', 'Qh5']))),
      reason: 'positions the game rushed past are never searched',
    );
    expect(s.insights[3]!.unsure, isTrue);
    pipe.info(20, 10);

    await move(['Qxe5+']);
    expect(s.insights[4]!.unsure, isTrue, reason: 'nothing on Qxe5 yet');
    pipe.info(8, 500);
    expect(s.insights[4]!.depth, 8);
    expect(s.insights[4]!.unsure, isTrue);
    pipe.info(20, 600);
    final graded = s.insights[4]!;
    expect(graded.grade, MoveGrade.blunder);
    expect(graded.depth, 20);
    expect(graded.unsure, isFalse);
    expect(s.insights[3]!.unsure, isTrue, reason: 'Qh5 was never searched');
    await h.dispose();
  });
}
