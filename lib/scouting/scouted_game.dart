import 'package:chess/chess.dart' as ch;

import 'package:chessdex/automation/adapters/platform_adapter.dart';

/// How many half-moves of each game are kept: enough for an opening tree.
const scoutPlies = 24;

/// One public game, seen from [player]'s side.
class ScoutedGame {
  const ScoutedGame({
    required this.site,
    required this.id,
    required this.player,
    required this.white,
    required this.endedAt,
    required this.uci,
    required this.score,
    required this.speed,
    required this.opponent,
    this.rating,
    this.opponentRating,
    this.secondsPerMove,
    this.opening,
  });

  final ChessPlatform site;
  final String id;

  /// Lower-case username whose games these are.
  final String player;

  /// Whether [player] had white.
  final bool white;
  final DateTime endedAt;

  /// The first [scoutPlies] moves.
  final List<String> uci;

  /// 1, 0.5 or 0 for [player].
  final double score;

  /// bullet, blitz, rapid, classical or daily.
  final String speed;

  /// The other player's username, as the site shows it.
  final String opponent;
  final int? rating;
  final int? opponentRating;

  /// [player]'s average think time, when the game had a clock.
  final double? secondsPerMove;
  final String? opening;

  Map<String, Object?> toRow() => {
    'site': site.id,
    'id': id,
    'player': player,
    'white': white ? 1 : 0,
    'ended_at': endedAt.millisecondsSinceEpoch,
    'moves': uci.join(' '),
    'score': score,
    'speed': speed,
    'opponent': opponent,
    'rating': rating,
    'opp_rating': opponentRating,
    'spm': secondsPerMove,
    'opening': opening,
  };

  static ScoutedGame fromRow(Map<String, Object?> r) => ScoutedGame(
    site: r['site'] == 'lichess'
        ? ChessPlatform.lichess
        : ChessPlatform.chesscom,
    id: r['id']! as String,
    player: r['player']! as String,
    white: r['white'] == 1,
    endedAt: DateTime.fromMillisecondsSinceEpoch(r['ended_at']! as int),
    uci: (r['moves']! as String).split(' ').where((m) => m.isNotEmpty).toList(),
    score: (r['score']! as num).toDouble(),
    speed: r['speed']! as String,
    opponent: r['opponent']! as String,
    rating: r['rating'] as int?,
    opponentRating: r['opp_rating'] as int?,
    secondsPerMove: (r['spm'] as num?)?.toDouble(),
    opening: r['opening'] as String?,
  );
}

/// UCI for the first [limit] SAN moves; stops at the first it can't play.
List<String> uciFromSan(Iterable<String> san, {int limit = scoutPlies}) {
  final game = ch.Chess();
  final out = <String>[];
  for (final s in san) {
    if (out.length >= limit) break;
    final before = game.history.length;
    if (!game.move(s) || game.history.length == before) break;
    final m = game.history.last.move;
    out.add('${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}');
  }
  return out;
}

/// Average seconds [white]'s side spent per move, from the clock left after
/// each move (index 0 is White's first move).
double? secondsPerMove(
  List<double> clocks, {
  required bool white,
  required double initial,
  required double increment,
}) {
  final mine = [
    for (var i = white ? 0 : 1; i < clocks.length; i += 2) clocks[i],
  ];
  if (mine.length < 5) return null;
  final used = initial + increment * mine.length - mine.last;
  if (used <= 0) return null;
  return used / mine.length;
}

/// A game from the Lichess export (`/api/games/user`, NDJSON with clocks
/// and openings) for [player]; null for variants, bots, aborts and
/// games from a set-up position.
ScoutedGame? parseLichessGame(Map<String, dynamic> j, String player) {
  if (j['variant'] != 'standard' || j['initialFen'] != null) return null;
  final status = j['status'];
  if (status == 'aborted' || status == 'noStart' || status == 'created') {
    return null;
  }
  final players = j['players'] as Map<String, dynamic>?;
  final w = players?['white'] as Map<String, dynamic>?;
  final b = players?['black'] as Map<String, dynamic>?;
  final wName = (w?['user'] as Map?)?['name'] as String?;
  final bName = (b?['user'] as Map?)?['name'] as String?;
  if (wName == null || bName == null) return null;
  final me = player.toLowerCase();
  final white = wName.toLowerCase() == me;
  if (!white && bName.toLowerCase() != me) return null;
  final san = (j['moves'] as String? ?? '')
      .split(' ')
      .where((m) => m.isNotEmpty);
  final uci = uciFromSan(san);
  if (uci.isEmpty) return null;
  final winner = j['winner'];
  final score = winner == null
      ? 0.5
      : ((winner == 'white') == white ? 1.0 : 0.0);
  final clock = j['clock'] as Map<String, dynamic>?;
  final clocks = (j['clocks'] as List?)?.map((c) => (c as num) / 100).toList();
  return ScoutedGame(
    site: ChessPlatform.lichess,
    id: j['id'] as String,
    player: me,
    white: white,
    endedAt: DateTime.fromMillisecondsSinceEpoch(
      (j['lastMoveAt'] ?? j['createdAt'] ?? 0) as int,
    ),
    uci: uci,
    score: score,
    speed: switch (j['speed']) {
      'ultraBullet' || 'bullet' => 'bullet',
      'blitz' => 'blitz',
      'rapid' => 'rapid',
      'correspondence' => 'daily',
      _ => 'classical',
    },
    opponent: white ? bName : wName,
    rating: ((white ? w : b)?['rating'] as num?)?.toInt(),
    opponentRating: ((white ? b : w)?['rating'] as num?)?.toInt(),
    secondsPerMove: clock == null || clocks == null
        ? null
        : secondsPerMove(
            clocks,
            white: white,
            initial: (clock['initial'] as num).toDouble(),
            increment: (clock['increment'] as num).toDouble(),
          ),
    opening: (j['opening'] as Map?)?['name'] as String?,
  );
}

