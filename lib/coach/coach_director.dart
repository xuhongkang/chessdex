import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';

class CoachLine {
  const CoachLine(
    this.cue,
    this.text,
    this.ply, {
    this.squares = const {},
    this.hint = false,
    this.ai = false,
  });
  final CoachCue cue;
  final String text;
  final int ply;

  /// Squares the line talks about (shown on the board on hover).
  final Set<String> squares;

  /// Asked for with the light-bulb button.
  final bool hint;

  /// Written by the LLM rather than picked from the coach's lines.
  final bool ai;
}

/// What the director reads after each refresh.
class CoachSnapshot {
  const CoachSnapshot({
    required this.plies,
    required this.playerWhite,
    required this.insights,
    this.grade,
    this.tasksJustDone = 0,
    this.objectiveTasks = const {},
    this.castled = false,
    this.result,
  });

  final int plies;
  final bool playerWhite;
  final Map<int, MoveInsight> insights;
  final PositionGrade? grade;

  /// Objective tasks completed on this refresh.
  final int tasksJustDone;

  /// Tasks completed this game, per objective.
  final Map<Objective, int> objectiveTasks;
  final bool castled;
  final String? result;
}

/// Running tallies for the player's side.
class CoachStats {
  int myMoves = 0;
  int bookMoves = 0;
  bool leftBook = false;
  int? castledAt;
  int great = 0;
  int blunders = 0;
  int mistakes = 0;
  int tasks = 0;
  final Set<TacticKind> tactics = {};
}

/// A backseat character. Reacts to the game in character, but rarely: at
/// most [budget] lines a game, spaced out, never the same line twice.
///
/// The [briefer] reads the position into checked talking points. With a
/// [dialogue] writer (an LLM key), up to [aiBudget] lines are written around
/// those points, at least [aiGap] plies apart. The player can ask for
/// [hintBudget] thoughts a game; without a key the coach states the point
/// plainly.
class CoachDirector extends ChangeNotifier {
  CoachDirector({math.Random? random, this.dialogue, this.briefer})
    : _rng = random ?? math.Random();

  static const budget = 12;
  static const aiBudget = 6;
  static const aiGap = 10;
  static const hintBudget = 3;

  CoachDialogue? dialogue;

  /// Reads the position for a moment ([CoachCue]) into talking points.
  Future<CoachBrief?> Function(CoachCue cue)? briefer;

  /// The game's takeaway, once it is over (shown on the results screen).
  CoachPoint? review;

  final math.Random _rng;

  CoachId? coach;
  CoachLine? current;
  final List<CoachLine> history = [];

  /// Tasks done per objective, as of the latest snapshot.
  Map<Objective, int> objectiveTasks = const {};
  CoachStats stats = CoachStats();

  /// Hidden for this game by the player.
  bool hidden = false;

  int _seenPly = 0;
  int _lastPly = -99;
  bool _ended = false;
  bool _aheadArmed = true;
  bool _behindArmed = true;
  final Map<CoachCue, int> _uses = {};
  final Set<String> _spoken = {};

  int aiUsed = 0;
  int hintsUsed = 0;

  /// Waiting on the board read or the dialogue writer.
  bool thinking = false;
  int _generation = 0;
  int _lastAiPly = -99;
  int _plies = 0;

  bool get active => coach != null && !hidden;
  int get linesLeft => budget - history.length;
  int get hintsLeft => hintBudget - hintsUsed;
  bool get canHint => coach != null && hintsLeft > 0 && !thinking && !_ended;

  void begin(CoachId? who) {
    coach = who;
    current = null;
    history.clear();
    stats = CoachStats();
    objectiveTasks = const {};
    hidden = false;
    _seenPly = 0;
    _lastPly = -99;
    _ended = false;
    _aheadArmed = true;
    _behindArmed = true;
    _uses.clear();
    _spoken.clear();
    aiUsed = 0;
    hintsUsed = 0;
    thinking = false;
    _generation++;
    _lastAiPly = -99;
    _plies = 0;
    review = null;
    if (who != null) _say(CoachCue.start, 0, force: true);
    notifyListeners();
  }

  void hide() {
    hidden = true;
    notifyListeners();
  }

