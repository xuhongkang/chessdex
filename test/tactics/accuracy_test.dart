import 'package:flutter_test/flutter_test.dart';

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
