import 'dart:math' as math;

/// Winning chances (0–100) for a side whose evaluation is [cp] centipawns.
/// Lichess's published curve: a pawn decides a lot when the game is level
/// and very little once it is already won or lost.
double winPercent(int cp) {
  final c = cp.clamp(-1000, 1000);
  return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1);
}

/// Accuracy (0–100) of a move that took winning chances from [before] to
/// [after], both from the mover's side. [before] assumes the best move, so a
/// perfect move scores 100 and anything else less.
double moveAccuracy(double before, double after) {
  final loss = math.max(0.0, before - after);
  final acc = 103.1668 * math.exp(-0.04354 * loss) - 3.1669;
  return acc.clamp(0.0, 100.0);
}

/// A running accuracy that starts at a middling 75 and floats with play.
///
/// Two parts: recent form (a moving average that recovers within a few good
/// moves) and the whole game (a harmonic mean, which a single big blunder
/// drags down for good). Both start as if a couple of 75s had been played.
class AccuracyTracker {
  static const double start = 75;
  static const double _formWeight = 0.3;
  static const double _priorMoves = 2;

  /// Harmonic-mean floor: one move can sink the game score, not zero it.
  static const double _floor = 5;

  double form = start;
  double _inverseSum = _priorMoves / start;
  double _count = _priorMoves;
  int moves = 0;

  /// Winning chances given up in total, and moves that gave up next to
  /// none (under [cleanLoss]).
  double _lossSum = 0;
  int _clean = 0;
  static const double cleanLoss = 2;

  /// [loss] overrides the winning chances counted as given up (by default
  /// read back from [accuracy]) for [bleed] and [waste] only.
  void add(double accuracy, {double? loss}) {
    form += _formWeight * (accuracy - form);
    _inverseSum += 1 / math.max(accuracy, _floor);
    _count++;
    moves++;
    loss ??= lossFor(accuracy);
    _lossSum += loss;
    if (loss < cleanLoss) _clean++;
  }

  /// Whole-game accuracy so far.
  double get game => _count / _inverseSum;

  /// Average winning chances given up per move.
  double get bleed => moves == 0 ? 0 : _lossSum / moves;

  /// [bleed] weighted by the share of moves that gave something up. Random
  /// moves score 5 to 40; club players who lose badly mostly stay under 4.
  double get waste => moves == 0 ? 0 : bleed * (1 - _clean / moves);

  /// The game was lost (or is lost on the board): however clean the rest
  /// was, the letter stays at [lossCap] or below (a C), since the moves
  /// that lost it decided it.
  bool lost = false;

  /// Highest score a lost game shows (the top of the C band).
  static const double lossCap = 69;

  /// Highest score for play no better than random moves (an F).
  static const double randomCap = 39;

  /// Play indistinguishable from random moves, measured on simulated games
  /// (random moves against Stockfish at 1320 to 2400, club-strength losses
  /// as the control). A lost game: chances bled away on most moves, or a
  /// collapse within ten scored moves. Otherwise only waste far
  /// past any real game counts, so one early blunder never reads as F.
  bool get erratic {
    if (lost) {
      return waste >= 4.5 || (moves <= 10 && bleed >= 6);
    }
    return moves >= 10 && waste >= 10;
  }

  /// What the letter shows.
  double get score {
    final s = 0.6 * form + 0.4 * game;
    if (erratic) return math.min(s, randomCap);
    return lost ? math.min(s, lossCap) : s;
  }
}

/// Winning chances given up by a move that scored [accuracy] (the inverse
/// of [moveAccuracy]).
double lossFor(double accuracy) =>
    math.max(0.0, -math.log((accuracy + 3.1669) / 103.1668) / 0.04354);
