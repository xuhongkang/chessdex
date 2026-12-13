import 'package:chessdex/engine/practice_difficulty.dart';

/// Local chess engine used by practice mode.
abstract class ChessEngine {
  Future<void> start();

  /// Apply a practice difficulty (UCI Elo and/or Skill Level). [elo]
  /// overrides the difficulty's own rating where the engine supports it.
  Future<void> setDifficulty(PracticeDifficulty difficulty, {int? elo});

  /// Returns a UCI move like `e7e5` or `e7e8q`. [moveTime] overrides the
  /// difficulty's own search time for time-limited searches.
  Future<String> bestMove({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    Duration? moveTime,
  });

  /// Abort any in-flight search and unblock the engine queue.
  /// Safe to call when idle.
  Future<void> cancelSearch() async {}

  Future<void> dispose();
}
