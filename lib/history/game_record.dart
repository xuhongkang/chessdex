import 'dart:convert';
import 'dart:io';

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/i18n/game_text.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/i18n/i18n.dart';

enum GameSource { local, shared, famous }

/// Who said a saved line.
enum Speaker { coach, opponent }

/// A line said during the game, after [ply] half-moves.
class SpokenLine {
  const SpokenLine(this.ply, this.text, {this.speaker = Speaker.coach});

  final int ply;
  final String text;
  final Speaker speaker;

  List<Object> toJson() => [ply, speaker == Speaker.coach ? 'c' : 'o', text];

  static SpokenLine? fromJson(Object? j) {
    if (j is! List || j.length < 3) return null;
    final ply = j[0];
    final text = j[2];
    if (ply is! int || text is! String || text.isEmpty) return null;
    return SpokenLine(
      ply,
      text,
      speaker: j[1] == 'o' ? Speaker.opponent : Speaker.coach,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpokenLine &&
      other.ply == ply &&
      other.text == text &&
      other.speaker == speaker;

  @override
  int get hashCode => Object.hash(ply, text, speaker);
}

/// Both clocks as they read after a move, as the site showed them.
typedef ClockPair = ({String white, String black});

/// A finished game that can be replayed, exported as PGN, or shared as a
/// link. The link carries the whole game, so no server is involved.
class GameRecord {
  const GameRecord({
    required this.id,
    required this.playedAt,
    required this.white,
    required this.black,
    required this.result,
    required this.uci,
    required this.san,
    this.resultText,
    this.playerWhite,
    this.opening,
    this.event,
    this.coach,
    this.opponent,
    this.dialogue = const [],
    this.grades = const [],
    this.tactics = const [],
    this.clocks = const [],
    this.review,
    this.source = GameSource.local,
  });

  final String id;
  final DateTime playedAt;
  final String white;
  final String black;

  /// PGN result: `1-0`, `0-1`, `1/2-1/2` or `*`.
  final String result;

  /// How it ended, in words ("You won on time").
  final String? resultText;

  /// The side the app's player had; null for games you only watch.
  final bool? playerWhite;
  final List<String> uci;
  final List<String> san;
  final String? opening;

  /// Where it was played ("Practice · Club", "Lichess", "London 1851").
  final String? event;
  final String? coach;

  /// Practice opponent's name, when it was one of the cast.
  final String? opponent;

  /// What the coach (and opponent) said, in order. Empty if nobody spoke.
  final List<SpokenLine> dialogue;

  /// Move grade per ply (null where nothing stood out).
  final List<MoveGrade?> grades;

  /// The tactic each ply landed, if any (empty for older or imported games).
  final List<TacticKind?> tactics;

  /// The clocks at each position (index 0 before the first move); empty for
  /// untimed, older or imported games.
  final List<ClockPair> clocks;

  /// The clocks at [ply], if the game kept them.
  ClockPair? clocksAt(int ply) =>
      ply >= 0 && ply < clocks.length ? clocks[ply] : null;

  /// The coach's takeaway, when there was one.
  final String? review;
  final GameSource source;

  int get moveCount => (uci.length + 1) ~/ 2;

  String get title => tr('{white} vs {black}', {
    'white': GameText.name(white),
    'black': GameText.name(black),
  });

  GameRecord copyWith({
    String? review,
    GameSource? source,
    String? id,
    List<SpokenLine>? dialogue,
  }) => GameRecord(
    id: id ?? this.id,
    playedAt: playedAt,
    white: white,
    black: black,
    result: result,
    uci: uci,
    san: san,
    resultText: resultText,
    playerWhite: playerWhite,
    opening: opening,
    event: event,
    coach: coach,
    opponent: opponent,
    dialogue: dialogue ?? this.dialogue,
    grades: grades,
    tactics: tactics,
    clocks: clocks,
    review: review ?? this.review,
    source: source ?? this.source,
  );

  /// FEN after [ply] half-moves (0 is the start).
  List<String> positions() {
    final game = ch.Chess();
    final out = [game.fen];
    for (final m in uci) {
      game.move({
        'from': m.substring(0, 2),
        'to': m.substring(2, 4),
        if (m.length > 4) 'promotion': m[4],
      });
      out.add(game.fen);
    }
    return out;
  }

  // ------------------------------------------------------------------ json

  Map<String, dynamic> toJson() => {
    'id': id,
    'at': playedAt.toIso8601String(),
    'w': white,
    'b': black,
    'r': result,
    if (resultText != null) 't': resultText,
    if (playerWhite != null) 'p': playerWhite! ? 'w' : 'b',
    'm': uci.join(' '),
    if (opening != null) 'o': opening,
    if (event != null) 'e': event,
    if (coach != null) 'c': coach,
    if (opponent != null) 'x': opponent,
    if (dialogue.isNotEmpty) 'd': [for (final l in dialogue) l.toJson()],
    if (grades.any((g) => g != null)) 'g': _gradesToString(grades),
    if (tactics.any((t) => t != null)) 'k': _tacticsToString(tactics),
    if (clocks.isNotEmpty)
      'q': [for (final c in clocks) '${c.white}|${c.black}'],
    if (review != null) 'v': review,
    's': source.name,
  };

  /// Null when the data is damaged or a move is illegal.
  static GameRecord? fromJson(Map<String, dynamic> j, {GameSource? source}) {
    try {
      final uci = (j['m'] as String? ?? '')
          .split(' ')
          .where((m) => m.isNotEmpty)
          .toList();
      final san = sanFromUci(uci);
      if (san == null) return null;
      final p = j['p'] as String?;
      return GameRecord(
        id: j['id'] as String? ?? _idFor(uci),
        playedAt: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime(2000),
        white: j['w'] as String? ?? 'White',
        black: j['b'] as String? ?? 'Black',
        result: j['r'] as String? ?? '*',
        resultText: j['t'] as String?,
        playerWhite: p == null ? null : p == 'w',
        uci: uci,
        san: san,
        opening: j['o'] as String?,
        event: j['e'] as String?,
        coach: j['c'] as String?,
        opponent: j['x'] as String?,
        dialogue: [
          for (final l in (j['d'] as List?) ?? const [])
            ?SpokenLine.fromJson(l),
        ],
        grades: _gradesFromString(j['g'] as String?, uci.length),
        tactics: _tacticsFromString(j['k'] as String?, uci.length),
        clocks: _clocksFrom(j['q'], uci.length),
        review: j['v'] as String?,
        source:
            source ??
            GameSource.values.firstWhere(
              (s) => s.name == j['s'],
              orElse: () => GameSource.local,
            ),
      );
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------------ links

  static const scheme = 'chessdex';

  /// `chessdex://replay/<payload>`: the game, gzipped and base64url encoded.
  String shareLink() {
    final data = toJson()
      ..remove('id')
      ..remove('s');
    final zipped = gzip.encode(utf8.encode(jsonEncode(data)));
    final payload = base64Url.encode(zipped).replaceAll('=', '');
    return '$scheme://replay/$payload';
  }

  /// Reads a shared link (or a bare payload, or PGN text) pasted anywhere
  /// in [text]. Null if nothing playable is in there.
  static GameRecord? fromShared(String text) {
    final trimmed = text.trim();
    final match = RegExp(r'chessdex://replay/([A-Za-z0-9_\-]+)')
        .firstMatch(trimmed);
    final payload =
        match?.group(1) ??
        (RegExp(r'^[A-Za-z0-9_\-]{24,}$').hasMatch(trimmed) ? trimmed : null);
    if (payload != null) {
      try {
        final padded = payload.padRight((payload.length + 3) ~/ 4 * 4, '=');
        final json = utf8.decode(gzip.decode(base64Url.decode(padded)));
        final map = jsonDecode(json) as Map<String, dynamic>;
        return fromJson(
          map,
          source: GameSource.shared,
        )?.copyWith(id: 'shared-${_idFor((map['m'] as String).split(' '))}');
      } catch (_) {
        return null;
      }
    }
    return fromPgn(trimmed, source: GameSource.shared);
  }

  // ------------------------------------------------------------------- pgn

  String toPgn() {
    final d = playedAt;
    String two(int n) => n.toString().padLeft(2, '0');
    final tags = {
      'Event': event ?? 'ChessDex game',
      'Site': 'ChessDex',
      'Date': '${d.year}.${two(d.month)}.${two(d.day)}',
      'White': white,
      'Black': black,
      'Result': result,
      'Opening': ?opening,
    };
    final moves = StringBuffer();
    for (var i = 0; i < san.length; i++) {
      if (i.isEven) moves.write('${i ~/ 2 + 1}. ');
      moves.write('${san[i]} ');
    }
    moves.write(result);
    return [
      for (final e in tags.entries) '[${e.key} "${e.value}"]',
      '',
      moves.toString(),
    ].join('\n');
  }

  /// A game from PGN movetext (tags optional).
  static GameRecord? fromPgn(
    String pgn, {
    GameSource source = GameSource.shared,
    String? id,
    DateTime? playedAt,
  }) {
    final tags = {
      for (final m in RegExp(r'\[(\w+)\s+"([^"]*)"\]').allMatches(pgn))
        m.group(1)!: m.group(2)!,
    };
    final body = pgn
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
        .replaceAll(RegExp(r'\$\d+'), ' ');
    final tokens = body
        .split(RegExp(r'\s+'))
        .map((t) => t.replaceAll(RegExp(r'^\d+\.+'), ''))
        .where((t) => t.isNotEmpty)
        .toList();
    const results = {'1-0', '0-1', '1/2-1/2', '*'};
    final game = ch.Chess();
    final uci = <String>[];
    final san = <String>[];
    var result = tags['Result'] ?? '*';
    for (final t in tokens) {
      if (results.contains(t)) {
        result = t;
        break;
      }
      final move = t.replaceAll(RegExp(r'[!?]+$'), '');
      final before = game.history.length;
      if (!game.move(move) || game.history.length == before) return null;
      final last = game.history.last.move;
      san.add(move);
      uci.add(
        '${last.fromAlgebraic}${last.toAlgebraic}'
        '${last.promotion == null ? '' : last.promotion!.name}',
      );
    }
    if (uci.isEmpty) return null;
    final date = tags['Date']?.replaceAll('.', '-').replaceAll('?', '1');
    return GameRecord(
      id: id ?? 'pgn-${_idFor(uci)}',
      playedAt: playedAt ?? DateTime.tryParse(date ?? '') ?? DateTime.now(),
      white: tags['White'] ?? 'White',
      black: tags['Black'] ?? 'Black',
      result: result,
      uci: uci,
      san: sanFromUci(uci) ?? san,
      event: tags['Event'],
      opening: tags['Opening'],
      source: source,
    );
  }
}

/// Replays UCI moves from the start; null if any is illegal.
List<String>? sanFromUci(List<String> uci) {
  final game = ch.Chess();
  final out = <String>[];
  for (final m in uci) {
    if (m.length < 4) return null;
    final legal = game
        .moves({'verbose': true})
        .cast<Map>()
        .where(
          (v) =>
              v['from'] == m.substring(0, 2) &&
              v['to'] == m.substring(2, 4) &&
              (m.length < 5 || v['promotion'] == m[4]),
        );
    if (legal.isEmpty) return null;
    out.add(legal.first['san'] as String);
    game.move({
      'from': m.substring(0, 2),
      'to': m.substring(2, 4),
      if (m.length > 4) 'promotion': m[4],
    });
  }
  return out;
}

/// Damaged or mismatched clocks read as none.
List<ClockPair> _clocksFrom(Object? j, int plies) {
  if (j is! List || j.length != plies + 1) return const [];
  final out = <ClockPair>[];
  for (final c in j) {
    final parts = c is String ? c.split('|') : const <String>[];
    if (parts.length != 2) return const [];
    out.add((white: parts[0], black: parts[1]));
  }
  return out;
}

String _idFor(List<String> uci) =>
    uci.join().hashCode.toUnsigned(32).toRadixString(36);

const _gradeChars = {
  MoveGrade.brilliant: 'X',
  MoveGrade.great: '!',
  MoveGrade.interesting: 'i',
  MoveGrade.dubious: 'd',
  MoveGrade.mistake: '?',
  MoveGrade.blunder: 'b',
  MoveGrade.book: 'k',
};

String _gradesToString(List<MoveGrade?> grades) =>
    grades.map((g) => g == null ? '.' : _gradeChars[g]!).join();

List<MoveGrade?> _gradesFromString(String? s, int plies) {
  if (s == null) return List.filled(plies, null);
  final back = {for (final e in _gradeChars.entries) e.value: e.key};
  return [for (var i = 0; i < plies; i++) i < s.length ? back[s[i]] : null];
}

const _tacticChars = {
  TacticKind.fork: 'f',
  TacticKind.pin: 'p',
  TacticKind.skewer: 's',
  TacticKind.discovered: 'd',
  TacticKind.doubleCheck: 'c',
  TacticKind.checkmate: 'm',
};

String _tacticsToString(List<TacticKind?> tactics) =>
    tactics.map((t) => t == null ? '.' : _tacticChars[t]!).join();

/// Unknown letters (from a newer version) read as no tactic.
List<TacticKind?> _tacticsFromString(String? s, int plies) {
  if (s == null) return const [];
  final back = {for (final e in _tacticChars.entries) e.value: e.key};
  return [for (var i = 0; i < plies; i++) i < s.length ? back[s[i]] : null];
}
