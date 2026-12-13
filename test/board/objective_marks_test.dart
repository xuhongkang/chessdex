import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/board/objective_marks.dart';

Set<String> _file(String f) => {for (var r = 1; r <= 8; r++) '$f$r'};

void main() {
  test('a file is one line', () {
    expect(lineRuns(_file('e')), [
      ['e1', 'e2', 'e3', 'e4', 'e5', 'e6', 'e7', 'e8'],
    ]);
  });

  test('both long diagonals are two lines', () {
    final diagonals = {
      for (var i = 0; i < 8; i++) ...{
        '${String.fromCharCode(97 + i)}${i + 1}',
        '${String.fromCharCode(97 + i)}${8 - i}',
      },
    };
    final runs = lineRuns(diagonals)!;
    expect(runs, hasLength(2));
    expect(runs.map((r) => {r.first, r.last}), [
      {'a1', 'h8'},
      {'a8', 'h1'},
    ]);
  });

  test('scattered squares are not a line', () {
    expect(lineRuns({'d4', 'e5', 'c6'}), isNull);
    expect(lineRuns({'d4', 'e4'}), isNull);
    expect(lineRuns({'c3', 'd3', 'e3', 'c4', 'd4', 'e4'}), isNull);
  });

  test('layout: lines carry one glyph, points stack per square', () {
    final layout = layoutMarks([
      (glyph: 3, squares: _file('c')),
      (glyph: 0, squares: {'d4', 'e4'}),
      (glyph: 1, squares: {'d4'}),
    ]);
    expect(layout.lines.single.from, 'c1');
    expect(layout.lines.single.to, 'c8');
    expect(layout.points['c1'], [3]);
    expect(layout.points['c5'], isNull);
    expect(layout.points['d4'], [0, 1]);
    expect(layout.points['e4'], [0]);
  });
}
