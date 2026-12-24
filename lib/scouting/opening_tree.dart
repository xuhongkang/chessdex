import 'dart:math' as math;

import 'package:chessdex/scouting/scouted_game.dart';

/// What a player has played after one move order, with their results.
typedef TreeMove = ({String uci, int games, double score});

/// A player's opening choices by move order (transpositions count as
/// different lines). Only their own moves are kept: the side they played.
class OpeningTree {
  OpeningTree._(this._next, {required this.white, required this.games});

  /// From [games] where the player had [white]'s side.
  factory OpeningTree.fromGames(
    Iterable<ScoutedGame> games, {
    required bool white,
    int plies = scoutPlies,
  }) {
    final next = <String, Map<String, ({int n, double score})>>{};
    var count = 0;
    for (final g in games) {
      if (g.white != white) continue;
      count++;
      for (var i = white ? 0 : 1; i < g.uci.length && i < plies; i += 2) {
        final at = next.putIfAbsent(g.uci.take(i).join(' '), () => {});
        final old = at[g.uci[i]];
        at[g.uci[i]] = (
          n: (old?.n ?? 0) + 1,
          score: (old?.score ?? 0) + g.score,
        );
      }
    }
    return OpeningTree._(next, white: white, games: count);
  }

  /// From whole lines in UCI, each counted [weight] times; for set
  /// repertoires rather than real games.
  factory OpeningTree.fromLines(
    List<List<String>> lines, {
    required bool white,
    int weight = 3,
  }) {
    final next = <String, Map<String, ({int n, double score})>>{};
    for (final line in lines) {
      for (var i = white ? 0 : 1; i < line.length; i += 2) {
        final at = next.putIfAbsent(line.take(i).join(' '), () => {});
        final old = at[line[i]];
        at[line[i]] = (n: (old?.n ?? 0) + weight, score: 0);
      }
    }
    return OpeningTree._(next, white: white, games: lines.length);
  }

  final Map<String, Map<String, ({int n, double score})>> _next;

  /// The side whose moves these are.
  final bool white;

  /// Games (or lines) it was built from.
  final int games;

  bool get isEmpty => _next.isEmpty;

  /// Their moves after [history], most played first.
  List<TreeMove> after(List<String> history) {
    final at = _next[history.join(' ')];
    if (at == null) return const [];
    return [
      for (final e in at.entries)
        (uci: e.key, games: e.value.n, score: e.value.score / e.value.n),
    ]..sort((a, b) => b.games - a.games);
  }

  /// One of their moves after [history], as often as they played it; null
  /// when they've reached this point fewer than [minGames] times.
  String? pick(List<String> history, math.Random rng, {int minGames = 2}) {
    final moves = after(history);
    final total = moves.fold<int>(0, (a, m) => a + m.games);
    if (total < minGames) return null;
    var r = rng.nextInt(total);
    for (final m in moves) {
      r -= m.games;
      if (r < 0) return m.uci;
    }
    return moves.first.uci;
  }
}
