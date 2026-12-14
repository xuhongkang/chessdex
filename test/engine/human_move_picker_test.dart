import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/human_move_picker.dart';

/// Always rolls [value]: near 1 picks the last of the weighed moves.
class _Fixed implements math.Random {
  _Fixed(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

void main() {
  const cands = [
    EngineCandidate('e2e4', 30),
    EngineCandidate('d2d4', 20),
    EngineCandidate('g1f3', -40),
    EngineCandidate('f2f3', -150),
    EngineCandidate('d1h5', -500),
  ];

  Map<String, int> tally(int elo, List<EngineCandidate> c, {int n = 4000}) {
    final rng = math.Random(1);
    final style = HumanStyle.forElo(elo);
    final out = <String, int>{};
    for (var i = 0; i < n; i++) {
      final pick = pickHumanMove(c, style, rng);
      out[pick] = (out[pick] ?? 0) + 1;
    }
    return out;
  }

  test('stronger players see deeper, pick tighter, overlook less', () {
    HumanStyle? prev;
    for (final elo in [250, 750, 1320, 1500, 1700, 1900, 2100, 2500]) {
      final s = HumanStyle.forElo(elo);
      if (prev != null) {
        expect(s.sight, greaterThanOrEqualTo(prev.sight), reason: '$elo');
        expect(s.temperature, lessThan(prev.temperature), reason: '$elo');
        expect(s.visible, lessThan(prev.visible), reason: '$elo');
        expect(s.guard, lessThan(prev.guard), reason: '$elo');
      }
      prev = s;
    }
    expect(HumanStyle.forElo(1320).sight, 1);
    expect(HumanStyle.forElo(1700).sight, 3);
    expect(HumanStyle.forElo(2100).sight, 5);
  });

  test('from 1500 up, nothing that visibly loses a piece', () {
    for (final elo in [1500, 1700, 2100]) {
      expect(HumanStyle.forElo(elo).visible, lessThan(200), reason: '$elo');
    }
    expect(HumanStyle.forElo(500).visible, greaterThan(300));
  });

  test('a master almost always plays one of the top two', () {
    final t = tally(2500, cands);
    expect((t['e2e4'] ?? 0) + (t['d2d4'] ?? 0), 4000);
  });

  test('a 1500 mostly plays good moves and rarely hangs material', () {
    final t = tally(1500, cands);
    final good = (t['e2e4'] ?? 0) + (t['d2d4'] ?? 0) + (t['g1f3'] ?? 0);
    expect(good / 4000, greaterThan(0.85));
    expect((t['d1h5'] ?? 0) / 4000, lessThan(0.05));
  });

  test('a beginner spreads choices widely', () {
    final t = tally(250, cands);
    expect(t.length, greaterThanOrEqualTo(4));
    expect((t['e2e4'] ?? 0) / 4000, lessThan(0.5));
  });

  test('never throws away a forced mate or walks into one normally', () {
    final mate = [
      EngineCandidate('h5f7', EngineCandidate.fromMate(1)),
      const EngineCandidate('e2e4', 900),
    ];
    expect(tally(750, mate)['h5f7'], 4000);

    final trap = [
      const EngineCandidate('e2e4', 0),
      EngineCandidate('f2f3', EngineCandidate.fromMate(-2)),
    ];
    final rng = math.Random(3);
    for (var i = 0; i < 500; i++) {
      expect(pickHumanMove(trap, HumanStyle.forElo(1500), rng), 'e2e4');
    }
  });

  group('a whole move', () {
    // What they see at their depth, and what the deeper check says.
    Future<(String?, List<String>)> play(
      int elo, {
      required List<EngineCandidate> seen,
      required List<EngineCandidate> check,
      int? searched,
      String? last,
      double roll = 0.999,
    }) async {
      final asked = <String>[];
      final move = await playHumanMove(
        style: HumanStyle.forElo(elo),
        rng: _Fixed(roll),
        moveTime: 900,
        last: last,
        search: (go) async {
          asked.add(go);
          if (go.contains('searchmoves')) {
            final uci = go.split(' ').last;
            return (lines: [EngineCandidate(uci, searched!)], best: uci);
          }
          final lines = go.contains('movetime') ? check : seen;
          return (lines: lines, best: lines.first.uci);
        },
      );
      return (move, asked);
    }

    test('looks at their depth, then checks deeper', () async {
      final (_, asked) = await play(
        1700,
        seen: const [EngineCandidate('e2e4', 30)],
        check: const [EngineCandidate('e2e4', 30)],
      );
      expect(asked, ['go depth 3', 'go depth 10 movetime 900']);
    });

    test('takes back the piece that was just taken, at any level', () async {
      for (final elo in [250, 1320, 1700, 2500]) {
        final (move, _) = await play(
          elo,
          last: 'c4d5',
          seen: const [
            EngineCandidate('a2a3', 20),
            EngineCandidate('e4d5', 0),
            EngineCandidate('h2h3', -10),
          ],
          check: const [EngineCandidate('e4d5', 0)],
          searched: -300,
        );
        expect(move, 'e4d5', reason: '$elo');
      }
    });

    test('a capture that looks bad is not a take-back', () async {
      final (move, _) = await play(
        1700,
        last: 'c4d5',
        seen: const [
          EngineCandidate('a2a3', 20),
          EngineCandidate('e4d5', -300),
        ],
        check: const [EngineCandidate('a2a3', 20)],
        searched: -300,
      );
      expect(move, 'a2a3');
    });

    test('a 1700 never plays what already looks a piece down', () async {
      final rng = math.Random(4);
      const seen = [
        EngineCandidate('e2e4', 30),
        EngineCandidate('d2d4', 0),
        EngineCandidate('d1h5', -290),
      ];
      for (var i = 0; i < 2000; i++) {
        final move = await playHumanMove(
          style: HumanStyle.forElo(1700),
          rng: rng,
          search: (go) async => (lines: seen, best: 'e2e4'),
        );
        expect(move, isNot('d1h5'));
      }
    });

    test('what they cannot see can cost them, within the guard', () async {
      // Looks best at their depth; the deeper check knows better.
      const seen = [EngineCandidate('f2f3', 40), EngineCandidate('e2e4', 30)];
      Future<String?> deep(int elo, int cost) async => (await play(
        elo,
        seen: seen,
        check: const [EngineCandidate('e2e4', 30)],
        searched: cost,
        roll: 0,
      )).$1;
      expect(await deep(1700, -250), 'f2f3');
      expect(await deep(1700, -1500), 'e2e4');
      expect(await deep(1700, EngineCandidate.fromMate(-3)), 'e2e4');
      expect(await deep(2500, -700), 'e2e4');
      expect(await deep(1320, -800), 'f2f3');
    });
  });

  test('reads MultiPV info lines at the deepest complete depth', () {
    final c = MultiPvCollector()
      ..add(
        'info depth 9 seldepth 12 multipv 1 score cp 25 nodes 1 pv e2e4 e7e5',
      )
      ..add('info depth 9 seldepth 12 multipv 2 score cp 10 nodes 1 pv d2d4')
      ..add('info depth 9 seldepth 12 multipv 3 score mate -3 nodes 1 pv f2f3')
      ..add('info depth 10 seldepth 14 multipv 1 score cp 31 nodes 1 pv e2e4')
      ..add('info depth 10 multipv 2 score cp 5 upperbound nodes 1 pv c2c4')
      ..add('bestmove e2e4');
    expect(c.candidates.map((e) => e.uci), ['e2e4', 'd2d4', 'f2f3']);
    expect(c.candidates.first.score, 31);
    expect(c.candidates.last.score, EngineCandidate.fromMate(-3));
  });
}
