/// Semantic UI / harness events.
///
/// Call sites emit intents — never raw asset paths. [FeedbackSystem] maps
/// each intent to sound + (optionally) visual policy and volume.
enum FeedbackIntent {
  /// Soft, frequent: keyword / chip hover. Throttled + quiet.
  keywordHover,

  /// Soft leave (usually silent; reserved for future).
  keywordLeave,

  /// Board demo / highlight engaged from a keyword.
  keywordBoardEngage,

  /// Board demo cleared.
  keywordBoardClear,

  /// Generic press (buttons, cards).
  uiPress,

  /// Generic hover on larger interactive surfaces.
  uiHover,

  /// Keyboard focus moving through a menu.
  tick,

  questOpen,
  questClose,
  questConfirm,
  badgeEarn,
  notify,

  // Game events, emitted by GameFeedbackWatcher / the board.
  /// A move with no piece to it (several at once, or a jump in playback).
  move,

  /// A quiet move, by the piece that made it: each lands with its own
  /// weight.
  movePawn,
  moveKnight,
  moveBishop,
  moveRook,
  moveQueen,
  moveKing,
  capture,

  /// Taking a rook or a queen.
  captureHeavy,

  /// A move that gives check (played instead of the move's own sound).
  check,
  castle,
  promote,
  gameStart,
  gameWin,
  gameLose,
  gameDraw,
  lowTime,

  /// A dropped move the rules rejected.
  illegal,

  /// A piece picked up, by drag or tap.
  pieceLift,

  // Move commentary (grades and tactics).
  tactic,
  gradeBrilliant,
  gradeBlunder,

  /// The accuracy letter moved: up or down by one step, two, or three+.
  accuracyUp1,
  accuracyUp2,
  accuracyUp3,
  accuracyDown1,
  accuracyDown2,
  accuracyDown3,

  /// An objective ticked off during play.
  objectiveDone,

  /// The coach says a line.
  coachSpeak,
}

/// How often an intent may fire while the pointer is thrashing.
enum FeedbackRate {
  /// No throttle.
  free,

  /// Keyword hover class — soft cap so sensory load stays low.
  soft,

  /// One-shot transitions (quest open/close).
  once,
}
