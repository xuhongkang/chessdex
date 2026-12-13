import 'package:chess/chess.dart' as ch;
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:flutter_test/flutter_test.dart';

String fenAfter(List<String> san) {
  final g = ch.Chess();
  for (final m in san) {
    expect(g.move(m), isTrue, reason: m);
  }
  return g.fen;
}

void main() {
  test('knight fork of king and rook is flagged and graded great', () {
    final i = analyzeMove('r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1', 'b5c7');
    expect(i.tactics.first.kind, TacticKind.fork);
    expect(i.tactics.first.targets, containsAll(['a8', 'e8']));
    expect(i.grade, MoveGrade.great);
  });

  test('hanging the queen is a blunder with a reason', () {
    final fen = fenAfter(['e4', 'e5', 'Nf3']);
    final i = analyzeMove(fen, 'd8g5');
    expect(i.grade, MoveGrade.blunder);
    expect(i.note, contains('queen'));
  });

  test('allowing mate in one is a blunder', () {
    final fen = fenAfter(['e4', 'e5', 'Bc4', 'Nc6', 'Qh5']);
    final i = analyzeMove(fen, 'g8f6');
    expect(i.grade, MoveGrade.blunder);
    expect(i.note, 'Allows mate in 1');
  });

  test('queen sacrifice into back-rank mate is brilliant', () {
    final i = analyzeMove('2r3k1/5ppp/8/8/8/3Q4/5PPP/3R2K1 w - - 0 1', 'd3d8');
    expect(i.grade, MoveGrade.brilliant);
  });

  test('checkmate is called out', () {
    final fen = fenAfter(['e4', 'e5', 'Bc4', 'Nc6', 'Qh5', 'Nf6']);
    final i = analyzeMove(fen, 'h5f7');
    expect(i.tactics.single.kind, TacticKind.checkmate);
    expect(i.grade, MoveGrade.great);
  });

  test('book moves are never criticised', () {
    final fen = fenAfter(['e4', 'e5']);
    final i = analyzeMove(fen, 'f2f4', inBook: true);
    expect(i.grade, MoveGrade.book);
  });

  test('pin and skewer along a line', () {
    final pin = analyzeMove('4k3/8/2n5/8/8/8/8/4KB2 w - - 0 1', 'f1b5');
    expect(pin.tactics.map((t) => t.kind), contains(TacticKind.pin));

    final skewer = analyzeMove('8/8/8/8/1q2k3/8/8/K6R w - - 0 1', 'h1h4');
    expect(skewer.tactics.map((t) => t.kind), contains(TacticKind.skewer));
  });

  test('quiet developing move gets no grade', () {
    final i = analyzeMove(ch.Chess.DEFAULT_POSITION, 'g1f3');
    expect(i.grade, isNull);
    expect(i.tactics, isEmpty);
  });

  test('a middlegame move analyses in a few milliseconds', () {
    final fen = fenAfter([
      'e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'c3', 'Nf6', 'd3', 'd6', //
      'O-O', 'O-O', 'Re1', 'a6', 'Nbd2', 'Ba7',
    ]);
    final sw = Stopwatch()..start();
    for (var k = 0; k < 10; k++) {
      analyzeMove(fen, 'h2h3');
    }
    // ignore: avoid_print
    print('analyzeMove avg ${sw.elapsedMilliseconds / 10} ms');
    expect(sw.elapsedMilliseconds / 10, lessThan(150));
  });

  test(
    'Fried Liver Nxf7 is a bold sacrifice, a hanging knight check is not',
    () {
      final fried = fenAfter([
        'e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Nf6', 'Ng5', 'd5', 'exd5', 'Nxd5', //
      ]);
      expect(analyzeMove(fried, 'g5f7').grade, MoveGrade.interesting);

      final loose = fenAfter(['Nc3', 'e5', 'Nb5', 'd6']);
      final i = analyzeMove(loose, 'b5c7');
      expect(i.tactics.first.kind, TacticKind.fork);
      expect(i.grade, MoveGrade.mistake);
      expect(i.note, contains('knight'));
    },
  );

  test('static evaluation: level start, material and mate dominate', () {
    expect(evaluateFen(ch.Chess.DEFAULT_POSITION), 0);
    final upQueen = evaluateFen('4k3/8/8/8/8/8/8/3QK3 w - - 0 1');
    expect(PositionGrade.fromCentipawns(upQueen), PositionGrade.sPlus);
    expect(PositionGrade.fromCentipawns(-upQueen), PositionGrade.f);
    final mated = fenAfter(['f3', 'e5', 'g4', 'Qh4#']);
    expect(evaluateFen(mated), -10000);
    final italian = fenAfter(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']);
    expect(PositionGrade.fromCentipawns(evaluateFen(italian)), PositionGrade.b);
  });

  test('letter steps widen as the edge grows', () {
    PositionGrade at(int cp) => PositionGrade.fromCentipawns(cp);
    expect(at(0), PositionGrade.b);
    expect(at(49), PositionGrade.b);
    expect(at(-49), PositionGrade.b);
    expect(at(100), PositionGrade.a);
    expect(at(200), PositionGrade.aPlus);
    expect(at(300), PositionGrade.s);
    expect(at(600), PositionGrade.sPlus);
    expect(at(-100), PositionGrade.c);
    expect(at(-200), PositionGrade.d);
    expect(at(-300), PositionGrade.dMinus);
    expect(at(-600), PositionGrade.f);
  });
}
