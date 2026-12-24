import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/scouting/scouted_game.dart';

/// When a player's games were last fetched, and the newest game seen.
typedef ScoutSync = ({
  ChessPlatform site,
  String player,
  String name,
  DateTime syncedAt,
  DateTime? newest,
  bool mine,
});

/// Imported public games, per site and player.
class ScoutStore {
  ScoutStore._(this._db);

  final Database _db;

  /// Opens the store in Application Support, or at [path] (tests pass
  /// `inMemoryDatabasePath`).
  static Future<ScoutStore> open({String? path}) async {
    final file =
        path ??
        p.join(
          (await getApplicationSupportDirectory()).path,
          'chessdex_scouting.db',
        );
    final db = await openDatabase(
      file,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE games (
            site TEXT NOT NULL, player TEXT NOT NULL, id TEXT NOT NULL,
            white INTEGER NOT NULL, ended_at INTEGER NOT NULL,
            moves TEXT NOT NULL, score REAL NOT NULL, speed TEXT NOT NULL,
            opponent TEXT NOT NULL, rating INTEGER, opp_rating INTEGER,
            spm REAL, opening TEXT,
            PRIMARY KEY (site, player, id))''');
        await db.execute(
          'CREATE INDEX games_by_player ON games (site, player, ended_at)',
        );
        await db.execute('''
          CREATE TABLE sync (
            site TEXT NOT NULL, player TEXT NOT NULL, name TEXT NOT NULL,
            synced_at INTEGER NOT NULL, newest INTEGER, mine INTEGER NOT NULL,
            PRIMARY KEY (site, player))''');
      },
    );
    return ScoutStore._(db);
  }

  Future<void> close() => _db.close();

  Future<void> addGames(List<ScoutedGame> games) async {
    final batch = _db.batch();
    for (final g in games) {
      batch.insert(
        'games',
        g.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// [player]'s games, newest first.
  Future<List<ScoutedGame>> games(
    ChessPlatform site,
    String player, {
    int? limit,
  }) async {
    final rows = await _db.query(
      'games',
      where: 'site = ? AND player = ?',
      whereArgs: [site.id, player.toLowerCase()],
      orderBy: 'ended_at DESC',
      limit: limit,
    );
    return rows.map(ScoutedGame.fromRow).toList();
  }

  Future<void> markSynced(
    ChessPlatform site,
    String name, {
    required DateTime? newest,
    bool mine = false,
  }) async {
    final player = name.toLowerCase();
    final old = await sync(site, player);
    await _db.insert('sync', {
      'site': site.id,
      'player': player,
      'name': name,
      'synced_at': DateTime.now().millisecondsSinceEpoch,
      'newest': (newest ?? old?.newest)?.millisecondsSinceEpoch,
      'mine': mine || (old?.mine ?? false) ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<ScoutSync?> sync(ChessPlatform site, String player) async {
    final rows = await _db.query(
      'sync',
      where: 'site = ? AND player = ?',
      whereArgs: [site.id, player.toLowerCase()],
    );
    return rows.isEmpty ? null : _syncFrom(rows.first);
  }

  /// Everyone imported, most recently synced first.
  Future<List<ScoutSync>> players() async {
    final rows = await _db.query('sync', orderBy: 'synced_at DESC');
    return rows.map(_syncFrom).toList();
  }

  /// People [me] played on [site], most recent first, with game counts.
  Future<List<({String name, int games, DateTime last, int? rating})>>
  opponentsOf(ChessPlatform site, String me, {int limit = 30}) async {
    final rows = await _db.rawQuery(
      '''SELECT opponent, COUNT(*) AS n, MAX(ended_at) AS last,
           MAX(opp_rating) AS rating
         FROM games WHERE site = ? AND player = ?
         GROUP BY LOWER(opponent) ORDER BY last DESC LIMIT ?''',
      [site.id, me.toLowerCase(), limit],
    );
    return [
      for (final r in rows)
        (
          name: r['opponent']! as String,
          games: r['n']! as int,
          last: DateTime.fromMillisecondsSinceEpoch(r['last']! as int),
          rating: r['rating'] as int?,
        ),
    ];
  }

  Future<void> forget(ChessPlatform site, String player) async {
    final args = [site.id, player.toLowerCase()];
    await _db.delete(
      'games',
      where: 'site = ? AND player = ?',
      whereArgs: args,
    );
    await _db.delete('sync', where: 'site = ? AND player = ?', whereArgs: args);
  }

  static ScoutSync _syncFrom(Map<String, Object?> r) => (
    site: r['site'] == 'lichess'
        ? ChessPlatform.lichess
        : ChessPlatform.chesscom,
    player: r['player']! as String,
    name: r['name']! as String,
    syncedAt: DateTime.fromMillisecondsSinceEpoch(r['synced_at']! as int),
    newest: r['newest'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(r['newest']! as int),
    mine: r['mine'] == 1,
  );
}
