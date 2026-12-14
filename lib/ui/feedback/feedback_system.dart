import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_settings.dart';

/// Central sensory bus for ChessDex UI.
///
/// Call sites emit [FeedbackIntent]s; this layer owns which chiptune asset
/// plays, how loud, throttling for high-frequency intents, and mute.
/// Sounds go through a small round-robin voice pool so a capture doesn't
/// cut off the check sting that follows it.
///
/// See also `lib/ui/feedback/README.md`.
class FeedbackSystem {
  FeedbackSystem._();
  static final FeedbackSystem instance = FeedbackSystem._();

  static const int _voices = 4;

  final FeedbackSettings settings = FeedbackSettings();
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool _preloaded = false;
  DateTime? _lastSoft;

  /// When set, intents are reported here instead of being played.
  @visibleForTesting
  void Function(FeedbackIntent intent)? debugSink;

  static const _asset = {
    FeedbackIntent.keywordHover: 'sfx/soft_press.wav',
    FeedbackIntent.keywordLeave: null,
    FeedbackIntent.keywordBoardEngage: 'sfx/soft_engage.wav',
    FeedbackIntent.keywordBoardClear: 'sfx/soft_release.wav',
    FeedbackIntent.uiPress: 'sfx/click.wav',
    FeedbackIntent.uiHover: 'sfx/select.wav',
    FeedbackIntent.tick: 'sfx/tick.wav',
    FeedbackIntent.questOpen: 'sfx/whoosh_open.wav',
    FeedbackIntent.questClose: 'sfx/whoosh_close.wav',
    FeedbackIntent.questConfirm: 'sfx/confirm.wav',
    FeedbackIntent.badgeEarn: 'sfx/badge.wav',
    FeedbackIntent.notify: 'sfx/notify.wav',
    FeedbackIntent.move: 'sfx/move.wav',
    FeedbackIntent.movePawn: 'sfx/move_pawn.wav',
    FeedbackIntent.moveKnight: 'sfx/move_knight.wav',
    FeedbackIntent.moveBishop: 'sfx/move_bishop.wav',
    FeedbackIntent.moveRook: 'sfx/move_rook.wav',
    FeedbackIntent.moveQueen: 'sfx/move_queen.wav',
    FeedbackIntent.moveKing: 'sfx/move_king.wav',
    FeedbackIntent.capture: 'sfx/capture.wav',
    FeedbackIntent.captureHeavy: 'sfx/capture_heavy.wav',
    FeedbackIntent.pieceLift: 'sfx/lift.wav',
    FeedbackIntent.check: 'sfx/check.wav',
    FeedbackIntent.castle: 'sfx/castle.wav',
    FeedbackIntent.promote: 'sfx/promote.wav',
    FeedbackIntent.gameStart: 'sfx/game_start.wav',
    FeedbackIntent.gameWin: 'sfx/win.wav',
    FeedbackIntent.gameLose: 'sfx/lose.wav',
    FeedbackIntent.gameDraw: 'sfx/draw.wav',
    FeedbackIntent.lowTime: 'sfx/low_time.wav',
    FeedbackIntent.illegal: 'sfx/illegal.wav',
    FeedbackIntent.tactic: 'sfx/tactic.wav',
    FeedbackIntent.gradeBrilliant: 'sfx/brilliant.wav',
    FeedbackIntent.gradeBlunder: 'sfx/blunder.wav',
    FeedbackIntent.accuracyUp1: 'sfx/grade_up_1.wav',
    FeedbackIntent.accuracyUp2: 'sfx/grade_up_2.wav',
    FeedbackIntent.accuracyUp3: 'sfx/grade_up_3.wav',
    FeedbackIntent.accuracyDown1: 'sfx/grade_down_1.wav',
    FeedbackIntent.accuracyDown2: 'sfx/grade_down_2.wav',
    FeedbackIntent.accuracyDown3: 'sfx/grade_down_3.wav',
    FeedbackIntent.objectiveDone: 'sfx/objective.wav',
    FeedbackIntent.coachSpeak: 'sfx/coach.wav',
  };

