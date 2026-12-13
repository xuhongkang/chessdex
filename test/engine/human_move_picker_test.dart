import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/human_move_picker.dart';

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
      out[pick.uci] = (out[pick.uci] ?? 0) + 1;
    }
    return out;
  }

  test('stronger players see deeper and pick more consistently', () {
    HumanStyle? prev;
    for (final elo in [250, 750, 1320, 1500, 1700, 1900, 2100, 2500]) {
      final s = HumanStyle.forElo(elo);
      if (prev != null) {
        expect(s.depth, greaterThanOrEqualTo(prev.depth), reason: '$elo');
        expect(s.temperature, lessThan(prev.temperature), reason: '$elo');
        expect(s.cap, lessThan(prev.cap), reason: '$elo');
        expect(s.slipChance, lessThanOrEqualTo(prev.slipChance));
      }
      prev = s;
    }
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
      final p = pickHumanMove(
        trap,
        HumanStyle.forElo(1500),
        rng,
        canSlip: false,
      );
      expect(p.uci, 'e2e4');
    }
  });

  test('no slip right after a slip', () {
    final rng = math.Random(5);
    final style = HumanStyle.forElo(750);
    for (var i = 0; i < 500; i++) {
      final p = pickHumanMove(cands, style, rng, canSlip: false);
      expect(p.slip, isFalse);
      expect(p.uci, isNot('d1h5'));
    }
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