const _chesscomDraws = {
  'agreed',
  'repetition',
  'stalemate',
  'insufficient',
  '50move',
  'timevsinsufficient',
};

/// A game from a Chess.com monthly archive (`/pub/player/{name}/games/...`)
/// for [player]; null for variants and odds games.
ScoutedGame? parseChesscomGame(Map<String, dynamic> j, String player) {
  if (j['rules'] != 'chess') return null;
  final pgn = j['pgn'] as String?;
  if (pgn == null || pgn.contains('[SetUp "1"]')) return null;
  final w = j['white'] as Map<String, dynamic>?;
  final b = j['black'] as Map<String, dynamic>?;
  final wName = w?['username'] as String?;
  final bName = b?['username'] as String?;
  if (wName == null || bName == null) return null;
  final me = player.toLowerCase();
  final white = wName.toLowerCase() == me;
  if (!white && bName.toLowerCase() != me) return null;

  final body = pgn.replaceAll(RegExp(r'^\[.*\]\s*$', multiLine: true), ' ');
  final clocks = [
    for (final m in RegExp(
      r'\[%clk (\d+):(\d+):(\d+(?:\.\d+)?)\]',
    ).allMatches(body))
      int.parse(m.group(1)!) * 3600 +
          int.parse(m.group(2)!) * 60 +
          double.parse(m.group(3)!),
  ];
  final san = body
      .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
      .replaceAll(RegExp(r'\$\d+'), ' ')
      .split(RegExp(r'\s+'))
      .map((t) => t.replaceAll(RegExp(r'^\d+\.+'), ''))
      .where(
        (t) => t.isNotEmpty && !RegExp(r'^(1-0|0-1|1/2-1/2|\*)$').hasMatch(t),
      );
  final uci = uciFromSan(san);
  if (uci.isEmpty) return null;

  final mine = (white ? w : b)!['result'] as String?;
  final score = mine == 'win'
      ? 1.0
      : _chesscomDraws.contains(mine)
      ? 0.5
      : 0.0;
  final tc = (j['time_control'] as String? ?? '').split('+');
  final daily =
      (j['time_class'] as String?) == 'daily' || tc.first.contains('/');
  final initial = double.tryParse(tc.first);
  final url = j['url'] as String? ?? '';
  return ScoutedGame(
    site: ChessPlatform.chesscom,
    id: url.isEmpty ? '${j['end_time']}' : url.split('/').last,
    player: me,
    white: white,
    endedAt: DateTime.fromMillisecondsSinceEpoch(
      ((j['end_time'] as num?) ?? 0).toInt() * 1000,
    ),
    uci: uci,
    score: score,
    speed: daily ? 'daily' : (j['time_class'] as String? ?? 'blitz'),
    opponent: white ? bName : wName,
    rating: ((white ? w : b)!['rating'] as num?)?.toInt(),
    opponentRating: ((white ? b : w)!['rating'] as num?)?.toInt(),
    secondsPerMove: daily || initial == null
        ? null
        : secondsPerMove(
            clocks,
            white: white,
            initial: initial,
            increment: tc.length > 1 ? double.tryParse(tc[1]) ?? 0 : 0,
          ),
    opening: chesscomOpening(j['eco'] as String?),
  );
}

/// "Sicilian Defense Najdorf Variation" from Chess.com's opening URL
/// (`.../openings/Sicilian-Defense-Najdorf-Variation-6.Be3`).
String? chesscomOpening(String? url) {
  if (url == null || !url.contains('/openings/')) return null;
  var slug = Uri.decodeComponent(url.split('/openings/').last);
  final moves = RegExp(r'-\d+\.|\.\.\.').firstMatch(slug);
  if (moves != null) slug = slug.substring(0, moves.start);
  final name = slug.replaceAll('-', ' ').trim();
  return name.isEmpty ? null : name;
}
