import 'package:chess/chess.dart' as ch;

import 'package:chessdex/engine/live_analysis.dart';
import 'package:chessdex/tactics/accuracy.dart';
import 'package:chessdex/tactics/move_insight.dart';

/// The player's running accuracy for the current game.
///
/// Scores the positions just before and after each of the player's moves
/// and feeds the winning chances each move gave up into an
/// [AccuracyTracker]. Evaluations come from the [live] search, which only
/// ever looks at the current position; positions the game rushed past keep
/// the quick static read.
class AccuracyWatch {
  AccuracyWatch({required this.live});

  final LiveAnalysis? live;

  /// Positions 0..n of the game, and plies with only one legal move.
  List<String> _fens = const [];
  Set<int> _forced = const {};

  /// Positions 0..n from the last [update].
  List<String> get fens => _fens;
  bool _playerWhite = true;
  int _bookPlies = 0;

  /// Null until a move of the player's has been scored.
  AccuracyTracker? tracker;

  /// Call whenever the move list or the player's side changes. The first
  /// [bookPlies] moves are known theory and aren't scored.
  void update(
    List<String> uciMoves, {
    required bool playerWhite,
    required int bookPlies,
  }) {
    final replay = ch.Chess();
    final fens = [replay.fen];
    final forced = <int>{};
    for (var i = 0; i < uciMoves.length; i++) {
      final m = uciMoves[i];
      if (replay.moves().length <= 1) forced.add(i);
      if (m.length < 4 ||
          !replay.move({
            'from': m.substring(0, 2),
            'to': m.substring(2, 4),
            if (m.length > 4) 'promotion': m[4],
          })) {
        break;
      }
      fens.add(replay.fen);
    }
    _fens = fens;
    _forced = forced;
    _playerWhite = playerWhite;
    _bookPlies = bookPlies;
    refresh();
  }

  /// Re-scores with the latest evaluations.
  void refresh() {
    final fens = _fens;
    AccuracyTracker? next;
    for (var i = 0; i + 1 < fens.length; i++) {
      if (i.isEven != _playerWhite || _forced.contains(i) || i < _bookPlies) {
        continue;
      }
      final before = _eval(fens[i]);
      final after = _eval(fens[i + 1]);
      if (before == null || after == null) continue;
      final sign = _playerWhite ? 1 : -1;
      next ??= AccuracyTracker();
      next.add(
        moveAccuracy(winPercent(before * sign), winPercent(after * sign)),
      );
    }
    tracker = next;
  }

  /// Null while the current position waits for its first evaluation.
  int? _eval(String fen) {
    final l = live;
    if (l == null || _terminal(fen)) return evaluateFen(fen);
    final e = l.evalOf(fen);
    if (e != null) return e.white;
    return LiveAnalysis.key(fen) == l.current ? null : evaluateFen(fen);
  }

  static bool _terminal(String fen) {
    final g = ch.Chess();
    if (!g.load(fen)) return true;
    return g.game_over;
  }
}
