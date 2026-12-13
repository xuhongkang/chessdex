@Tags(['manual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/agnes_client.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/history/famous_dialogue.dart';
import 'package:chessdex/history/famous_games.dart';

/// Writes [FamousDialogue.asset]: every coach watching every famous game.
/// Games and coaches already in the file are kept, so a rerun only fills
/// gaps; `FAMOUS_ONLY=<id>` limits a run to one game. Never runs by default:
///   AGNES_API_KEY=sk-... flutter test --tags manual \
///     test/manual/famous_dialogue_gen_test.dart
void main() {
  final key = Platform.environment['AGNES_API_KEY'];

  test(
    'pre-write famous game dialogue for every coach',
    () async {
      final file = File(FamousDialogue.asset);
      final out = <String, Map<String, Object>>{
        for (final e in (jsonDecode(file.readAsStringSync()) as Map).entries)
          e.key as String: Map<String, Object>.from(e.value as Map),
      };
      // Lines written under older rules are rechecked; a pair with any bad
      // line is dropped and rewritten.
      for (final g in famousGames) {
        final byPly = {for (final m in momentsOf(g)) m.ply: m};
        out[g.id]?.removeWhere((coach, lines) {
          final bad = (lines as List).any((l) {
            final m = byPly[(l as List)[0]];
            return m == null || cleanLine(l[2] as String, m, g) != l[2];
          });
          // ignore: avoid_print
          if (bad) print('rewriting ${g.id} · $coach');
          return bad;
        });
      }
      final only = Platform.environment['FAMOUS_ONLY'];
      final jobs = [
        for (final g in famousGames)
          if (only == null || only == g.id)
            for (final c in CoachId.values)
              if (!(out[g.id]?.containsKey(c.name) ?? false)) (g, c),
      ];
      // ignore: avoid_print
      print('${jobs.length} game × coach pairs to write');
      var done = 0;
      // One request at a time: the API rate-limits hard and says how long
      // to wait.
      for (final (game, coach) in jobs) {
        final moments = momentsOf(game);
        List<List<Object>>? lines;
        for (var attempt = 0; attempt < 8 && lines == null; attempt++) {
          final (raw, wait) = await _complete(
            key!,
            famousSystemPrompt(coach),
            famousUserPrompt(game, moments),
          );
          if (wait != null) {
            // ignore: avoid_print
            print('  rate limited, waiting ${wait.inSeconds}s');
            await Future<void>.delayed(wait);
            attempt--;
            continue;
          }
          lines = raw == null ? null : parseLines(raw, moments, game);
        }
        if (lines != null) {
          out.putIfAbsent(game.id, () => {})[coach.name] = lines;
          _save(file, out);
        }
        done++;
        // ignore: avoid_print
        print(
          '[$done/${jobs.length}] ${game.id} · ${coach.title}'
          '${lines == null ? ' (skipped; rerun to fill)' : ''}',
        );
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      final parsed = FamousDialogue.parse(file.readAsStringSync());
      for (final g in famousGames.where((g) => only == null || only == g.id)) {
        expect(parsed[g.id]?.length, CoachId.values.length, reason: g.id);
      }
    },
    skip: key == null ? 'set AGNES_API_KEY' : false,
    timeout: const Timeout(Duration(hours: 4)),
  );
}

/// Chat completion text, or how long the API asked us to back off.
Future<(String?, Duration?)> _complete(
  String key,
  String system,
  String user,
) async {
  const base = 'https://apihub.agnes-ai.com/v1';
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final req = await client.postUrl(Uri.parse('$base/chat/completions'));
    req.headers
      ..set(HttpHeaders.authorizationHeader, 'Bearer $key')
      ..contentType = ContentType.json;
    req.write(
      jsonEncode({
        'model': AgnesClient().model,
        'max_tokens': 1400,
        'temperature': 0.8,
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': user},
        ],
      }),
    );
    final res = await req.close().timeout(const Duration(seconds: 90));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 429) {
      final s = int.tryParse(res.headers.value('retry-after') ?? '') ?? 60;
      return (null, Duration(seconds: s + 2));
    }
    if (res.statusCode != 200) return (null, null);
    final choices = (jsonDecode(body) as Map)['choices'] as List?;
    final text = (choices?.firstOrNull as Map?)?['message']?['content'];
    return (text is String ? text : null, null);
  } catch (_) {
    return (null, null);
  } finally {
    client.close(force: true);
  }
}

