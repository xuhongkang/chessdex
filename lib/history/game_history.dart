import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/history/game_record.dart';

/// Games played in this app, plus games others shared with you. Never
/// fetched from Lichess or Chess.com accounts.
class GameHistory extends ChangeNotifier {
  GameHistory({this.persist = true});

  static final GameHistory instance = GameHistory(
    persist: !Platform.environment.containsKey('FLUTTER_TEST'),
  );

  static const limit = 300;
  static const _fileName = 'game_history.json';

  final bool persist;
  final List<GameRecord> _games = [];
  late bool loaded = !persist;

  /// Newest first.
  List<GameRecord> get games => List.unmodifiable(_games);

  List<GameRecord> get played =>
      _games.where((g) => g.source == GameSource.local).toList();

  List<GameRecord> get shared =>
      _games.where((g) => g.source == GameSource.shared).toList();

  GameRecord? byId(String id) => _games.where((g) => g.id == id).firstOrNull;

  Future<void> load() async {
    if (!persist) {
      loaded = true;
      return;
    }
    try {
      final file = await _file();
      if (await file.exists()) {
        final list = jsonDecode(await file.readAsString()) as List;
        _games
          ..clear()
          ..addAll([
            for (final j in list.cast<Map<String, dynamic>>())
              ?GameRecord.fromJson(j),
          ]);
      }
    } catch (e) {
      debugPrint('Game history unreadable: $e');
    }
    loaded = true;
    notifyListeners();
  }

  /// Adds or replaces (same id) and keeps the newest [limit] games.
  Future<void> save(GameRecord game) async {
    _games.removeWhere((g) => g.id == game.id);
    _games.insert(0, game);
    _games.sort((a, b) => b.playedAt.compareTo(a.playedAt));
    if (_games.length > limit) _games.removeRange(limit, _games.length);
    notifyListeners();
    await _write();
  }

  Future<void> remove(String id) async {
    _games.removeWhere((g) => g.id == id);
    notifyListeners();
    await _write();
  }

  Future<void> _write() async {
    if (!persist) return;
    try {
      final file = await _file();
      await file.writeAsString(
        jsonEncode([for (final g in _games) g.toJson()]),
      );
    } catch (e) {
      debugPrint('Could not save game history: $e');
    }
  }

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }
}
