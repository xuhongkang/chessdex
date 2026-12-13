import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/objectives/objective_defs.dart';

/// One quick-check answer, kept so reads can be compared across games.
class ReadRecord {
  const ReadRecord({
    required this.game,
    required this.objective,
    required this.read,
    required this.ply,
    this.board,
  });

  final String game;
  final Objective objective;
  final String read;

  /// The board's own answer at that moment (null: in between).
  final String? board;
  final int ply;

  Map<String, dynamic> toJson() => {
    'game': game,
    'objective': objective.name,
    'read': read,
    'ply': ply,
    if (board != null) 'board': board,
  };

  /// Null for records this version cannot use (unknown objective, bad shape).
  static ReadRecord? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final objective = Objective.byName(raw['objective'] as String?);
    final read = raw['read'];
    if (objective == null || read is! String) return null;
    return ReadRecord(
      game: raw['game'] as String? ?? '',
      objective: objective,
      read: read,
      ply: (raw['ply'] as num?)?.toInt() ?? 0,
      board: raw['board'] as String?,
    );
  }
}

/// Durable preferences and quick-check history across sessions.
///
/// Older versions stored `questHistory`, `preferredStance` and
/// `lastPositionCharacter`; those keys are ignored and dropped on save.
class ObjectivesStore {
  static const _fileName = 'objectives_store.json';
  static const maxReads = 300;

  /// Quick checks on or off (key kept from when they were "quests").
  bool questsEnabled = true;
  List<ReadRecord> reads = [];
  String? lastGameId;

  void addRead(ReadRecord r) {
    reads = [...reads, r];
    if (reads.length > maxReads) reads = reads.sublist(reads.length - maxReads);
  }

  void loadJson(Map<String, dynamic> map) {
    questsEnabled = map['questsEnabled'] as bool? ?? true;
    lastGameId = map['lastGameId'] as String?;
    final raw = map['reads'];
    reads = raw is List ? [for (final r in raw) ?ReadRecord.tryParse(r)] : [];
  }

  Map<String, dynamic> toJson() => {
    'questsEnabled': questsEnabled,
    if (lastGameId != null) 'lastGameId': lastGameId,
    'reads': [for (final r in reads) r.toJson()],
  };

  Future<void> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final map = jsonDecode(await file.readAsString());
      if (map is Map<String, dynamic>) loadJson(map);
    } catch (_) {
      // Corrupt store — keep defaults.
    }
  }

  Future<void> save() async {
    final file = await _file();
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(toJson()),
    );
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chessdex', _fileName));
  }
}
