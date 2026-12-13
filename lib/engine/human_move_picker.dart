import 'dart:math' as math;

/// One root move from a MultiPV search, scored from the mover's side in
/// centipawns (mates map to ±[mateScore]).
class EngineCandidate {
  const EngineCandidate(this.uci, this.score);

  final String uci;
  final int score;

  static const mateScore = 100000;

  /// Score for a UCI `score mate n` (n > 0: we mate; n < 0: we get mated).
  static int fromMate(int n) =>
      n > 0 ? mateScore - n * 100 : -mateScore - n * 100;

  @override
  String toString() => '$uci($score)';
}

/// How a player of a given rating chooses among the engine's candidates.
///
/// Strength comes from two places, like a person: how deep they see
/// ([depth], [multiPv]) and how consistently they pick the best of what
/// they see ([temperature], [cap]). Low ratings see little and pick
/// loosely; high ratings see far and almost always pick the top move.
/// [slipChance] is the odd real mistake, bounded by [slipCap] and never
/// two close together (see [slipGap]).
class HumanStyle {
  const HumanStyle({
    required this.depth,
    required this.multiPv,
    required this.temperature,
    required this.cap,
    required this.slipChance,
    required this.slipCap,
  });

  factory HumanStyle.forElo(int elo) {
    final t = ((elo - 250) / 2250).clamp(0.0, 1.0);
    final u = 1 - t;
    final cap = (30 + 570 * math.pow(u, 1.4)).round();
    return HumanStyle(
      depth: (2 + 16 * t).round(),
      multiPv: (4 + 6 * u).round(),
      temperature: 8 + 240 * math.pow(u, 1.6).toDouble(),
      cap: cap,
      slipChance: 0.12 * math.pow(u, 1.5).toDouble(),
      slipCap: cap * 3,
    );
  }

  /// Search depth (plies) and how many root moves are scored.
  final int depth;
  final int multiPv;

  /// Spread of the choice, in centipawns: a move [temperature] worse than
  /// the best is picked e (≈2.7) times less often.
  final double temperature;

  /// Moves losing more than this (cp) are not considered on a normal move.
  final int cap;

  /// Chance per move of a real mistake, and how big it may be.
  final double slipChance;
  final int slipCap;

  /// Moves after a slip before another one is allowed.
  static const slipGap = 6;

  @override
  String toString() =>
      'HumanStyle(depth $depth, multipv $multiPv, '
      'T ${temperature.toStringAsFixed(0)}, cap $cap, '
      'slip ${(slipChance * 100).toStringAsFixed(1)}% ≤$slipCap)';
}

/// Picks a move from [candidates] the way a player with [style] would.
/// [canSlip] is false right after a slip. Returns the move and whether it
/// was a slip (beyond [HumanStyle.cap]).
({String uci, bool slip}) pickHumanMove(
  List<EngineCandidate> candidates,
  HumanStyle style,
  math.Random rng, {
  bool canSlip = true,
}) {
  assert(candidates.isNotEmpty);
  final sorted = [...candidates]..sort((a, b) => b.score - a.score);
  final best = sorted.first.score;
  if (sorted.length == 1) return (uci: sorted.first.uci, slip: false);

  final slipping = canSlip && rng.nextDouble() < style.slipChance;
  final limit = slipping ? style.slipCap : style.cap;
  // A mate for us is never thrown away for a non-mate, and a move that
  // walks into a forced mate is never "normal".
  final pool = [
    for (final c in sorted)
      if (best - c.score <= limit &&
          !(best >= EngineCandidate.mateScore - 10000 &&
              c.score < EngineCandidate.mateScore - 10000) &&
          !(c.score <= -EngineCandidate.mateScore + 10000 &&
              best > -EngineCandidate.mateScore + 10000))
        c,
  ];
  if (pool.length <= 1) return (uci: sorted.first.uci, slip: false);

  final weights = [
    for (final c in pool) math.exp(-(best - c.score) / style.temperature),
  ];
  final total = weights.fold<double>(0, (a, b) => a + b);
  var r = rng.nextDouble() * total;
  for (var i = 0; i < pool.length; i++) {
    r -= weights[i];
    if (r <= 0) {
      return (uci: pool[i].uci, slip: best - pool[i].score > style.cap);
    }
  }
  return (uci: pool.last.uci, slip: best - pool.last.score > style.cap);
}

/// Folds UCI `info` lines into the deepest complete set of MultiPV
/// candidates.
class MultiPvCollector {
  final Map<int, Map<int, EngineCandidate>> _byDepth = {};

  static final _depth = RegExp(r'\bdepth (\d+)');
  static final _multipv = RegExp(r'\bmultipv (\d+)');
  static final _score = RegExp(r'\bscore (cp|mate) (-?\d+)');
  static final _pv = RegExp(r'\bpv (\S+)');

  void add(String line) {
    if (!line.startsWith('info ') ||
        line.contains(' lowerbound') ||
        line.contains(' upperbound')) {
      return;
    }
    final d = _depth.firstMatch(line);
    final s = _score.firstMatch(line);
    final pv = _pv.firstMatch(line);
    if (d == null || s == null || pv == null) return;
    final k = int.parse(_multipv.firstMatch(line)?.group(1) ?? '1');
    final n = int.parse(s.group(2)!);
    final score = s.group(1) == 'mate' ? EngineCandidate.fromMate(n) : n;
    (_byDepth[int.parse(d.group(1)!)] ??= {})[k] = EngineCandidate(
      pv.group(1)!,
      score,
    );
  }

  /// Candidates at the deepest depth that has the main line, topped up with
  /// the previous depth's other lines when the search stopped mid-depth.
  List<EngineCandidate> get candidates {
    final depths = _byDepth.keys.toList()..sort();
    for (final d in depths.reversed) {
      final now = _byDepth[d]!;
      if (!now.containsKey(1)) continue;
      final prev = _byDepth[d - 1] ?? const {};
      final merged = <int, EngineCandidate>{...prev, ...now};
      final seen = <String>{};
      return [
        for (final k in merged.keys.toList()..sort())
          if (seen.add(merged[k]!.uci)) merged[k]!,
      ];
    }
    return const [];
  }
}
