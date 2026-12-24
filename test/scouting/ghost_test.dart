import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_repertoire.dart';
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/scouting/scouted_game.dart';

ScoutedGame _game(
  String san, {
  required bool white,
  double score = 1,
  int rating = 1600,
}) => ScoutedGame(
  site: ChessPlatform.lichess,
  id: '${san.hashCode}-$white-$score',
  player: 'alice',
  white: white,
  endedAt: DateTime(2026, 12, 1),
  uci: uciFromSan(san.split(' ')),
  score: score,
  speed: 'blitz',
  opponent: 'bob',
  rating: rating,
  secondsPerMove: 6,
);

void main() {
  group('OpeningTree', () {
    final games = [
      _game('e4 c5 Nf3 d6', white: false),
      _game('e4 c5 Nf3 Nc6', white: false, score: 0),
      _game('e4 e5 Nf3 Nc6', white: false, score: 0.5),
      _game('d4 Nf6 c4 g6', white: false),
      _game('e4 e5 Nf3 Nc6', white: true),
    ];
    final tree = OpeningTree.fromGames(games, white: false);

    test('keeps only the player side and counts results', () {
      expect(tree.games, 4);
      expect(tree.after(const []), isEmpty);
      final replies = tree.after(['e2e4']);
      expect(replies.first, (uci: 'c7c5', games: 2, score: 0.5));
      expect(replies.last.uci, 'e7e5');
      expect(tree.after(['e2e4', 'c7c5']), isEmpty);
      expect(tree.after(['e2e4', 'c7c5', 'g1f3']).map((m) => m.uci), {
        'd7d6',
        'b8c6',
      });
    });

    test('picks only where it has seen enough games', () {
      final rng = math.Random(1);
      for (var i = 0; i < 20; i++) {
        expect(tree.pick(['e2e4'], rng), anyOf('c7c5', 'e7e5'));
      }
      expect(tree.pick(['d2d4'], rng), isNull);
      expect(tree.pick(['d2d4'], rng, minGames: 1), 'g8f6');
      expect(tree.pick(['c2c4'], rng), isNull);
    });

    test('pick follows how often each move was played', () {
      final rng = math.Random(7);
      var sicilian = 0;
      for (var i = 0; i < 600; i++) {
        if (tree.pick(['e2e4'], rng) == 'c7c5') sicilian++;
      }
      expect(sicilian, inInclusiveRange(340, 460));
    });
  });

  group('cast repertoires', () {
    test('every line is legal and the tree answers 1.e4 and 1.d4', () {
      for (final MapEntry(key: o, value: lines)
          in practiceRepertoires.entries) {
        for (final line in lines) {
          final san = line.split(' ');
          expect(
            uciFromSan(san, limit: 99),
            hasLength(san.length),
            reason: line,
          );
        }
        final tree = repertoireOf(o)!;
        expect(tree.white, isFalse);
        expect(tree.after(['e2e4']), isNotEmpty, reason: o.name);
        expect(tree.after(['d2d4']), isNotEmpty, reason: o.name);
      }
    });

    test('beginners and the robot have none', () {
      expect(repertoireOf(PracticeOpponent.tommy), isNull);
    });
  });

  group('Ghost', () {
    final games = [
      for (var i = 0; i < 6; i++) _game('e4 c5 Nf3 d6', white: false),
      _game('e4 e5', white: true, rating: 1700),
    ];

    test('builds from a report with the Black book and pace', () {
      final report = ScoutReport.of(ChessPlatform.lichess, 'alice', games);
      final ghost = Ghost.fromReport(report)!;
      expect(ghost.games, 6);
      expect(ghost.book.pick(['e2e4'], math.Random(0)), 'c7c5');
      expect(ghost.secondsPerMove, 6);
      expect(ghost.elo, ghost.rating);
    });

    test('no report without games or rating', () {
      final empty = ScoutReport.of(ChessPlatform.lichess, 'nobody', const []);
      expect(Ghost.fromReport(empty), isNull);
    });

    Ghost ghost({
      ChessPlatform site = ChessPlatform.lichess,
      int rating = 1500,
    }) => Ghost(
      site: site,
      name: 'alice',
      rating: rating,
      book: OpeningTree.fromGames(const [], white: false),
      games: 0,
      secondsPerMove: 30,
    );

    test('Chess.com ratings move to the Lichess scale, within bounds', () {
      expect(ghost(site: ChessPlatform.chesscom).elo, 1700);
      expect(ghost(rating: 100).elo, 250);
      expect(ghost(site: ChessPlatform.chesscom, rating: 2750).elo, 2800);
    });

    test('thinks at their pace within the cap', () {
      final rng = math.Random(3);
      for (var i = 0; i < 50; i++) {
        final t = ghost().thinkTime(rng);
        expect(t.inMilliseconds, inInclusiveRange(400, 20000));
        final capped = ghost().thinkTime(rng, cap: const Duration(seconds: 5));
        expect(capped.inMilliseconds, lessThanOrEqualTo(5000));
      }
      final quick = Ghost(
        site: ChessPlatform.lichess,
        name: 'q',
        rating: 1500,
        book: OpeningTree.fromGames(const [], white: false),
        games: 0,
        secondsPerMove: 3,
      ).thinkTime(math.Random(4));
      expect(quick.inMilliseconds, inInclusiveRange(2000, 4000));
    });
  });
}
