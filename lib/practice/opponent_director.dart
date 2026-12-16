import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:chessdex/coach/agnes_client.dart';
import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';

class OpponentLine {
  const OpponentLine(this.cue, this.text, this.ply, {this.ai = false});
  final CoachCue cue;
  final String text;
  final int ply;
  final bool ai;
}

/// Writes an opponent's line for a moment. Never sees the position, so it
/// can't give hints.
abstract class OpponentDialogue {
  bool get available;
  Future<String?> say(PracticeOpponent who, String moment, String example);
}

/// The practice opponent's voice across the board. Same pace as a coach
/// ([CoachDirector.budget] lines a game, spaced out, never repeated), but it
/// only ever reacts: no talking points, no squares, no advice.
class OpponentDirector extends ChangeNotifier {
  OpponentDirector({math.Random? random, this.dialogue})
    : _rng = random ?? math.Random();

  static const budget = CoachDirector.budget;
  static const aiBudget = 4;
  static const aiGap = CoachDirector.aiGap;

  OpponentDialogue? dialogue;
  final math.Random _rng;

  PracticeOpponent? opponent;
  OpponentLine? _said;

  /// What shows across the board: a waiting line while they think, else
  /// their latest line.
  OpponentLine? get current => waiting ?? _said;

  /// A line said while they think over their move. Gone once they move,
  /// and never kept in [history] (so never in the saved game).
  OpponentLine? waiting;

  final List<OpponentLine> history = [];

  int _seenPly = 0;
  int _lastPly = -99;
  int _lastAiPly = -99;
  int aiUsed = 0;
  int _myMoves = 0;
  bool _ended = false;
  bool _aheadArmed = true;
  bool _behindArmed = true;
  bool _castled = false;
  int _generation = 0;
  final Map<CoachCue, int> _uses = {};
  final Set<String> _spoken = {};

  bool get active => opponent != null;

  void begin(PracticeOpponent? who) {
    opponent = who;
    _said = null;
    waiting = null;
    _waits = 0;
    history.clear();
    _seenPly = 0;
    _lastPly = -99;
    _lastAiPly = -99;
    aiUsed = 0;
    _myMoves = 0;
    _ended = false;
    _aheadArmed = true;
    _behindArmed = true;
    _castled = false;
    _lastThinkPly = -99;
    _generation++;
    _uses.clear();
    _spoken.clear();
    if (who != null) _say(CoachCue.start, 0, force: true);
    notifyListeners();
  }

  void observe(CoachSnapshot s) {
    if (opponent == null || _ended) return;
    final cues = <CoachCue>[];
    for (var i = _seenPly; i < s.plies; i++) {
      final ins = s.insights[i];
      if (ins == null) continue;
      final yours = ins.byWhite == s.playerWhite;
      if (!yours) {
        if (ins.grade == MoveGrade.blunder) cues.add(CoachCue.theirBlunder);
        continue;
      }
      _myMoves++;
      switch (ins.grade) {
        case MoveGrade.brilliant:
          cues.add(CoachCue.brilliant);
        case MoveGrade.great:
          cues.add(CoachCue.great);
        case MoveGrade.blunder:
          cues.add(CoachCue.blunder);
        case MoveGrade.mistake:
          cues.add(CoachCue.mistake);
        default:
          break;
      }
      if (ins.tactics.isNotEmpty) cues.add(CoachCue.tactic);
    }
    if (s.plies > _seenPly) _seenPly = s.plies;
    if (s.castled && !_castled) {
      _castled = true;
      cues.add(CoachCue.castled);
    }

    final g = s.grade;
    if (g != null) {
      final winning = g.winning;
      final losing = g.losing;
      if (winning && _aheadArmed && _myMoves > 3) {
        _aheadArmed = false;
        cues.add(CoachCue.ahead);
      }
      if (losing && _behindArmed && _myMoves > 3) {
        _behindArmed = false;
        cues.add(CoachCue.behind);
      }
      if (g.index >= PositionGrade.b.index) _aheadArmed = true;
      if (g.index <= PositionGrade.b.index) _behindArmed = true;
    }

    if (s.result case final result?) {
      _ended = true;
      final cue = switch (classifyResult(result, playerWhite: s.playerWhite)) {
        FeedbackIntent.gameWin => CoachCue.win,
        FeedbackIntent.gameLose => CoachCue.loss,
        _ => CoachCue.draw,
      };
      _say(cue, s.plies, force: true);
      notifyListeners();
      return;
    }

    if (cues.isEmpty && s.plies - _lastPly >= 18 && s.plies > 8) {
      cues.add(CoachCue.idle);
    }
    cues.sort((a, b) => _priority(b).compareTo(_priority(a)));
    for (final cue in cues) {
      if (_say(cue, s.plies)) break;
    }
    notifyListeners();
  }

