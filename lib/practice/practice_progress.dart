import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/practice/practice_opponents.dart';

/// Which practice opponents the player has beaten, saved on this device.
/// Tiers unlock in order: [PracticeTier.winsToAdvance] different wins in a
/// tier opens the next one.
class PracticeProgress extends ChangeNotifier {
  PracticeProgress();

  static final PracticeProgress instance = PracticeProgress();

  static const _fileName = 'practice.json';

  final Set<PracticeOpponent> _beaten = {};
  bool _persist = false;

  Set<PracticeOpponent> get beaten => Set.unmodifiable(_beaten);

  bool hasBeaten(PracticeOpponent o) => _beaten.contains(o);

  int winsIn(PracticeTier t) => _beaten.where((o) => o.tier == t).length;

  bool unlocked(PracticeTier t) {
    final prev = t.previous;
    return prev == null ||
        (unlocked(prev) && winsIn(prev) >= PracticeTier.winsToAdvance);
  }

  /// The strongest tier the player can pick from.
  PracticeTier get highest => PracticeTier.values.lastWhere((t) => unlocked(t));

  /// Records a win. Returns the tier it unlocked, if any.
  PracticeTier? recordWin(PracticeOpponent o) {
    final before = highest;
    if (!_beaten.add(o)) return null;
    notifyListeners();
    _save();
    final after = highest;
    return after != before ? after : null;
  }

  /// Waiting lines each opponent has said so far, across games: their next
  /// one picks up the rotation where the last game left it.
  final Map<PracticeOpponent, int> _waits = {};

  int waitsSaid(PracticeOpponent o) => _waits[o] ?? 0;

  void saidWait(PracticeOpponent o) {
    _waits[o] = waitsSaid(o) + 1;
    _save();
  }

  @visibleForTesting
  void reset([Iterable<PracticeOpponent> beaten = const []]) {
    _beaten
      ..clear()
      ..addAll(beaten);
    _waits.clear();
    notifyListeners();
  }

  /// Reads the file and starts persisting changes. Safe to skip (tests).
  Future<void> load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        for (final name in (m['beaten'] as List? ?? const [])) {
          if (PracticeOpponent.byName(name as String?) case final o?) {
            _beaten.add(o);
          }
        }
        final waits = m['waits'];
        if (waits is Map) {
          for (final e in waits.entries) {
            final o = PracticeOpponent.byName(e.key as String?);
            if (o != null && e.value is int) _waits[o] = e.value as int;
          }
        }
      }
      _persist = true;
      notifyListeners();
    } catch (e) {
      debugPrint('practice progress load failed: $e');
    }
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'beaten': [for (final o in _beaten) o.name],
          'waits': {for (final e in _waits.entries) e.key.name: e.value},
        }),
      );
    } catch (e) {
      debugPrint('practice progress save failed: $e');
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chessdex', _fileName));
  }
}