void _save(File file, Map<String, Map<String, Object>> out) {
  final ordered = {
    for (final g in famousGames)
      if (out[g.id] case final byCoach?)
        g.id: {for (final c in CoachId.values) c.name: ?byCoach[c.name]},
  };
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent(' ').convert(ordered)}\n',
  );
}

/// Something worth talking about, after [ply] half-moves.
class Moment {
  Moment(this.ply, this.fact, this.squares, this.san, this.weight);
  final int ply;
  final String fact;
  final Set<String> squares;
  final String san;
  final int weight;
}

const _values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 0};
const _names = {
  'p': 'pawn',
  'n': 'knight',
  'b': 'bishop',
  'r': 'rook',
  'q': 'queen',
  'k': 'king',
};

String _lead(int points) => switch (points) {
  1 => 'is a pawn up',
  2 => 'is two pawns up',
  3 || 4 => 'is a piece up',
  5 || 6 => 'is a rook up',
  _ => 'is far ahead in material',
};

int _material(ch.Chess c, ch.Color side) {
  var sum = 0;
  for (final sq in ch.Chess.SQUARES.keys) {
    final p = c.get(sq);
    if (p != null && p.color == side) sum += _values[p.type.name]!;
  }
  return sum;
}

/// Facts from replaying the game: captures, sacrifices, checks, castling,
/// promotions and the finish. Picks about a dozen, spread over the game.
List<Moment> momentsOf(FamousGame g) {
  final rec = g.record;
  final c = ch.Chess();
  final all = <Moment>[];
  final n = rec.san.length;
  int diff() => _material(c, ch.Color.WHITE) - _material(c, ch.Color.BLACK);
  final swings = <int>[diff()];
  for (var i = 0; i < n; i++) {
    final san = rec.san[i];
    final uci = rec.uci[i];
    final from = uci.substring(0, 2), to = uci.substring(2, 4);
    final white = c.turn == ch.Color.WHITE;
    final who = shortName(white ? g.white : g.black);
    final mover = c.get(from);
    final victim = c.get(to);
    c.move(san);
    swings.add(diff());
    final piece = _names[mover?.type.name] ?? 'piece';
    final parts = <String>[];
    var weight = 0;
    if (san.startsWith('O-O')) {
      parts.add('$who castles ${san == 'O-O-O' ? 'queenside' : 'kingside'}');
      weight = 2;
    } else if (victim != null) {
      parts.add('$who\'s $piece takes the ${_names[victim.type.name]} on $to');
      weight = _values[victim.type.name]! >= 3 ? 3 : 1;
    } else {
      parts.add('$who moves the $piece from $from to $to');
    }
    if (uci.length == 5) {
      parts.add('the pawn promotes to a ${_names[uci[4]]}');
      weight = 6;
    }
    if (c.in_checkmate) {
      parts.add('checkmate');
      weight = 10;
    } else if (c.in_check) {
      parts.add('check');
      weight += 1;
    }
    // Material once any run of recaptures is over, so a trade reads even.
    final c2 = ch.Chess()..load(c.fen);
    var j = i + 1;
    while (j < n && j - i <= 4 && rec.san[j].contains('x')) {
      c2.move(rec.san[j++]);
    }
    final d = _material(c2, ch.Color.WHITE) - _material(c2, ch.Color.BLACK);
    parts.add(
      d == 0
          ? 'material even'
          : '${d > 0 ? shortName(g.white) : shortName(g.black)} '
                '${_lead(d.abs())}',
    );
    all.add(Moment(i + 1, parts.join(', '), {from, to}, san, weight));
  }
  // A sacrifice: the mover is down 2+ after the reply and still down two
  // and three moves later, so a plain trade doesn't count.
  for (var i = 0; i + 2 < swings.length; i++) {
    final sign = i.isEven ? 1 : -1;
    final drop = (swings[i + 2] - swings[i]) * sign;
    int after(int k) => (swings[(i + k).clamp(0, n)] - swings[i]) * sign;
    if (drop <= -2 && after(4) <= -1 && after(6) <= -1) {
      final m = all[i];
      all[i] = Moment(
        m.ply,
        '${m.fact} (a sacrifice)',
        m.squares,
        m.san,
        m.weight + 5,
      );
    }
  }
  final end = all.last;
  final last = all[n - 1] = Moment(
    end.ply,
    '${end.fact}. Final move; result ${g.result}'
    '${c.in_checkmate ? '' : switch (g.result) {
            '1-0' => '. Not mate: ${shortName(g.black)} resigns',
            '0-1' => '. Not mate: ${shortName(g.white)} resigns',
            _ => '. A draw',
          }}',
    end.squares,
    end.san,
    100,
  );

  final target = (n / 5).clamp(8, 18).round();
  final picked = <Moment>[all.first];
  final ranked = [...all.skip(1)]..sort((a, b) => b.weight - a.weight);
  final gap = (n / (target * 1.6)).clamp(2, 12).round();
  for (final m in ranked) {
    if (picked.length >= target) break;
    if (picked.every((p) => (p.ply - m.ply).abs() >= gap)) picked.add(m);
  }
  if (!picked.contains(last)) {
    picked
      ..removeWhere((p) => (p.ply - last.ply).abs() < gap)
      ..add(last);
  }
  return picked..sort((a, b) => a.ply - b.ply);
}

