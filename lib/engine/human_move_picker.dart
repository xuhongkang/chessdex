// The original move chooser: Stockfish's lines, softened by [HumanStyle].
// Since Maia-2 arrived it proposes the moves for ratings it covers
// ([MaiaPolicy.covers]) once its model is downloaded; this picker still
// plays everything else (under 1000, over 2100, model missing or turned
// off), and its deeper check guards Maia's moves too.

import 'dart:math' as math;

import 'package:chessdex/engine/maia/maia_policy.dart';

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

/// How a player of a given rating chooses a move.
///
/// People don't err at random. They see the position to some depth
/// ([sight]) and never play a move that already looks bad from there; what
/// they get wrong is what lies beyond it (a tactic a few moves deeper) and
/// which of the fine-looking moves is really best ([temperature]). Only
/// weak players overlook material they could see ([visible]). And they
/// follow through: if a piece was just taken and taking back looks right,
/// they take back.
///
/// A deeper check still stops a move that walks into mate, throws one
/// away, or loses more than [guard]; even a beginner doesn't drop the game
/// in one move every game.
class HumanStyle {
  const HumanStyle({
    required this.sight,
    required this.multiPv,
    required this.temperature,
    required this.visible,
    required this.guard,
  });

  factory HumanStyle.forElo(int elo) {
    final t = ((elo - 250) / 2250).clamp(0.0, 1.0);
    final u = 1 - t;
    return HumanStyle(
      sight: elo < 1400 ? 1 : 1 + (elo - 1300) ~/ 200,
      multiPv: (5 + 5 * u).round(),
      temperature: 30 + 300 * math.pow(u, 1.5).toDouble(),
      visible: (60 + 500 * u * u).round(),
      guard: (500 + 1100 * u).round(),
    );
  }

  /// How far ahead they see (plies), and how many moves they weigh.
  final int sight;
  final int multiPv;

  /// Spread among moves that look fine, in centipawns: a move
  /// [temperature] worse is picked e (≈2.7) times less often.
  final double temperature;

  /// Most a move may look worse than the best they see (cp) and still be
  /// played: a pawn or so for a strong player, a piece for a beginner.
  final int visible;

  /// Most a move may lose against the deeper check (cp).
  final int guard;

  /// Depth of the check that bounds the worst mistakes.
  static const checkDepth = 10;

  /// How much worse (as they see it) taking back may look and still be
  /// what they play.
  static const followThrough = 40;

  /// Whether a move scoring [score] in the deeper check may stand when that
  /// check's best is [best].
  bool allows({required int best, required int score}) {
    const m = EngineCandidate.mateScore - 10000;
    if (score <= -m && best > -m) return false;
    if (best >= m && score < m) return false;
    return best - score <= guard;
  }

  @override
  String toString() =>
      'HumanStyle(sight $sight, multipv $multiPv, '
      'T ${temperature.toStringAsFixed(0)}, visible $visible, guard $guard)';
}

/// One search's result: its MultiPV lines and the engine's own pick.
typedef EngineSearch = ({List<EngineCandidate> lines, String? best});

/// Moves a person might play in the current position, most likely first
/// (Maia-2); null or empty to let [HumanStyle] choose.
typedef MoveProposer = Future<List<MaiaMove>?> Function();

/// Chooses a move the way a player with [style] would, running the
/// searches it needs through [search] (a full UCI `go` command; the
/// position is already set). [last] is the move just played against them;
/// [moveTime] bounds the deeper check. With [propose], its moves are
/// sampled instead and the deeper check only vetoes the worst of them.
Future<String?> playHumanMove({
  required HumanStyle style,
  required math.Random rng,
  required Future<EngineSearch> Function(String go) search,
  String? last,
  int moveTime = 1000,
  MoveProposer? propose,
}) async {
  final human = await propose?.call();
  if (human != null && human.isNotEmpty) {
    return _playProposed(
      human,
      style: style,
      rng: rng,
      search: search,
      moveTime: moveTime,
    );
  }
  final seen = await search('go depth ${style.sight}');
  final check = await search(
    'go depth ${HumanStyle.checkDepth} movetime $moveTime',
  );
  if (seen.lines.isEmpty) return check.best ?? seen.best;
  final choice =
      takeBack(seen.lines, last) ??
      pickFrom(
        seen.lines,
        temperature: style.temperature,
        cap: style.visible,
        rng: rng,
      );
  if (check.lines.isEmpty) return choice.uci;
  var score = check.lines
      .where((c) => c.uci == choice.uci)
      .map((c) => c.score)
      .firstOrNull;
  if (score == null) {
    final only = await search(
      'go depth ${HumanStyle.checkDepth} searchmoves ${choice.uci}',
    );
    score = only.lines.firstOrNull?.score;
  }
  final best = check.lines.map((c) => c.score).reduce(math.max);
  if (score == null || style.allows(best: best, score: score)) {
    return choice.uci;
  }
  return pickFrom(
    check.lines,
    temperature: style.temperature,
    cap: style.visible,
    rng: rng,
  ).uci;
}

