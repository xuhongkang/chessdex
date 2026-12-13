import 'package:chessdex/board/piece_tracker.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/widgets/chess_clock.dart';

/// Turns [GameSession] state changes into game sounds (move, capture,
/// check, results, low time). Read-only: it never touches the session.
class GameFeedbackWatcher {
  GameFeedbackWatcher(this.session, {void Function(FeedbackIntent)? emit})
    : _emit = emit ?? FeedbackSystem.instance.emit {
    _phase = session.phase;
    _moves = session.uciMoves.length;
    _placement = boardPlacement(session.chess);
    _result = session.gameResult;
    session.addListener(_onChange);
    // The game screen (and this watcher) opens after the session is already
    // playing; a fresh game still gets its start sound. White may already
    // have moved by the time the screen is up.
    if (_phase == SessionPhase.playing && _moves <= 1 && _result == null) {
      _emit(FeedbackIntent.gameStart);
    }
  }

  static const int lowTimeSeconds = 10;

  final GameSession session;
  final void Function(FeedbackIntent) _emit;

  late SessionPhase _phase;
  late int _moves;
  late Map<String, String> _placement;
  String? _result;
  bool _lowTimeFired = false;

  void dispose() => session.removeListener(_onChange);

  void _onChange() {
    final phase = session.phase;
    final moves = session.uciMoves.length;
    final started =
        phase == SessionPhase.playing &&
        moves == 0 &&
        (_phase != SessionPhase.playing || _moves > 0);
    if (started) {
      _emit(FeedbackIntent.gameStart);
      _lowTimeFired = false;
    }
    _phase = phase;

    if (moves != _moves) {
      if (moves > _moves) _onMoves(moves - _moves);
      _moves = moves;
      _placement = boardPlacement(session.chess);
    }

    final result = session.gameResult;
    if (result != null && _result == null) {
      _emit(classifyResult(result, playerWhite: session.orientationWhite));
    }
    _result = result;

    _checkLowTime();
  }

  void _onMoves(int added) {
    final uci = session.uciMoves.last;
    if (added > 2 || uci.length < 4) {
      _emit(FeedbackIntent.move);
      return;
    }
    _emit(moveSound(_placement, uci));
    if (session.chess.in_check && !session.chess.in_checkmate) {
      _emit(FeedbackIntent.check);
    }
  }

  void _checkLowTime() {
    if (_lowTimeFired || session.phase != SessionPhase.playing) return;
    final raw = session.orientationWhite
        ? session.whiteClock
        : session.blackClock;
    final secs = clockSeconds(raw);
    if (secs != null && secs < lowTimeSeconds) {
      _lowTimeFired = true;
      _emit(FeedbackIntent.lowTime);
    }
  }
}

/// The sound for [uci] played from a board laid out as [before] (see
/// [boardPlacement]): promote, castle, capture or a plain move. Live play
/// and playback share it.
FeedbackIntent moveSound(Map<String, String> before, String uci) {
  if (uci.length < 4) return FeedbackIntent.move;
  final from = uci.substring(0, 2);
  final to = uci.substring(2, 4);
  final mover = before[from];
  final isPawn = mover?.endsWith('P') ?? false;
  final isKing = mover?.endsWith('K') ?? false;
  final capture = before.containsKey(to) || (isPawn && from[0] != to[0]);
  final castle = isKing && (from.codeUnitAt(0) - to.codeUnitAt(0)).abs() == 2;
  return uci.length > 4
      ? FeedbackIntent.promote
      : castle
      ? FeedbackIntent.castle
      : capture
      ? FeedbackIntent.capture
      : FeedbackIntent.move;
}

/// Maps a site/engine result string to win / lose / draw for the player.
FeedbackIntent classifyResult(String result, {required bool playerWhite}) {
  final r = result.toLowerCase();
  bool has(String s) => r.contains(s);

  if (has('draw') || has('½') || has('stalemate') || has('1/2')) {
    return FeedbackIntent.gameDraw;
  }
  if (has('you resigned') || has('you lost') || has('you lose')) {
    return FeedbackIntent.gameLose;
  }
  if (has('you won') || has('you win')) return FeedbackIntent.gameWin;

  final whiteWon =
      has('white wins') ||
      has('white won') ||
      has('white is victorious') ||
      has('black resigned') ||
      has('1-0');
  final blackWon =
      has('black wins') ||
      has('black won') ||
      has('black is victorious') ||
      has('white resigned') ||
      has('0-1');
  if (whiteWon != blackWon) {
    return whiteWon == playerWhite
        ? FeedbackIntent.gameWin
        : FeedbackIntent.gameLose;
  }
  return FeedbackIntent.notify;
}
