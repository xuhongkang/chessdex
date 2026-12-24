import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/scouting/scouted_game.dart';

/// Why an import stopped.
enum ImportFailure { notFound, rateLimited, network }

class ImportException implements Exception {
  const ImportException(this.failure, [this.detail]);
  final ImportFailure failure;
  final String? detail;

  @override
  String toString() =>
      'ImportException($failure${detail == null ? '' : ', $detail'})';
}

/// Fetches a player's public games from the sites' open APIs: no login, no
/// key. Lichess streams them in one request; Chess.com serves one archive
/// per month, read newest first.
class GameImporter {
  GameImporter({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _headers = {
    'User-Agent': 'ChessDex (https://github.com/xuhongkang/ChessDex)',
  };

  /// Up to [max] of [username]'s games that ended after [since], newest
  /// first.
  Future<List<ScoutedGame>> fetch(
    ChessPlatform site,
    String username, {
    DateTime? since,
    int max = 300,
  }) => switch (site) {
    ChessPlatform.lichess => _lichess(username, since: since, max: max),
    ChessPlatform.chesscom => _chesscom(username, since: since, max: max),
    ChessPlatform.practice => Future.value(const []),
  };

  Future<List<ScoutedGame>> _lichess(
    String username, {
    DateTime? since,
    required int max,
  }) async {
    final uri = Uri.https('lichess.org', '/api/games/user/$username', {
      'max': '$max',
      'moves': 'true',
      'clocks': 'true',
      'opening': 'true',
      'since': ?since == null ? null : '${since.millisecondsSinceEpoch + 1}',
    });
    final body = await _get(uri, accept: 'application/x-ndjson');
    return compute(_parseLichess, (body: body, player: username));
  }

  Future<List<ScoutedGame>> _chesscom(
    String username, {
    DateTime? since,
    required int max,
  }) async {
    final name = username.toLowerCase();
    final list = jsonDecode(
      await _get(
        Uri.https('api.chess.com', '/pub/player/$name/games/archives'),
      ),
    );
    final archives = ((list as Map)['archives'] as List? ?? const [])
        .cast<String>()
        .reversed;
    final out = <ScoutedGame>[];
    for (final url in archives) {
      final month = _archiveMonth(url);
      if (since != null && month != null && month.isBefore(_monthOf(since))) {
        break;
      }
      final body = await _get(Uri.parse(url));
      final games = await compute(_parseChesscom, (body: body, player: name));
      for (final g in games) {
        if (since == null || g.endedAt.isAfter(since)) out.add(g);
      }
      if (out.length >= max) break;
    }
    out.sort((a, b) => b.endedAt.compareTo(a.endedAt));
    return out.take(max).toList();
  }

  Future<String> _get(Uri uri, {String accept = 'application/json'}) async {
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: {..._headers, 'Accept': accept})
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      throw ImportException(ImportFailure.network, '$e');
    }
    return switch (res.statusCode) {
      200 => utf8.decode(res.bodyBytes),
      404 || 410 => throw const ImportException(ImportFailure.notFound),
      429 => throw const ImportException(ImportFailure.rateLimited),
      _ => throw ImportException(ImportFailure.network, '${res.statusCode}'),
    };
  }

  void close() => _client.close();
}

/// `.../games/2026/11` → 1 Nov 2026.
DateTime? _archiveMonth(String url) {
  final m = RegExp(r'/(\d{4})/(\d{2})$').firstMatch(url);
  if (m == null) return null;
  return DateTime.utc(int.parse(m.group(1)!), int.parse(m.group(2)!));
}

DateTime _monthOf(DateTime t) => DateTime.utc(t.toUtc().year, t.toUtc().month);

List<ScoutedGame> _parseLichess(({String body, String player}) a) => [
  for (final line in const LineSplitter().convert(a.body))
    if (line.trim().isNotEmpty)
      ?parseLichessGame(jsonDecode(line) as Map<String, dynamic>, a.player),
];

List<ScoutedGame> _parseChesscom(({String body, String player}) a) {
  final games = (jsonDecode(a.body) as Map)['games'] as List? ?? const [];
  return [
    for (final g in games)
      ?parseChesscomGame(g as Map<String, dynamic>, a.player),
  ];
}
