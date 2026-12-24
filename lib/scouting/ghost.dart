import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/scouting/scouted_game.dart';

/// What a player's public games say about them.
class ScoutReport {
  ScoutReport._({
    required this.site,
    required this.name,
    required this.games,
    required this.rating,
    required this.score,
    required this.secondsPerMove,
    required this.speeds,
    required this.whiteOpenings,
    required this.blackOpenings,
    required this.asWhite,
    required this.asBlack,
  });

  factory ScoutReport.of(
    ChessPlatform site,
    String name,
    List<ScoutedGame> games,
  ) {
    List<({String name, int games, double score})> openings(bool white) {
      final by = groupBy(
        games.where((g) => g.white == white && g.opening != null),
        (g) => _family(g.opening!),
      );
      return [
        for (final e in by.entries)
          (
            name: e.key,
            games: e.value.length,
            score: e.value.map((g) => g.score).average,
          ),
      ]..sort((a, b) => b.games - a.games);
    }

    final times = [
      for (final g in games)
        if (g.secondsPerMove != null) g.secondsPerMove!,
    ]..sort();
    return ScoutReport._(
      site: site,
      name: name,
      games: games.length,
      rating: games.map((g) => g.rating).nonNulls.firstOrNull,
      score: games.isEmpty ? 0 : games.map((g) => g.score).average,
      secondsPerMove: times.isEmpty ? null : times[times.length ~/ 2],
      speeds: {
        for (final e in groupBy(games, (g) => g.speed).entries)
          e.key: e.value.length,
      },
      whiteOpenings: openings(true).take(5).toList(),
      blackOpenings: openings(false).take(5).toList(),
      asWhite: OpeningTree.fromGames(games, white: true),
      asBlack: OpeningTree.fromGames(games, white: false),
    );
  }

  final ChessPlatform site;
  final String name;
  final int games;

  /// Their rating in the newest game.
  final int? rating;

  /// Average result, 0 to 1.
  final double score;

  /// Typical think time per move.
  final double? secondsPerMove;
  final Map<String, int> speeds;
  final List<({String name, int games, double score})> whiteOpenings;
  final List<({String name, int games, double score})> blackOpenings;
  final OpeningTree asWhite;
  final OpeningTree asBlack;

  /// Their usual speed (blitz, rapid, ...).
  String? get mainSpeed =>
      speeds.entries.sortedBy<num>((e) => -e.value).firstOrNull?.key;

  /// How they answer 1.e4 and 1.d4 as Black, most played first.
  List<TreeMove> repliesTo(String first) => asBlack.after([first]);
}

/// "Sicilian Defense" from "Sicilian Defense: Najdorf Variation" (Lichess)
/// or "Sicilian Defense Najdorf Variation" (Chess.com).
String _family(String opening) {
  final colon = opening.indexOf(':');
  if (colon > 0) return opening.substring(0, colon).trim();
  final m = RegExp(
    r'^(.*?\b(?:Opening|Defense|Defence|Gambit|Game|Attack|System))\b',
  ).firstMatch(opening);
  return (m?.group(1) ?? opening).trim();
}

/// A practice opponent built from someone's public games: it opens the way
/// they do, plays at their rating and thinks about as long as they do.
/// Practice gives you White, so a ghost plays their Black repertoire.
class Ghost {
  Ghost({
    required this.site,
    required this.name,
    required this.rating,
    required this.book,
    required this.games,
    this.secondsPerMove,
    this.mine = false,
  });

  static Ghost? fromReport(ScoutReport report, {bool mine = false}) {
    final rating = report.rating;
    if (rating == null || report.games == 0) return null;
    return Ghost(
      site: report.site,
      name: report.name,
      rating: rating,
      book: report.asBlack,
      games: report.asBlack.games,
      secondsPerMove: report.secondsPerMove,
      mine: mine,
    );
  }

  final ChessPlatform site;
  final String name;

  /// Their rating on [site].
  final int rating;

  /// Their moves as Black.
  final OpeningTree book;

  /// Games with Black behind [book].
  final int games;
  final double? secondsPerMove;

  /// A ghost of your own account (a mirror match).
  final bool mine;

  /// Chess.com ratings sit roughly 200 below Lichess ones at club level;
  /// the move models are calibrated on Lichess.
  static const chesscomOffset = 200;

  /// Strength for the engine, on the Lichess scale.
  int get elo =>
      (site == ChessPlatform.chesscom ? rating + chesscomOffset : rating).clamp(
        250,
        2800,
      );

  String get title =>
      mine ? tr('Your mirror') : tr("{name}'s ghost", {'name': name});

  /// Think time for one reply: their usual pace, give or take a third,
  /// within [cap].
  Duration thinkTime(math.Random rng, {Duration? cap}) {
    final spm = secondsPerMove;
    if (spm == null) return const Duration(seconds: 2);
    final ms = (spm * 1000 * (0.67 + rng.nextDouble() * 0.66)).round();
    final ceiling = cap?.inMilliseconds ?? 20000;
    return Duration(milliseconds: ms.clamp(400, math.max(400, ceiling)));
  }
}
