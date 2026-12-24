import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/scouting/game_importer.dart';
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/scout_store.dart';
import 'package:chessdex/scouting/scouted_game.dart';

/// Imports public games and keeps them fresh. Your own games sync by
/// themselves after you sign in to a site; anyone else's on request.
class ScoutService extends ChangeNotifier {
  ScoutService({GameImporter? importer, Future<ScoutStore> Function()? open})
    : _importer = importer ?? GameImporter(),
      _open = open ?? ScoutStore.open;

  static final ScoutService instance = ScoutService();

  final GameImporter _importer;
  final Future<ScoutStore> Function() _open;
  Future<ScoutStore>? _store;
  final Set<String> _busy = {};

  /// Fetches at most this many games the first time someone is imported.
  static const firstImport = 300;

  /// Don't ask a site again for the same player within this long.
  static const fresh = Duration(minutes: 2);

  Future<ScoutStore> get store => _store ??= _open();

  bool isSyncing(ChessPlatform site, String player) =>
      _busy.contains(_key(site, player));

  /// Fetches [name]'s games newer than the last import; returns how many
  /// were new. [force] skips the [fresh] window.
  Future<int> sync(
    ChessPlatform site,
    String name, {
    bool mine = false,
    bool force = false,
  }) async {
    final key = _key(site, name);
    if (!_busy.add(key)) return 0;
    notifyListeners();
    try {
      final db = await store;
      final last = await db.sync(site, name);
      if (!force &&
          last != null &&
          DateTime.now().difference(last.syncedAt) < fresh) {
        return 0;
      }
      final games = await _importer.fetch(
        site,
        name,
        since: last?.newest,
        max: firstImport,
      );
      await db.addGames(games);
      final newest = games.isEmpty
          ? null
          : games.map((g) => g.endedAt).reduce((a, b) => a.isAfter(b) ? a : b);
      await db.markSynced(site, last?.name ?? name, newest: newest, mine: mine);
      return games.length;
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  /// [sync] for the signed-in player, never throwing.
  void syncMineInBackground(ChessPlatform site, String name) {
    if (site.isPractice || name.isEmpty || name == 'unknown') return;
    unawaited(
      sync(site, name, mine: true).catchError((Object e) {
        debugPrint('Scout sync of $name failed: $e');
        return 0;
      }),
    );
  }

  /// Who [me] just played on [site]: the newest public game whose moves
  /// start like [uci]. Null when the site hasn't published it yet.
  Future<String?> identifyOpponent(
    ChessPlatform site,
    String me,
    List<String> uci,
  ) async {
    if (uci.length < 2) return null;
    final want = uci.take(scoutPlies).toList();
    for (final force in [false, true]) {
      try {
        await sync(site, me, mine: true, force: force);
      } catch (e) {
        debugPrint('Scout lookup failed: $e');
        return null;
      }
      final recent = await (await store).games(site, me, limit: 25);
      for (final g in recent) {
        if (listEquals(g.uci, want)) return g.opponent;
      }
    }
    return null;
  }

  Future<List<ScoutedGame>> games(ChessPlatform site, String name) async =>
      (await store).games(site, name);

  /// What [name]'s imported games say about them.
  Future<ScoutReport> report(ChessPlatform site, String name) async {
    final db = await store;
    final shown = (await db.sync(site, name))?.name ?? name;
    return ScoutReport.of(site, shown, await db.games(site, name));
  }

  /// A practice ghost of [name], or null without enough rated games.
  Future<Ghost?> ghost(ChessPlatform site, String name) async {
    final db = await store;
    final mine = (await db.sync(site, name))?.mine ?? false;
    return Ghost.fromReport(await report(site, name), mine: mine);
  }

  /// People you've played online, from your synced games.
  Future<List<({ChessPlatform site, String name, int games, int? rating})>>
  playedAgainst() async {
    final db = await store;
    final out = <({ChessPlatform site, String name, int games, int? rating})>[];
    for (final me in await mine()) {
      for (final o in await db.opponentsOf(me.site, me.player)) {
        out.add((
          site: me.site,
          name: o.name,
          games: o.games,
          rating: o.rating,
        ));
      }
    }
    return out;
  }

  /// Everyone imported (yourself included), most recent first.
  Future<List<ScoutSync>> scouted() async => (await store).players();

  /// Signed-in players whose games were synced, per site.
  Future<List<ScoutSync>> mine() async => [
    for (final s in await (await store).players())
      if (s.mine) s,
  ];

  static String _key(ChessPlatform site, String name) =>
      '${site.id}:${name.toLowerCase()}';
}
