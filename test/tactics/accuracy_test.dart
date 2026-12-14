import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/game/accuracy_watch.dart';
import 'package:chessdex/tactics/accuracy.dart';
import 'package:chessdex/tactics/position_grade.dart';

void main() {
  test('a pawn counts for more in a level game than a won one', () {
    expect(winPercent(0), closeTo(50, 0.01));
    final level = winPercent(100) - winPercent(0);
    final won = winPercent(900) - winPercent(800);
    expect(level, greaterThan(won * 3));
  });

  test('a perfect move is 100 and losses fall off quickly', () {
    expect(moveAccuracy(60, 60), closeTo(100, 0.01));
    expect(moveAccuracy(60, 70), closeTo(100, 0.01));
    expect(moveAccuracy(60, 50), closeTo(63.6, 0.5));
    expect(moveAccuracy(80, 20), lessThan(10));
  });

  test('starts at B and good moves lift it', () {
    final t = AccuracyTracker();
    expect(PositionGrade.fromAccuracy(t.score), PositionGrade.b);
    for (var i = 0; i < 5; i++) {
      t.add(95);
    }
    expect(PositionGrade.fromAccuracy(t.score), PositionGrade.aPlus);
  });

  test('a slip recovers; a collapse leaves a mark', () {
    final slip = AccuracyTracker();
    for (var i = 0; i < 5; i++) {
      slip.add(95);
    }
    slip.add(25);
    expect(slip.score, lessThan(72));
    for (var i = 0; i < 10; i++) {
      slip.add(95);
    }
    expect(slip.score, greaterThan(86));

    final collapse = AccuracyTracker();
    for (var i = 0; i < 5; i++) {
      collapse.add(95);
    }
    collapse.add(2);
    for (var i = 0; i < 10; i++) {
      collapse.add(95);
    }
    expect(collapse.score, lessThan(slip.score - 10));
  });

  test('a lost game ends at C or below, however clean the rest was', () {
    final t = AccuracyTracker();
    for (var i = 0; i < 20; i++) {
      t.add(96);
    }
    t.add(15);
    expect(
      PositionGrade.fromAccuracy(t.score).index,
      lessThan(PositionGrade.c.index),
    );
    t.lost = true;
    expect(PositionGrade.fromAccuracy(t.score), PositionGrade.c);
  });

  test('accurate moves on the way to being mated do not lift the letter', () {
    // 2...Qh4?? drops the queen: Black's moves after that are scored from
    // a lost game, so they don't count.
    final watch = AccuracyWatch(live: null)
      ..update(
        [
          'e2e4', 'e7e5', 'd1h5', 'd8h4', 'h5h4', //
          'g8f6', 'b1c3', 'b8c6', 'g1f3', 'f8c5',
        ],
        playerWhite: false,
        bookPlies: 0,
      );
    expect(watch.tracker!.moves, 2);
  });

  test('random moves get an F', () {
    for (var seed = 0; seed < 6; seed++) {
      final rng = Random(seed);
      final board = ch.Chess();
      final moves = <String>[];
      while (moves.length < 80 && !board.game_over) {
        final legal = board.generate_moves();
        final m = legal[rng.nextInt(legal.length)];
        moves.add('${m.fromAlgebraic}${m.toAlgebraic}${m.promotion ?? ''}');
        board.move(m);
      }
      final watch = AccuracyWatch(live: null)
        ..update(moves, playerWhite: seed.isEven, bookPlies: 0);
      expect(
        PositionGrade.fromAccuracy(watch.tracker!.score),
        PositionGrade.f,
        reason: 'seed $seed, still playing',
      );
      watch
        ..lost = true
        ..refresh();
      expect(
        PositionGrade.fromAccuracy(watch.tracker!.score),
        PositionGrade.f,
        reason: 'seed $seed, lost',
      );
    }
  });

  test('a quick collapse is an F; a lost game played well is not', () {
    final collapse = AccuracyTracker()
      ..add(90)
      ..add(40)
      ..add(60)
      ..add(20)
      ..lost = true;
    expect(PositionGrade.fromAccuracy(collapse.score), PositionGrade.f);

    final fought = AccuracyTracker();
    for (var i = 0; i < 25; i++) {
      fought.add(i % 5 == 0 ? 70 : 97);
    }
    fought
      ..add(10)
      ..lost = true;
    expect(PositionGrade.fromAccuracy(fought.score), PositionGrade.c);
  });

  test('one early blunder in a game still going is not an F', () {
    final t = AccuracyTracker()..add(5);
    for (var i = 0; i < 9; i++) {
      t.add(95);
    }
    expect(t.erratic, isFalse);
    expect(
      PositionGrade.fromAccuracy(t.score).index,
      lessThan(PositionGrade.dMinus.index),
    );
  });

  test('accuracy letter bands', () {
    PositionGrade at(double s) => PositionGrade.fromAccuracy(s);
    expect(at(99), PositionGrade.sPlus);
    expect(at(93), PositionGrade.s);
    expect(at(88), PositionGrade.aPlus);
    expect(at(82), PositionGrade.a);
    expect(at(75), PositionGrade.b);
    expect(at(65), PositionGrade.c);
    expect(at(55), PositionGrade.d);
    expect(at(45), PositionGrade.dMinus);
    expect(at(20), PositionGrade.f);
  });
}