  static const _soft = {
    FeedbackIntent.keywordHover,
    FeedbackIntent.pieceLift,
    FeedbackIntent.uiHover,
    FeedbackIntent.tick,
    FeedbackIntent.keywordBoardEngage,
    FeedbackIntent.keywordBoardClear,
  };

  static const _reward = {
    FeedbackIntent.questConfirm,
    FeedbackIntent.badgeEarn,
    FeedbackIntent.notify,
    FeedbackIntent.objectiveDone,
  };

  static const _game = {
    FeedbackIntent.move,
    FeedbackIntent.movePawn,
    FeedbackIntent.moveKnight,
    FeedbackIntent.moveBishop,
    FeedbackIntent.moveRook,
    FeedbackIntent.moveQueen,
    FeedbackIntent.moveKing,
    FeedbackIntent.capture,
    FeedbackIntent.captureHeavy,
    FeedbackIntent.check,
    FeedbackIntent.castle,
    FeedbackIntent.promote,
    FeedbackIntent.gameStart,
    FeedbackIntent.gameWin,
    FeedbackIntent.gameLose,
    FeedbackIntent.gameDraw,
    FeedbackIntent.lowTime,
    FeedbackIntent.illegal,
    FeedbackIntent.tactic,
    FeedbackIntent.gradeBrilliant,
    FeedbackIntent.gradeBlunder,
    FeedbackIntent.accuracyUp1,
    FeedbackIntent.accuracyUp2,
    FeedbackIntent.accuracyUp3,
    FeedbackIntent.accuracyDown1,
    FeedbackIntent.accuracyDown2,
    FeedbackIntent.accuracyDown3,
  };

  FeedbackRate rateFor(FeedbackIntent intent) => switch (intent) {
    FeedbackIntent.keywordHover ||
    FeedbackIntent.uiHover ||
    FeedbackIntent.tick => FeedbackRate.soft,
    FeedbackIntent.questOpen ||
    FeedbackIntent.questClose ||
    FeedbackIntent.questConfirm ||
    FeedbackIntent.badgeEarn ||
    FeedbackIntent.notify => FeedbackRate.once,
    _ => FeedbackRate.free,
  };

  double _gainFor(FeedbackIntent intent) {
    if (_soft.contains(intent)) return settings.softVolume;
    if (_reward.contains(intent)) return settings.rewardVolume;
    if (_game.contains(intent)) return settings.gameVolume;
    return settings.actionVolume;
  }

  /// Warm the asset cache so the first move doesn't stutter.
  Future<void> preload() async {
    if (_preloaded) return;
    _preloaded = true;
    try {
      final paths = _asset.values.whereType<String>().toSet().toList();
      await AudioCache.instance.loadAll(paths);
    } catch (e) {
      debugPrint('FeedbackSystem preload skipped: $e');
    }
  }

  AudioPlayer _voice() {
    if (_pool.length < _voices) {
      final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      _pool.add(p);
      return p;
    }
    final p = _pool[_next];
    _next = (_next + 1) % _voices;
    return p;
  }

  Future<void> emit(FeedbackIntent intent) async {
    if (!settings.audible) return;

    if (rateFor(intent) == FeedbackRate.soft) {
      final now = DateTime.now();
      final last = _lastSoft;
      if (last != null &&
          now.difference(last).inMilliseconds < settings.softThrottleMs) {
        return;
      }
      _lastSoft = now;
    }

    final sink = debugSink;
    if (sink != null) {
      sink(intent);
      return;
    }

    final path = _asset[intent];
    if (path == null) return;

    final volume = (settings.masterVolume * _gainFor(intent)).clamp(0.0, 1.0);
    try {
      await _voice().play(AssetSource(path), volume: volume);
    } catch (e) {
      debugPrint('FeedbackSystem $intent failed: $e');
    }
  }
}