  /// Waiting lines a game, at most; plies between two; and the chance a
  /// long think gets one at all. About two a game, and most long thinks
  /// pass in silence.
  static const maxWaits = 3;
  static const waitGap = 12;
  static const waitChance = 0.4;

  int _waits = 0;

  /// They've been thinking a while on their own move: sometimes they say
  /// so. Lines rotate across games ([PracticeProgress.waitsSaid]), so the
  /// same one doesn't come back until the rest have been said.
  void thinking(int ply) {
    final who = opponent;
    if (who == null || _ended || waiting != null) return;
    if (_waits >= maxWaits || ply < 6 || ply - _lastThinkPly < waitGap) return;
    if (_rng.nextDouble() >= waitChance) return;
    final pool = waitingLines(who);
    if (pool.isEmpty) return;
    final progress = PracticeProgress.instance;
    final text = pool[progress.waitsSaid(who) % pool.length];
    progress.saidWait(who);
    _waits++;
    _lastThinkPly = ply;
    waiting = OpponentLine(CoachCue.thinking, text, ply);
    notifyListeners();
  }

  /// They moved: the waiting line goes, and with it the older line it
  /// covered.
  void doneThinking() {
    if (waiting == null) return;
    waiting = null;
    _said = null;
    notifyListeners();
  }

  int _lastThinkPly = -99;

  /// [who]'s waiting lines in their rotation order (shuffled once, the same
  /// way every time).
  static List<String> waitingLines(PracticeOpponent who) =>
      [...who.lines(CoachCue.thinking)]..shuffle(math.Random(who.index));

  static int _priority(CoachCue c) => switch (c) {
    CoachCue.brilliant || CoachCue.blunder => 8,
    CoachCue.theirBlunder || CoachCue.tactic => 6,
    CoachCue.great => 5,
    CoachCue.mistake || CoachCue.ahead || CoachCue.behind => 4,
    CoachCue.castled => 2,
    _ => 1,
  };

  static int _maxUses(CoachCue c) => switch (c) {
    CoachCue.idle || CoachCue.great || CoachCue.blunder => 2,
    CoachCue.tactic || CoachCue.brilliant => 2,
    CoachCue.ahead || CoachCue.behind => 2,
    _ => 1,
  };

  static String? _moment(CoachCue cue) => switch (cue) {
    CoachCue.start => 'The game is about to start. Greet your opponent.',
    CoachCue.great => 'Your opponent just played a strong move against you.',
    CoachCue.brilliant =>
      'Your opponent just played a brilliant, surprising move against you.',
    CoachCue.blunder => 'Your opponent just made a big mistake.',
    CoachCue.mistake => 'Your opponent just made a small inaccuracy.',
    CoachCue.theirBlunder => 'You just made a big mistake yourself.',
    CoachCue.tactic => 'Your opponent just caught you with a tactic.',
    CoachCue.ahead => 'Your opponent has pulled clearly ahead of you.',
    CoachCue.behind => 'You have pulled clearly ahead of your opponent.',
    CoachCue.idle => 'A quiet moment in the game. Make small talk.',
    CoachCue.win => 'You just lost the game to your opponent.',
    CoachCue.loss => 'You just won the game against your opponent.',
    CoachCue.draw => 'The game just ended in a draw.',
    _ => null,
  };

