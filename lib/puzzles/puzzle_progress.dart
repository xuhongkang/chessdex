import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A puzzle rating with its uncertainty (Glicko-1, one game at a time).
typedef PuzzleRating = ({double rating, double deviation});

/// Glicko-1 after one puzzle. Puzzles count as well-known opponents
/// (deviation [puzzleDeviation]); the player's deviation never drops below
/// [minDeviation] so the rating keeps moving.
PuzzleRating glicko(PuzzleRating me, int puzzle, {required bool solved}) {
  const puzzleDeviation = 75.0;
  const minDeviation = 60.0;
  const q = math.ln10 / 400;
  final g =
      1 /
      math.sqrt(
        1 + 3 * q * q * puzzleDeviation * puzzleDeviation / (math.pi * math.pi),
      );
  final e = 1 / (1 + math.pow(10, -g * (me.rating - puzzle) / 400));
  final d2 = 1 / (q * q * g * g * e * (1 - e));
  final inv = 1 / (me.deviation * me.deviation) + 1 / d2;
  final rating = me.rating + q / inv * g * ((solved ? 1 : 0) - e);
  final deviation = math.max(minDeviation, math.sqrt(1 / inv));
  return (rating: rating, deviation: deviation);
}

/// Puzzle rating, streaks and theme counts, saved on this device.
class PuzzleProgress extends ChangeNotifier {
  PuzzleProgress();

  static final PuzzleProgress instance = PuzzleProgress();

  static const _fileName = 'puzzles.json';
  static const start = (rating: 1200.0, deviation: 250.0);

  /// Theme stars at these solve counts.
  static const stars = [5, 15, 40];

  /// Recently seen ids kept so puzzles don't repeat soon.
  static const _seenCap = 2500;

  PuzzleRating _rating = start;
  int streak = 0;
  int bestStreak = 0;
  int solved = 0;
  int attempted = 0;
  final Map<String, int> _themes = {};
  final List<String> _seen = [];
  final Map<String, int> _days = {};
  bool _persist = false;

  int get rating => _rating.rating.round();

  /// Still settling: the first dozen or so puzzles.
  bool get provisional => _rating.deviation > 110;

  Set<String> get seen => _seen.toSet();

  int solvedIn(String theme) => _themes[theme] ?? 0;

  /// 0 to 3 stars for [theme].
  int starsIn(String theme) => stars.where((s) => solvedIn(theme) >= s).length;

  /// Puzzles solved on [day] (local date).
  int solvedOn(DateTime day) => _days[_day(day)] ?? 0;

  /// Days in a row, ending today or yesterday, with at least one solve.
  int get dayStreak {
    var day = DateTime.now();
    if (solvedOn(day) == 0) day = day.subtract(const Duration(days: 1));
    var n = 0;
    while (solvedOn(day) > 0) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Records a finished puzzle. Only [rated] attempts move the rating (no
  /// hints, first try). Returns the rating change.
  int record({
    required String id,
    required int puzzleRating,
    required Set<String> themes,
    required bool solved,
    required bool rated,
    DateTime? now,
  }) {
    final before = rating;
    attempted++;
    if (rated) _rating = glicko(_rating, puzzleRating, solved: solved);
    if (solved) {
      this.solved++;
      streak++;
      bestStreak = math.max(bestStreak, streak);
      for (final t in themes) {
        _themes[t] = solvedIn(t) + 1;
      }
      final day = _day(now ?? DateTime.now());
      _days[day] = (_days[day] ?? 0) + 1;
    } else {
      streak = 0;
    }
    _seen.remove(id);
    _seen.add(id);
    if (_seen.length > _seenCap) _seen.removeRange(0, _seen.length - _seenCap);
    notifyListeners();
    _save();
    return rating - before;
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @visibleForTesting
  void reset() {
    _rating = start;
    streak = bestStreak = solved = attempted = 0;
    _themes.clear();
    _seen.clear();
    _days.clear();
    notifyListeners();
  }

  /// Reads the file and starts persisting changes. Safe to skip (tests).
  Future<void> load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _rating = (
          rating: (m['rating'] as num?)?.toDouble() ?? start.rating,
          deviation: (m['deviation'] as num?)?.toDouble() ?? start.deviation,
        );
        streak = m['streak'] as int? ?? 0;
        bestStreak = m['best'] as int? ?? 0;
        solved = m['solved'] as int? ?? 0;
        attempted = m['attempted'] as int? ?? 0;
        for (final e in (m['themes'] as Map? ?? const {}).entries) {
          if (e.value is int) _themes[e.key as String] = e.value as int;
        }
        for (final e in (m['days'] as Map? ?? const {}).entries) {
          if (e.value is int) _days[e.key as String] = e.value as int;
        }
        _seen.addAll((m['seen'] as List? ?? const []).whereType<String>());
      }
      _persist = true;
      notifyListeners();
    } catch (e) {
      debugPrint('puzzle progress load failed: $e');
    }
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'rating': _rating.rating,
          'deviation': _rating.deviation,
          'streak': streak,
          'best': bestStreak,
          'solved': solved,
          'attempted': attempted,
          'themes': _themes,
          'days': _days,
          'seen': _seen,
        }),
      );
    } catch (e) {
      debugPrint('puzzle progress save failed: $e');
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chessdex', _fileName));
  }
}
