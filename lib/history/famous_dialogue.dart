import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/history/game_record.dart';

/// Pre-written lines for watching each famous game with each coach, shipped
/// in [asset] (see `test/manual/famous_dialogue_gen_test.dart`).
class FamousDialogue {
  FamousDialogue._();
  static final instance = FamousDialogue._();

  static const asset = 'assets/famous/dialogue.json';

  /// game id → coach name → lines.
  Map<String, Map<String, List<SpokenLine>>> _data = const {};
  Future<void>? _loading;

  bool get loaded => _data.isNotEmpty;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      _data = parse(await rootBundle.loadString(asset));
    } catch (_) {
      _data = const {};
    }
  }

  static Map<String, Map<String, List<SpokenLine>>> parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final g in json.entries)
        g.key: {
          for (final c in (g.value as Map<String, dynamic>).entries)
            c.key: [for (final l in c.value as List) ?SpokenLine.fromJson(l)],
        },
    };
  }

  List<SpokenLine> lines(String gameId, CoachId coach) =>
      _data[gameId]?[coach.name] ?? const [];

  /// Coaches with lines for [gameId], in cast order.
  List<CoachId> coachesFor(String gameId) => [
    for (final c in CoachId.values)
      if (_data[gameId]?[c.name]?.isNotEmpty ?? false) c,
  ];
}