const _short = {
  'Ding Liren': 'Ding',
  'Gukesh D': 'Gukesh',
  'Duke Karl & Count Isouard': 'the Duke',
  'Deep Blue': 'Deep Blue',
  'Kermur de Legal': 'Légal',
  'Saint Brie': 'Saint Brie',
  'Curt von Bardeleben': 'von Bardeleben',
};

/// How a coach refers to a player out loud.
String shortName(String full) => _short[full] ?? full.split(' ').last;

String famousSystemPrompt(CoachId who) =>
    '''
You are ${who.title} (${who.role}), a chess COACH in a retro chess game.
Voice: ${who.voice}
Let your personality show in most lines (humor, temperament, quirks), in
plain natural English: no accents, dialect, foreign words or catchphrases.
${who.level.speech}

You are sitting next to your student, replaying a famous game together.
Neither of you played it. "You" always means your student, who is only
watching: never say "you" won, resigned, played or are winning. Call the
players by the short names given, spelled exactly. Only say a game won a
title if the story says this exact game decided it. React like a person watching live:
surprise, tension, little lessons, your own personality. Don't just
narrate the move; say what it means or how it feels.
Facts only: use the moment's fact, the material count and the story of
the game. Never count material in numbers. Never call a move a blunder, mistake or sacrifice unless the
fact or the story says so. A capture that only wins back material is a
trade. If the final move is not checkmate, the loser resigned there.
Name a square only if it appears in that moment's fact.
One or two short sentences per line, under 25 words.
Reply with JSON only: [{"ply": <number>, "text": "<line>"}, ...]
''';

String famousUserPrompt(FamousGame g, List<Moment> moments) {
  final rec = g.record;
  return '''
Game: ${g.title}. ${g.white} (White, call them ${shortName(g.white)}) vs ${g.black} (Black, call them ${shortName(g.black)}), ${g.event} ${g.year}. Result ${g.result}.
${rec.opening == null ? '' : 'Opening: ${rec.opening}.\n'}What happens: ${g.summary}
Why it matters: ${g.why}
Total half-moves: ${rec.san.length}.

Moments (write exactly one line for each, using its ply):
${moments.map((m) => '- ply ${m.ply} (move ${(m.ply + 1) ~/ 2}, ${m.san}): ${m.fact}').join('\n')}
''';
}