  void observe(CoachSnapshot s) {
    if (coach == null || _ended) return;
    _plies = s.plies;
    final cues = <(CoachCue, String?)>[];

    for (var i = _seenPly; i < s.plies; i++) {
      final ins = s.insights[i];
      if (ins == null) continue;
      final mine = ins.byWhite == s.playerWhite;
      final grade = ins.grade;
      if (!mine) {
        if (grade == MoveGrade.blunder) cues.add((CoachCue.theirBlunder, null));
        continue;
      }
      stats.myMoves++;
      if (grade == MoveGrade.book) {
        stats.bookMoves++;
        if (stats.bookMoves == 4) cues.add((CoachCue.book, null));
      } else if (!stats.leftBook && stats.bookMoves > 0) {
        stats.leftBook = true;
        cues.add((CoachCue.leftBook, null));
      } else {
        stats.leftBook = true;
      }
      switch (grade) {
        case MoveGrade.brilliant:
          stats.great++;
          cues.add((CoachCue.brilliant, null));
        case MoveGrade.great:
          stats.great++;
          cues.add((CoachCue.great, null));
        case MoveGrade.blunder:
          stats.blunders++;
          cues.add((CoachCue.blunder, null));
        case MoveGrade.mistake:
          stats.mistakes++;
          cues.add((CoachCue.mistake, null));
        default:
          break;
      }
      for (final t in ins.tactics) {
        stats.tactics.add(t.kind);
      }
      if (ins.tactics.isNotEmpty) {
        cues.add((CoachCue.tactic, ins.tactics.first.kind.label));
      }
    }
    if (s.plies > _seenPly) _seenPly = s.plies;

    if (s.castled && stats.castledAt == null) {
      stats.castledAt = stats.myMoves;
      cues.add((CoachCue.castled, null));
    }
    if (s.tasksJustDone > 0) {
      stats.tasks += s.tasksJustDone;
      cues.add((CoachCue.objective, null));
    }

    final g = s.grade;
    if (g != null) {
      final winning = g.winning;
      final losing = g.losing;
      if (winning && _aheadArmed && stats.myMoves > 3) {
        _aheadArmed = false;
        cues.add((CoachCue.ahead, null));
      }
      if (losing && _behindArmed && stats.myMoves > 3) {
        _behindArmed = false;
        cues.add((CoachCue.behind, null));
      }
      if (g.index >= PositionGrade.b.index) _aheadArmed = true;
      if (g.index <= PositionGrade.b.index) _behindArmed = true;
    }

    objectiveTasks = s.objectiveTasks;

    final result = s.result;
    if (result != null) {
      _ended = true;
      _loadReview();
      final cue = switch (classifyResult(result, playerWhite: s.playerWhite)) {
        FeedbackIntent.gameWin => CoachCue.win,
        FeedbackIntent.gameLose => CoachCue.loss,
        _ => CoachCue.draw,
      };
      _say(cue, s.plies, force: true);
      notifyListeners();
      return;
    }

    if (cues.isEmpty && s.plies - _lastPly >= 16 && s.plies > 6) {
      cues.add((CoachCue.idle, null));
    }
    cues.sort((a, b) => _priority(b.$1).compareTo(_priority(a.$1)));
    for (final (cue, fill) in cues) {
      if (_say(cue, s.plies, fill: fill)) break;
    }
    notifyListeners();
  }

  static int _priority(CoachCue c) => switch (c) {
    CoachCue.brilliant => 9,
    CoachCue.blunder => 8,
    CoachCue.theirBlunder || CoachCue.tactic => 6,
    CoachCue.great => 5,
    CoachCue.mistake || CoachCue.ahead || CoachCue.behind => 4,
    CoachCue.castled || CoachCue.leftBook => 3,
    CoachCue.objective || CoachCue.book => 2,
    _ => 1,
  };

  static int _maxUses(CoachCue c) => switch (c) {
    CoachCue.idle || CoachCue.great || CoachCue.blunder => 2,
    CoachCue.tactic || CoachCue.objective => 2,
    CoachCue.brilliant || CoachCue.ahead || CoachCue.behind => 2,
    _ => 1,
  };

  /// The light bulb: one thought about the position, never a move.
  Future<void> hint() async {
    final who = coach;
    if (who == null || !canHint) return;
    hintsUsed++;
    final gen = _generation;
    final ply = _plies;
    thinking = true;
    notifyListeners();
    final brief = await _brief(CoachCue.idle);
    if (gen != _generation) return;
    final point = _pick(brief);
    String? text;
    final d = dialogue;
    if (d != null && d.available && brief != null && point != null) {
      text = await _ask(
        d,
        who,
        brief,
        point,
        'The player asked what you see in the position.',
        hint: true,
      );
      if (gen != _generation) return;
    }
    thinking = false;
    _push(
      CoachLine(
        CoachCue.idle,
        text ??
            point?.text ??
            tr('Look at every piece of yours. Which is idle?'),
        ply,
        hint: true,
        ai: text != null,
        squares: point?.squares ?? const {},
      ),
    );
  }

  Future<CoachBrief?> _brief(CoachCue cue) async {
    final b = briefer;
    if (b == null) return null;
    try {
      return await b(cue);
    } catch (e) {
      debugPrint('Coach brief failed: $e');
      return null;
    }
  }

