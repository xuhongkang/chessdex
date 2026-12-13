import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/board/notation_input.dart';

const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

List<String> sans(String fen, String text) => [
  for (final m in resolveTyped(fen, text)) m.san,
];

void main() {
  test('standard notation, loosely typed', () {
    expect(sans(start, 'e4'), ['e4']);
    expect(sans(start, 'Nf3'), ['Nf3']);
    expect(sans(start, 'nf3'), ['Nf3']);
    expect(sans(start, ' Nf3+!? '), ['Nf3']);
    expect(sans(start, 'Ng1f3'), ['Nf3']);
    expect(sans(start, 'Ng1-f3'), ['Nf3']);
    expect(sans(start, 'e2e4'), ['e4']);
    expect(sans(start, 'e2-e4'), ['e4']);
    expect(sans(start, 'e5'), isEmpty);
    expect(sans(start, 'Ke2'), isEmpty);
    expect(sans(start, 'hello'), isEmpty);
  });

  test('two rooks on e1 ask which one, and either full name plays', () {
    const fen = '7k/8/8/8/8/8/8/R4RK1 w - - 0 1';
    expect(sans(fen, 'Re1'), unorderedEquals(['Rae1', 'Rfe1']));
    expect(sans(fen, 're1'), unorderedEquals(['Rae1', 'Rfe1']));
    expect(sans(fen, 'Rae1'), ['Rae1']);
    expect(sans(fen, 'rfe1'), ['Rfe1']);
    expect(sans(fen, 'Rd1'), unorderedEquals(['Rad1', 'Rfd1']));
    expect(sans(fen, 'Ra5'), ['Ra5'], reason: 'only one rook reaches a5');
  });

  test('rank disambiguation and captures', () {
    const fen = '4k3/8/8/R7/8/8/8/R5K1 w - - 0 1';
    expect(sans(fen, 'Ra3'), unorderedEquals(['R5a3', 'R1a3']));
    expect(sans(fen, 'R1a3'), ['R1a3']);
    const take = 'rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';
    expect(sans(take, 'exd5'), ['exd5']);
    expect(sans(take, 'ed5'), ['exd5']);
    expect(sans(take, 'e4d5'), ['exd5']);
  });

  test('a lower case b can be the pawn or the bishop', () {
    const fen = '4k3/8/8/8/8/2p5/1P6/4BK2 w - - 0 1';
    expect(sans(fen, 'bxc3'), unorderedEquals(['bxc3', 'Bxc3']));
    expect(sans(fen, 'Bxc3'), ['Bxc3']);
    expect(sans(fen, 'Bc3'), ['Bxc3']);
  });

  test('promotion asks for the piece unless it is typed', () {
    const fen = '8/P6k/8/8/8/8/8/K7 w - - 0 1';
    expect(sans(fen, 'a8'), unorderedEquals(['a8=Q', 'a8=R', 'a8=B', 'a8=N']));
    expect(sans(fen, 'a8=Q'), ['a8=Q']);
    expect(sans(fen, 'a8q'), ['a8=Q']);
    expect(sans(fen, 'a8N'), ['a8=N']);
    expect(sans(fen, 'a7a8r'), ['a8=R']);
  });

  test('castling with letters or zeros', () {
    const fen = 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1';
    for (final t in ['O-O', '0-0', 'oo', 'OO']) {
      expect(resolveTyped(fen, t).single.uci, 'e1g1', reason: t);
    }
    expect(resolveTyped(fen, 'O-O-O').single.uci, 'e1c1');
    expect(resolveTyped(fen, '0-0-0').single.uci, 'e1c1');
    expect(sans(start, 'O-O'), isEmpty);
  });
}
