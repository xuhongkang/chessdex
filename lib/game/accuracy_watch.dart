import 'dart:math' as math;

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

  /// The player lost the game (caps the letter; see [AccuracyTracker.lost]).
  /// A position already lost on the board counts the same way.
  bool lost = false;

  /// Below these winning chances (about six pawns down, or a mate on the
  /// way) the game is decided: moves from there neither lift nor sink the
  /// letter, so accurate moves on the way to being mated don't wash out
  /// the blunder that lost it.
  static const decided = 10.0;

  /// Moves behind [_fens], and the board after them (extended, not
  /// replayed, when the game only grows).
  List<String> _moves = const [];
  ch.Chess? _replay;

  /// Call whenever the move list or the player's side changes. The first
  /// [bookPlies] moves are known theory and aren't scored.
  void update(
    List<String> uciMoves, {
    required bool playerWhite,
    required int bookPlies,
  }) {
    final grows =
        _replay != null &&
        uciMoves.length >= _moves.length &&
        _sameStart(_moves, uciMoves);
    final replay = grows ? _replay! : ch.Chess();
    final fens = grows ? [..._fens] : [replay.fen];
    final forced = grows ? {..._forced} : <int>{};
    for (var i = fens.length - 1; i < uciMoves.length; i++) {
      final m = uciMoves[i];
      if (replay.generate_moves().length <= 1) forced.add(i);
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
    _replay = replay;
    _moves = uciMoves.sublist(0, fens.length - 1);
    _fens = fens;
    _forced = forced;
    _playerWhite = playerWhite;
    _bookPlies = bookPlies;
    refresh();
  }

  static bool _sameStart(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Re-scores with the latest evaluations.
  void refresh() {
    final fens = _fens;
    final sign = _playerWhite ? 1 : -1;
    AccuracyTracker? next;
    for (var i = 0; i + 1 < fens.length; i++) {
      if (i.isEven != _playerWhite || _forced.contains(i) || i < _bookPlies) {
        continue;
      }
      final before = _eval(fens[i]);
      final after = _eval(fens[i + 1]);
      if (before == null || after == null) continue;
      final chances = winPercent(before * sign);
      if (chances < decided) continue;
      next ??= AccuracyTracker();
      final accuracy = moveAccuracy(chances, winPercent(after * sign));
      next.add(
        accuracy,
        loss: chances > 100 - decided
            ? math.max(lossFor(accuracy), _levelLoss(before, after, sign))
            : null,
      );
    }
    final now = fens.length > 1 ? _eval(fens.last) : null;
    final behind = now != null && winPercent(now * sign) < decided;
    if (lost || (behind && next != null)) {
      (next ??= AccuracyTracker()).lost = true;
    }
    tracker = next;
  }

  /// In a won game the chances barely move whatever is played, so throwing
  /// pieces away reads as perfect. For telling that apart from real play
  /// (not for accuracy), such a move also costs what it would have in a
  /// level game.
  static double _levelLoss(int before, int after, int sign) {
    final drop = ((before - after) * sign).clamp(0, 1000);
    return 50 - winPercent(-drop);
  }

  /// Null while the current position waits for its first evaluation.
  int? _eval(String fen) {
    final l = live;
    if (l == null || _terminal(fen)) return evaluateFen(fen);
    final e = l.evalOf(fen);
    if (e != null) return e.white;
    return LiveAnalysis.key(fen) == l.current ? null : evaluateFen(fen);
  }

  /// Checkmate, stalemate or dead material: no search to wait for.
  /// Remembered per position; repetitions are left to the search.
  static bool _terminal(String fen) => _ends[fen] ??= () {
    if (_ends.length >= 4096) _ends.remove(_ends.keys.first);
    final g = ch.Chess();
    if (!g.load(fen)) return true;
    return g.generate_moves().isEmpty ||
        g.insufficient_material ||
        g.half_moves >= 100;
  }();

  static final _ends = <String, bool>{};
}