  /// The best talking point the coach hasn't used yet.
  CoachPoint? _pick(CoachBrief? brief) {
    for (final p in brief?.points ?? const <CoachPoint>[]) {
      if (p.kind == 'general' || _spoken.add(p.text)) return p;
    }
    return null;
  }

  void _loadReview() {
    final gen = _generation;
    _brief(CoachCue.win).then((b) {
      if (gen != _generation) return;
      review = b?.points.where((p) => p.kind == 'review').firstOrNull;
      notifyListeners();
    });
  }

  Future<String?> _ask(
    CoachDialogue d,
    CoachId who,
    CoachBrief brief,
    CoachPoint point,
    String moment, {
    bool hint = false,
  }) async {
    final gen = _generation;
    if (!hint) aiUsed++;
    thinking = true;
    notifyListeners();
    String? text;
    try {
      text = await d.say(who, brief, point, moment);
    } catch (_) {
      text = null;
    }
    if (gen != _generation) return null;
    thinking = false;
    notifyListeners();
    return text;
  }

  void _push(CoachLine line) {
    history.add(line);
    current = line;
    notifyListeners();
  }

  static String? _moment(CoachCue cue, String? fill) => switch (cue) {
    CoachCue.leftBook => 'The game just left known opening theory.',
    CoachCue.tactic => 'A ${fill?.toLowerCase() ?? 'tactic'} just happened.',
    CoachCue.ahead => 'The player has pulled clearly ahead.',
    CoachCue.behind => 'The player has fallen clearly behind.',
    CoachCue.idle => 'A quiet stretch. Comment on the position as it stands.',
    CoachCue.blunder => 'The player just made a serious mistake.',
    CoachCue.mistake => 'The player just made an inaccurate move.',
    CoachCue.theirBlunder => 'The opponent just slipped.',
    CoachCue.win =>
      'The game is over and the player won. Give them the one takeaway.',
    CoachCue.loss =>
      'The game is over and the player lost. Give them the one takeaway, '
          'kindly.',
    CoachCue.draw => 'The game ended in a draw. Give them the one takeaway.',
    _ => null,
  };

  /// Whether this moment is worth one of the few written lines.
  bool _wantsDialogue(CoachCue cue, int ply, {required bool force}) {
    final d = dialogue;
    if (d == null || !d.available || briefer == null || thinking) {
      return false;
    }
    if (aiUsed >= aiBudget || _moment(cue, null) == null) return false;
    final ending =
        cue == CoachCue.win || cue == CoachCue.loss || cue == CoachCue.draw;
    if (!ending && aiUsed >= aiBudget - 1) return false;
    return force || ply - _lastAiPly >= aiGap;
  }

  /// The coach "thinks" while the board is read and the line is written;
  /// its own line is used if that fails.
  Future<void> _write(
    CoachCue cue,
    int ply,
    String? fill,
    CoachLine fallback,
  ) async {
    final who = coach!;
    final gen = _generation;
    _lastAiPly = ply;
    thinking = true;
    notifyListeners();
    final brief = await _brief(cue);
    if (gen != _generation) return;
    final point = _pick(brief);
    String? text;
    if (brief != null && point != null) {
      text = await _ask(dialogue!, who, brief, point, _moment(cue, fill)!);
      if (gen != _generation) return;
    } else {
      aiUsed++;
    }
    thinking = false;
    _push(
      text == null
          ? fallback
          : CoachLine(cue, text, ply, ai: true, squares: point!.squares),
    );
  }

  /// One slot is kept back for the end-of-game line.
  bool _say(CoachCue cue, int ply, {String? fill, bool force = false}) {
    final who = coach;
    if (who == null) return false;
    if (force && thinking) {
      _generation++;
      thinking = false;
    }
    if (!force) {
      if (thinking) return false;
      if (history.length >= budget - 1) return false;
      final gap = _priority(cue) >= 6 ? 2 : 5;
      if (ply - _lastPly < gap) return false;
      if ((_uses[cue] ?? 0) >= _maxUses(cue)) return false;
    }
    final pool = who.lines(cue).where((l) => !_spoken.contains(l)).toList();
    if (pool.isEmpty) return false;
    final raw = pool[_rng.nextInt(pool.length)];
    _spoken.add(raw);
    final text = raw.replaceAll(
      '{tactic}',
      fill?.toLowerCase() ?? tr('tactic'),
    );
    final line = CoachLine(cue, text, ply);
    _lastPly = ply;
    _uses[cue] = (_uses[cue] ?? 0) + 1;
    if (_wantsDialogue(cue, ply, force: force)) {
      unawaited(_write(cue, ply, fill, line));
    } else {
      history.add(line);
      current = line;
    }
    return true;
  }
}