/// Samples [human] until a move passes [HumanStyle.allows] against the
/// deeper check (a few tries), else plays [style] on the check's lines.
Future<String?> _playProposed(
  List<MaiaMove> human, {
  required HumanStyle style,
  required math.Random rng,
  required Future<EngineSearch> Function(String go) search,
  required int moveTime,
}) async {
  final check = await search(
    'go depth ${HumanStyle.checkDepth} movetime $moveTime',
  );
  if (check.lines.isEmpty) {
    return MaiaPolicy.sample(human, rng) ?? check.best;
  }
  final best = check.lines.map((c) => c.score).reduce(math.max);
  final vetoed = <String>{};
  for (var i = 0; i < 3; i++) {
    final choice = MaiaPolicy.sample(human, rng, exclude: vetoed);
    if (choice == null) break;
    var score = check.lines
        .where((c) => c.uci == choice)
        .map((c) => c.score)
        .firstOrNull;
    if (score == null) {
      final only = await search(
        'go depth ${HumanStyle.checkDepth} searchmoves $choice',
      );
      score = only.lines.firstOrNull?.score;
    }
    if (score == null || style.allows(best: best, score: score)) {
      return choice;
    }
    vetoed.add(choice);
  }
  return pickFrom(
    check.lines,
    temperature: style.temperature,
    cap: style.visible,
    rng: rng,
  ).uci;
}

/// Taking the piece that just moved, when that looks about as good as
/// anything they see.
EngineCandidate? takeBack(List<EngineCandidate> seen, String? last) {
  if (last == null || last.length < 4) return null;
  final square = last.substring(2, 4);
  final best = seen.map((c) => c.score).reduce(math.max);
  return seen
      .where(
        (c) =>
            c.uci.length >= 4 &&
            c.uci.substring(2, 4) == square &&
            best - c.score <= HumanStyle.followThrough,
      )
      .firstOrNull;
}

/// Picks from [candidates] the way [style] would on its own lines.
String pickHumanMove(
  List<EngineCandidate> candidates,
  HumanStyle style,
  math.Random rng,
) => pickFrom(
  candidates,
  temperature: style.temperature,
  cap: style.visible,
  rng: rng,
).uci;

/// A softmax pick: moves within [cap] of the best, a move [temperature]
/// worse picked e times less often. A mate for the mover is never thrown
/// away for a non-mate, and a move into a forced mate is never picked
/// while something else is not.
EngineCandidate pickFrom(
  List<EngineCandidate> candidates, {
  required double temperature,
  required int cap,
  required math.Random rng,
}) {
  assert(candidates.isNotEmpty);
  final sorted = [...candidates]..sort((a, b) => b.score - a.score);
  final best = sorted.first.score;
  if (sorted.length == 1) return sorted.first;
  const m = EngineCandidate.mateScore - 10000;
  final pool = [
    for (final c in sorted)
      if (best - c.score <= cap &&
          !(best >= m && c.score < m) &&
          !(c.score <= -m && best > -m))
        c,
  ];
  if (pool.length <= 1) return sorted.first;
  final weights = [
    for (final c in pool) math.exp(-(best - c.score) / temperature),
  ];
  final total = weights.fold<double>(0, (a, b) => a + b);
  var r = rng.nextDouble() * total;
  for (var i = 0; i < pool.length; i++) {
    r -= weights[i];
    if (r <= 0) return pool[i];
  }
  return pool.last;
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