/// Accepts the reply only if it covers the moments with clean lines.
List<List<Object>>? parseLines(
  String raw,
  List<Moment> moments,
  FamousGame game,
) {
  final start = raw.indexOf('['), end = raw.lastIndexOf(']');
  if (start < 0 || end <= start) return null;
  final Object? json;
  try {
    json = jsonDecode(raw.substring(start, end + 1));
  } catch (_) {
    return null;
  }
  if (json is! List) return null;
  final byPly = {for (final m in moments) m.ply: m};
  final lines = <List<Object>>[];
  for (final e in json) {
    if (e is! Map) continue;
    final ply = e['ply'], text = e['text'];
    if (ply is! int || text is! String) continue;
    final m = byPly[ply];
    if (m == null || lines.any((l) => l[0] == ply)) continue;
    final clean = cleanLine(text, m, game);
    if (clean != null) lines.add([ply, 'c', clean]);
  }
  if (lines.length < moments.length * 0.7) return null;
  return lines..sort((a, b) => (a[0] as int) - (b[0] as int));
}

/// Games that settled a world title on their last move.
const _titleDeciders = {
  'topalov-anand-12',
  'carlsen-karjakin-tb4',
  'nepo-ding-tb4',
  'ding-gukesh-14',
};

final _youPlayed = RegExp(
  r"\byou(?:'re| are| were)?\s+(?:resign\w*|win\w*|won|los[et]\w*|sacrific\w*|"
  r'play\w*|trade\w*|take\w*|grab\w*|castle\w*|push\w*|check\w*)|'
  r'\b(?:in )?your favou?r\b',
  caseSensitive: false,
);
final _claimsTitle = RegExp(
  r'\b(?:takes?|took|wins?|won|is now|keeps?|kept)\s+(?:the\s+)?'
  r'(?:world\s+)?(?:title|crown)\b|\bis\s+(?:now\s+)?(?:the\s+)?'
  r'(?:new\s+)?(?:world\s+)?champion\b|\bchampion!',
  caseSensitive: false,
);
final _claimsMate = RegExp(
  r"\bcheckmate\s*[!.]|\bmate\s*!|\bit'?s\s+(?:check)?mate\b|\bmate in 0\b",
  caseSensitive: false,
);

String? cleanLine(String raw, Moment m, FamousGame game) {
  var text = raw
      .replaceAll(RegExp(r'[*_`#>]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  text = text.replaceAll(RegExp('^["“”\']+|["“”\']+\$'), '').trim();
  if (text.isEmpty || text.length > 200) return null;
  if (RegExp(r'\bpoints?\b', caseSensitive: false).hasMatch(text)) return null;
  if (!m.squares.containsAll(squaresIn(text))) return null;
  if (_youPlayed.hasMatch(text)) return null;
  if (RegExp(r'([A-Za-z])\1\1').hasMatch(text)) return null;
  if (!_titleDeciders.contains(game.id) && _claimsTitle.hasMatch(text)) {
    return null;
  }
  if (!game.moves.contains('#') && _claimsMate.hasMatch(text)) return null;
  if (_misspellsPlayer(text, game)) return null;
  if (soundsPerformative(text)) return null;
  return text;
}

/// A word one or two letters off a player's name ("Capabanga").
bool _misspellsPlayer(String text, FamousGame game) {
  final names = {
    for (final n in [game.white, game.black])
      for (final w in shortName(n).split(' '))
        if (w.length >= 5) ...[w, _plain(w)],
  };
  for (final w in RegExp(r'\b[A-Z][A-Za-zÀ-ÿ]{4,}').allMatches(text)) {
    final word = w.group(0)!;
    if (names.contains(word) || names.contains(_plain(word))) continue;
    if (names.any((n) => _distance(word, n) <= (n.length < 7 ? 1 : 2))) {
      return true;
    }
  }
  return false;
}

String _plain(String s) => s
    .replaceAll(RegExp('[éèê]'), 'e')
    .replaceAll(RegExp('[áà]'), 'a')
    .replaceAll('ä', 'a')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u');

int _distance(String a, String b) {
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}
