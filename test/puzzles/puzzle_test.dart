import 'dart:io';
import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/puzzles/puzzle.dart';
import 'package:chessdex/puzzles/puzzle_board.dart';
import 'package:chessdex/puzzles/puzzle_progress.dart';
import 'package:chessdex/puzzles/puzzle_screen.dart';

// Scholar's mate set-up: after 1.e4 e5 2.Bc4 Nc6 3.Qh5, Black blunders
// 3...Nf6 and White mates with Qxf7.
const _mate = Puzzle(
  id: 'mate1',
  fen: 'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3',
  moves: ['g8f6', 'h5f7'],
  rating: 900,
  themes: {'mateIn1', 'opening'},
);

// A rook chase: a set-up king move, a check, a reply, another check.
const _fork = Puzzle(
  id: 'chase',
  fen: '4k3/8/8/8/8/8/8/R3K3 b - - 0 1',
  moves: ['e8d8', 'a1a8', 'd8c7', 'a8a7'],
  rating: 1500,
  themes: {'fork'},
);

const _promo = Puzzle(
  id: 'promo',
  fen: '8/1P6/8/8/8/2k5/8/K7 b - - 0 1',
  moves: ['c3b3', 'b7b8r'],
  rating: 1300,
  themes: {'promotion'},
);

void main() {
  group('PuzzleBank', () {
    test('parses the bundled CSV, every line playable', () {
      final text = File('assets/puzzles/puzzles.csv').readAsStringSync();
      final all = PuzzleBank.parse(text);
      expect(all.length, greaterThan(3000));
      for (final p in all.take(400)) {
        final b = ch.Chess.fromFEN(p.fen);
        for (final m in p.moves) {
          final move = b.generate_moves().where(
            (g) =>
                '${g.fromAlgebraic}${g.toAlgebraic}${g.promotion?.name ?? ''}' ==
                m,
          );
          expect(move, isNotEmpty, reason: '${p.id} $m');
          b.make_move(move.first);
        }
      }
    });

    test('picks near the rating, by theme, avoiding seen', () {
      final bank = PuzzleBank([
        for (var r = 600; r < 2400; r += 20)
          Puzzle(
            id: 'p$r',
            fen: _mate.fen,
            moves: _mate.moves,
            rating: r,
            themes: r.isEven && r % 40 == 0 ? {'fork'} : {'pin'},
          ),
      ]);
      final rng = math.Random(1);
      for (var i = 0; i < 30; i++) {
        final p = bank.next(rating: 1500, rng: rng)!;
        expect((p.rating - 1500).abs(), lessThanOrEqualTo(75));
        final f = bank.next(rating: 1500, theme: 'fork', rng: rng)!;
        expect(f.themes, contains('fork'));
      }
      final seen = {for (var r = 1420; r <= 1580; r += 20) 'p$r'};
      final p = bank.next(rating: 1500, seen: seen, rng: rng)!;
      expect(seen, isNot(contains(p.id)));
      expect(bank.next(rating: 1500, theme: 'none'), isNull);
    });
  });

  group('PuzzleRun', () {
    test('sets up, then accepts the solution', () {
      final run = PuzzleRun(_mate);
      expect(run.solverToMove, isFalse);
      run.setUp();
      expect(run.puzzle.solverWhite, isTrue);
      expect(run.solverToMove, isTrue);
      expect(run.play('h5f7'), PuzzleStep.solved);
      expect(run.done, isTrue);
      expect(run.failed, isFalse);
    });

    test('a wrong move fails but leaves the position', () {
      final run = PuzzleRun(_fork)..setUp();
      final before = run.fen;
      expect(run.play('a1a2'), PuzzleStep.wrong);
      expect(run.failed, isTrue);
      expect(run.fen, before);
      expect(run.play('a1a9'), PuzzleStep.illegal);
      expect(run.play('a1a8'), PuzzleStep.correct);
      expect(run.solverToMove, isFalse);
      expect(run.reply(), 'd8c7');
      expect(run.play('a8a7'), PuzzleStep.solved);
    });

    test('any mate counts', () {
      const p = Puzzle(
        id: 'alt',
        fen: '6k1/5ppp/8/8/8/8/8/R3R1K1 b - - 0 1',
        moves: ['g8h8', 'a1a8'],
        rating: 800,
        themes: {'backRankMate'},
      );
      final run = PuzzleRun(p)..setUp();
      expect(run.play('e1e8'), PuzzleStep.solved);
    });

    test('underpromotion follows the solution', () {
      final run = PuzzleRun(_promo)..setUp();
      expect(run.promotes('b7', 'b8'), isTrue);
      expect(run.play('b7b8q'), PuzzleStep.wrong);
      expect(run.play('b7b8r'), PuzzleStep.solved);
    });

    test('the solution plays itself', () {
      final run = PuzzleRun(_fork)..setUp();
      run.playExpected();
      run.reply();
      run.playExpected();
      expect(run.done, isTrue);
    });
  });

  group('rating', () {
    test('glicko moves toward results and settles', () {
      var r = PuzzleProgress.start;
      final first = glicko(r, 1200, solved: true);
      expect(first.rating, greaterThan(1300));
      expect(first.deviation, lessThan(r.deviation));
      for (var i = 0; i < 60; i++) {
        r = glicko(r, 1500, solved: i.isEven);
      }
      expect(r.rating, closeTo(1500, 120));
      expect(r.deviation, 60);
      final late = glicko(r, 1500, solved: true);
      expect(late.rating - r.rating, inInclusiveRange(3, 20));
    });

    test('progress records streaks, themes, days and unrated tries', () {
      final p = PuzzleProgress()..reset();
      final day = DateTime(2026, 12, 24);
      p.record(
        id: 'a',
        puzzleRating: 1200,
        themes: {'fork'},
        solved: true,
        rated: true,
        now: day,
      );
      final rating = p.rating;
      expect(rating, greaterThan(1200));
      expect(
        p.record(
          id: 'b',
          puzzleRating: 1200,
          themes: {'fork'},
          solved: true,
          rated: false,
          now: day,
        ),
        0,
      );
      expect(p.streak, 2);
      expect(p.solvedIn('fork'), 2);
      expect(p.solvedOn(day), 2);
      p.record(
        id: 'c',
        puzzleRating: 1200,
        themes: const {},
        solved: false,
        rated: true,
      );
      expect(p.streak, 0);
      expect(p.bestStreak, 2);
      expect(p.rating, lessThan(rating));
      expect(p.seen, {'a', 'b', 'c'});
      for (var i = 0; i < 3; i++) {
        p.record(
          id: 'f$i',
          puzzleRating: 1200,
          themes: {'fork'},
          solved: true,
          rated: false,
        );
      }
      expect(p.starsIn('fork'), 1);
    });
  });

  testWidgets('solving a puzzle by tapping', (tester) async {
    PuzzleProgress.instance.reset();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: PuzzleScreen(bank: PuzzleBank([_mate]))),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('White to move'), findsOneWidget);

    final board = tester.getRect(find.byType(PuzzleBoard));
    Offset at(String sq) {
      final inner = board.deflate(8);
      final s = inner.width / 8;
      final file = sq.codeUnitAt(0) - 97;
      final rank = int.parse(sq[1]);
      return inner.topLeft + Offset((file + 0.5) * s, (8 - rank + 0.5) * s);
    }

    await tester.tapAt(at('h5'));
    await tester.pump();
    await tester.tapAt(at('f7'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Solved!'), findsOneWidget);
    expect(PuzzleProgress.instance.streak, 1);
    expect(find.byKey(const ValueKey('puzzle-next')), findsOneWidget);
  });
}
