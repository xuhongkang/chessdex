import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/human_move_picker.dart';
import 'package:chessdex/engine/maia/maia_encoder.dart';
import 'package:chessdex/engine/maia/maia_policy.dart';

/// Logits that favour one move by index, flat elsewhere.
class _FakeNet implements MaiaNet {
  _FakeNet(this.length, this.favour);
  final int length;
  final Map<int, double> favour;
  int calls = 0;

  @override
  Future<Float32List?> logits(Float32List planes, int self, int oppo) async {
    calls++;
    final out = Float32List(length);
    favour.forEach((i, v) => out[i] = v);
    return out;
  }

  @override
  void dispose() {}
}

void main() {
  final moves = MaiaMoves(
    (jsonDecode(File('assets/maia/moves.json').readAsStringSync()) as List)
        .cast<String>(),
  );
  final fixtures = (jsonDecode(
    File('test/fixtures/maia2_reference.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();

  test('move index matches the model', () {
    expect(moves.length, 1880);
    expect(moves.indexOf('a7a8q'), isNotNull);
    expect(moves.indexOf('a2a1q'), isNull);
  });

  test('rating buckets match maia2', () {
    expect(MaiaElo.bucket(800), 0);
    expect(MaiaElo.bucket(1100), 1);
    expect(MaiaElo.bucket(1199), 1);
    expect(MaiaElo.bucket(1550), 5);
    expect(MaiaElo.bucket(1999), 9);
    expect(MaiaElo.bucket(2400), 10);
    for (final f in fixtures) {
      expect(MaiaElo.bucket(f['elo_self'] as int), f['elo_self_bucket']);
    }
  });

  test('encodes positions exactly like the Python reference', () {
    final seen = <String>{};
    for (final f in fixtures) {
      final fen = f['fen'] as String;
      if (!seen.add(fen)) continue;
      final input = encodeMaia(fen, moves)!;
      final planes = [
        for (var i = 0; i < input.planes.length; i++)
          if (input.planes[i] != 0) i,
      ];
      expect(planes, f['planes'], reason: fen);
      expect(
        input.legal.map((m) => m.index).toList()..sort(),
        f['legal_indices'],
        reason: fen,
      );
    }
  });

  test('black moves come back in real squares', () {
    const fen = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1';
    final input = encodeMaia(fen, moves)!;
    expect(input.mirrored, isTrue);
    final uci = input.legal.map((m) => m.uci).toSet();
    expect(uci, contains('e7e5'));
    expect(uci, isNot(contains('e2e4')));
    expect(
      input.legal.firstWhere((m) => m.uci == 'e7e5').index,
      moves.indexOf('e2e4'),
    );
  });

  test('policy ranks legal moves and samples by probability', () async {
    const fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    final net = _FakeNet(moves.length, {moves.indexOf('d2d4')!: 6});
    final policy = MaiaPolicy(net, moves);
    final ranked = (await policy.moves(fen, elo: 1500))!;
    expect(ranked.length, 20);
    expect(ranked.first.uci, 'd2d4');
    expect(ranked.fold<double>(0, (a, m) => a + m.p), closeTo(1, 1e-6));
    final rng = math.Random(3);
    var d4 = 0;
    for (var i = 0; i < 500; i++) {
      if (MaiaPolicy.sample(ranked, rng) == 'd2d4') d4++;
    }
    expect(d4, greaterThan(400));
    expect(
      MaiaPolicy.sample(ranked, rng, exclude: {for (final m in ranked) m.uci}),
      isNull,
    );
  });

  test('only covers the ratings it was trained on', () {
    expect(MaiaPolicy.covers(243), isFalse);
    expect(MaiaPolicy.covers(1500), isTrue);
    expect(MaiaPolicy.covers(2500), isFalse);
  });

  group('playHumanMove with a proposer', () {
    final style = HumanStyle.forElo(1500);

    Future<EngineSearch> Function(String) engine(Map<String, int> scores) =>
        (go) async {
          if (go.contains('searchmoves')) {
            final m = go.split(' ').last;
            return (lines: [EngineCandidate(m, scores[m] ?? 0)], best: m);
          }
          final lines = [
            for (final e in scores.entries) EngineCandidate(e.key, e.value),
          ]..sort((a, b) => b.score - a.score);
          return (lines: lines, best: lines.first.uci);
        };

    test('plays the proposed move when the check allows it', () async {
      final move = await playHumanMove(
        style: style,
        rng: math.Random(1),
        search: engine({'e2e4': 40, 'h2h4': -60}),
        propose: () async => [(uci: 'h2h4', p: 1.0)],
      );
      expect(move, 'h2h4');
    });

    test('vetoes a proposed blunder', () async {
      final move = await playHumanMove(
        style: style,
        rng: math.Random(1),
        search: engine({'e2e4': 40, 'd1h5': -2000}),
        propose: () async => [(uci: 'd1h5', p: 1.0)],
      );
      expect(move, 'e2e4');
    });

    test('without proposals the original picker plays', () async {
      final move = await playHumanMove(
        style: style,
        rng: math.Random(1),
        search: engine({'e2e4': 40}),
        propose: () async => null,
      );
      expect(move, 'e2e4');
    });
  });
}