  bool _wantsDialogue(CoachCue cue, int ply, {required bool force}) {
    final d = dialogue;
    if (d == null || !d.available || _moment(cue) == null) return false;
    if (aiUsed >= aiBudget) return false;
    return force || ply - _lastAiPly >= aiGap;
  }

  bool _say(CoachCue cue, int ply, {bool force = false}) {
    final who = opponent;
    if (who == null) return false;
    if (!force) {
      if (history.length >= budget - 1) return false;
      final gap = _priority(cue) >= 6 ? 2 : 5;
      if (ply - _lastPly < gap) return false;
      if ((_uses[cue] ?? 0) >= _maxUses(cue)) return false;
    }
    final shown = who.lines(cue);
    final english = who.linesEn(cue);
    final pool = [
      for (var i = 0; i < shown.length; i++)
        if (!_spoken.contains(shown[i])) i,
    ];
    if (pool.isEmpty) return false;
    final pick = pool[_rng.nextInt(pool.length)];
    _spoken.add(shown[pick]);
    _lastPly = ply;
    _uses[cue] = (_uses[cue] ?? 0) + 1;
    final line = OpponentLine(cue, shown[pick], ply);
    if (_wantsDialogue(cue, ply, force: force) && cue != CoachCue.start) {
      unawaited(_write(cue, ply, line, english[pick]));
    } else {
      _push(line);
    }
    return true;
  }

  /// [example] is [fallback] in English, for the prompt.
  Future<void> _write(
    CoachCue cue,
    int ply,
    OpponentLine fallback,
    String example,
  ) async {
    final gen = _generation;
    _lastAiPly = ply;
    aiUsed++;
    String? text;
    try {
      text = await dialogue!.say(opponent!, _moment(cue)!, example);
    } catch (_) {
      text = null;
    }
    if (gen != _generation) return;
    _push(text == null ? fallback : OpponentLine(cue, text, ply, ai: true));
  }

  void _push(OpponentLine line) {
    history.add(line);
    _said = line;
    waiting = null;
    notifyListeners();
  }
}

String opponentSystemPrompt(PracticeOpponent who) =>
    'You are ${who.title}, ${who.roleEn.toLowerCase()}, age ${who.age}, '
    'playing a casual chess game AGAINST the person you are talking to. '
    '${who.blurbEn} ${who.backgroundEn}\n'
    'Voice: ${who.voice}\n'
    'Attitude: ${who.attitude.blurb}\n'
    'Rules:\n'
    '- You speak out loud across the board to your opponent ("you"). One '
    'short sentence, under 18 words. Plain text, no emojis.\n'
    '- You are their opponent, never their coach: never give advice, hints, '
    'warnings, or plans. Never mention squares, moves, or where pieces are.\n'
    '- Teasing is fine if it fits your attitude, but keep it playful and '
    'kind underneath; no insults about the person.\n'
    '- Stay in character through personality and attitude. Talk like a '
    'normal person in plain English: no accents, dialect, foreign words or '
    'catchphrases.';

class AgnesOpponentDialogue implements OpponentDialogue {
  AgnesOpponentDialogue({AgnesClient? client, AgnesKeyStore? keys})
    : _client = client ?? AgnesClient(),
      _keys = keys ?? AgnesKeyStore.instance;

  final AgnesClient _client;
  final AgnesKeyStore _keys;

  @override
  bool get available => _keys.hasKey;

  @override
  Future<String?> say(
    PracticeOpponent who,
    String moment,
    String example,
  ) async {
    final key = _keys.key;
    if (key == null || key.isEmpty) return null;
    final raw = await _client.complete(
      apiKey: key,
      system: opponentSystemPrompt(who),
      user:
          'Moment: $moment\nSomething you might say: "$example"\n'
          'Your line (new words, same spirit):',
      temperature: 0.8,
    );
    if (raw == null) return null;
    return guardCoachLine(raw, allowed: const {});
  }
}
