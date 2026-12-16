import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/objective_marks.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/objectives/check_prompts.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/objectives/position_heuristics.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/tactics/move_insight.dart';

typedef MarkedTask = ({Objective objective, LiveTask task});

/// One lens of an objective: its branch, the player's reads, its memory.
class LensState {
  LensState(this.lens);

  final Lens lens;
  String branch = '';

  /// The branch the player's answers steer to (null: the board's).
  String? steer;

  /// The latest answer to the lens's own question (the king read for
  /// fundamentals, the structure read for maneuvering).
  String? mainRead;
  String? mainAtRead;

  /// The board's read right now, and the ply its answer last changed.
  BoardRead? board;
  int boardSince = 0;

  /// Answered at least once this game.
  bool answered = false;
  final TaskMemory memory = {};

  BranchDef get branchDef => lens.def.branch(branch);
}

/// Live state of one objective in the current game.
class ObjectiveState {
  ObjectiveState(this.objective);

  final Objective objective;

  /// The player's latest quick-check answer (to any prompt), and when.
  String? read;
  int? readPly;

  /// What the board said when the player answered.
  BoardRead? boardAtRead;

  /// A task the player chose to do first.
  String? focus;

  /// The prompt waiting for an answer while [due], and its lens.
  CheckPrompt? prompt;
  Lens? promptLens;

  /// Times each prompt was asked this game (by lens and id), and the last.
  final Map<String, int> asked = {};
  String? lastPrompt;

  /// The last answer beside the board's read, with a tip.
  CheckFeedback? feedback;

  /// [feedback] is still showing in task mode (until dismissed or a move
  /// or two later).
  bool feedbackOpen = false;

  /// When a task last arrived or was completed (higher is more recent).
  int activity = 0;

  /// Ply of the last ask (answered or let lapse).
  int? askedPly;
  int? dueSince;
  int? snoozedUntil;

  /// The quick check is waiting for a click.
  bool due = false;
  String? dueReason;

  bool awake = false;
  String sleep = '';

  /// The lens in front: the last one read, else the stage's first.
  Lens lens = Lens.fundamentals;
  bool _pinned = false;
  Lens? _readLens;
  int _rotation = 0;
  final Map<Lens, LensState> lenses = {};

  LensState lensState(Lens l) => lenses.putIfAbsent(l, () => LensState(l));

  /// Visible tasks (at most [ObjectivesController.maxTasks]).
  List<LiveTask> tasks = const [];

  /// Armed tasks that did not fit on screen.
  int hidden = 0;

  /// Every armed task, open ones first (the lesson shows them all).
  List<LiveTask> armed = const [];

  /// Tasks completed this game.
  int done = 0;

  final Map<String, int> _doneAt = {};
  final Set<String> _seenOpen = {};
  final Set<String> _counted = {};

  String get branch => lensState(lens).branch;
  BranchDef get branchDef => lensState(lens).branchDef;

  /// The board's read of the lens in front.
  BoardRead? get board => lensState(lens).board;

  /// The branch came from the board, not from a read.
  bool get boardBranch =>
      !_pinned && lensState(lens).steer == null && lens != Lens.fundamentals;

  /// Plies since the last answer (null before the first one).
  int? sinceRead(int plies) => readPly == null ? null : plies - readPly!;
}

/// Per-game objectives: the objectives the coach trains, their quick checks,
/// and the tasks each objective's branch arms from the live position.
class ObjectivesController extends ChangeNotifier {
  ObjectivesController({required this.store});

  final ObjectivesStore store;

  /// Tasks shown per objective card.
  static const maxTasks = 3;

  /// The endgame is short on clock and on things to watch, so it shows
  /// fewer tasks and asks fewer quick checks: at most this many tasks a
  /// card, checks half as often, never sooner than [endgameGap] plies after
  /// the last one, and gone after [endgameLapse] plies unanswered.
  static const endgameTasks = 2;
  static const endgameGap = 10;
  static const endgameLapse = 4;

  bool get _endgame => _phase == GamePhase.endgame;

  /// Plies a finished task stays on screen before handing over.
  static const flashPlies = 2;

  /// Plies an unanswered quick check waits before it lapses.
  static const lapsePlies = 8;

  /// Re-asks come no sooner than this after an answer, even if the board
  /// changed.
  static const minGap = 4;

  /// Plies the read feedback stays in task mode if not dismissed.
  static const feedbackPlies = 2;

  int _activityTick = 0;

  String gameId = const Uuid().v4();

  /// The objectives this game trains, in card order (see [objectivesFor]).
  List<Objective> trained = defaultObjectives;

  /// How deep the facts go.
  CoachLevel level = CoachLevel.club;

  Map<Objective, ObjectiveState> states = {};

  bool _playerIsWhite = true;
  PositionHeuristics? heuristics;
  OpeningTrap? activeTrap;

  /// Book plan tags for the deepest book position reached (kept out of book).
  PlanInfo? planInfo;

  /// Plan the player would get by playing a hovered book card.
  ({String san, PlanInfo info})? planPreview;

  /// Material edge for the player once pending captures are resolved
  /// (so a half-finished exchange doesn't read as an imbalance).
  int settledDelta = 0;

  /// Task keys completed on the latest refresh.
  Set<String> completedNow = {};
  GamePhase _phase = GamePhase.opening;
  int _plies = 0;
  int? _lastAnswerPly;
  ch.Chess? _chess;
  List<OpeningTag> openingTags = [];
  OpeningLine? currentLine;

  /// Deepest named book line reached this game (survives leaving book).
  OpeningLine? lastBookLine;

  /// The player's book plan, if the game has touched the book.
  OpeningPlan? get plan => planInfo?.forSide(_playerIsWhite);

  bool get playerIsWhite => _playerIsWhite;
  int get plies => _plies;

  bool get checksEnabled => store.questsEnabled;

  set checksEnabled(bool value) {
    store.questsEnabled = value;
    store.save();
    if (!value) {
      for (final s in states.values) {
        s.due = false;
      }
    }
    _recompute();
    notifyListeners();
  }

  ObjectiveState stateOf(Objective c) =>
      states.putIfAbsent(c, () => ObjectiveState(c));

  /// The objective whose quick check is waiting, if any (one at a time).
  Objective? get dueCheck =>
      trained.where((c) => states[c]?.due == true).firstOrNull;

  /// Every quick check waiting for an answer.
  List<Objective> get dueChecks => [
    for (final c in trained)
      if (states[c]?.due == true) c,
  ];

  /// What task mode shows: quick checks waiting for an answer, then reads
  /// whose feedback is still open.
  List<Objective> get actions => [
    ...dueChecks,
    for (final c in trained)
      if (states[c] case final s? when !s.due && s.feedbackOpen) c,
  ];

  /// Trained objectives, the one whose tasks moved most recently first
  /// (a task arriving or being completed); ties keep the coach's order.
  List<Objective> get ordered {
    final list = [...trained];
    int at(Objective c) => states[c]?.activity ?? 0;
    final index = {for (final (i, c) in trained.indexed) c: i};
    list.sort((a, b) {
      final by = at(b).compareTo(at(a));
      return by != 0 ? by : index[a]! - index[b]!;
    });
    return list;
  }

  /// Squares the awake objectives' unfinished tasks point at, each with the
  /// tasks behind it (card order). Arrows stay out: markers only.
  Map<String, List<MarkedTask>> get boardMarks {
    final marks = <String, List<MarkedTask>>{};
    for (final c in ordered) {
      final s = states[c];
      if (s == null || !s.awake) continue;
      for (final t in s.tasks) {
        if (t.status != TaskStatus.open && t.status != TaskStatus.alert) {
          continue;
        }
        for (final sq in t.squares) {
          (marks[sq] ??= []).add((objective: c, task: t));
        }
      }
    }
    return marks;
  }

  /// [boardMarks] as board markers: one glyph per objective, lines for
  /// tasks that are a file, rank or diagonal.
  MarkLayout get markLayout => layoutMarks([
    for (final MapEntry(key: c, value: s) in [
      for (final c in ordered)
        if (states[c] case final s? when s.awake) MapEntry(c, s),
    ])
      for (final t in s.tasks)
        if (t.status == TaskStatus.open || t.status == TaskStatus.alert)
          (glyph: c.index, squares: t.squares),
  ]);

  /// Task keys behind the marked square under the pointer: their cards and
  /// tiles light up in the objectives panel.
  final markFocus = ValueNotifier<Set<String>>(const {});

  @override
  void dispose() {
    markFocus.dispose();
    super.dispose();
  }

  /// Points [markFocus] at the tasks marking [square] (null clears it).
  void focusSquare(String? square) {
    final keys = square == null
        ? const <String>{}
        : {
            for (final b in boardMarks[square] ?? const <MarkedTask>[])
              b.task.key,
          };
    if (setEquals(keys, markFocus.value)) return;
    markFocus.value = keys;
  }

  /// Closes a read's feedback in task mode.
  void dismissFeedback(Objective c) {
    final s = states[c];
    if (s == null || !s.feedbackOpen) return;
    s.feedbackOpen = false;
    notifyListeners();
  }

  int get tasksDone => states.values.fold(0, (n, s) => n + s.done);

  Map<Objective, int> get doneByObjective => {
    for (final c in trained) c: states[c]?.done ?? 0,
  };

  /// Reads answered this game, and how many the board agreed with.
  ({int made, int agreed}) get readTally {
    var made = 0;
    var agreed = 0;
    for (final s in states.values) {
      if (s.read == null) continue;
      made++;
      if (s.boardAtRead?.agrees(s.read) != false) agreed++;
    }
    return (made: made, agreed: agreed);
  }

  /// The trap applies to the player's side.
  bool get trapThreatens => _trapThreatensPlayer(activeTrap);

  void setPlanPreview(String? san, PlanInfo? info) {
    final next = san == null || info == null ? null : (san: san, info: info);
    if (next?.san == planPreview?.san && next?.info == planPreview?.info) {
      return;
    }
    planPreview = next;
    notifyListeners();
  }

  Future<void> beginGame() async {
    gameId = const Uuid().v4();
    settledDelta = 0;
    states = {for (final c in trained) c: ObjectiveState(c)};
    _activityTick = 0;
    planInfo = null;
    planPreview = null;
    completedNow = {};
    heuristics = null;
    activeTrap = null;
    openingTags = [];
    currentLine = null;
    lastBookLine = null;
    _chess = null;
    _plies = 0;
    _lastAnswerPly = null;
    _lastOpenPly = null;
    _phase = GamePhase.opening;
    store.lastGameId = gameId;
    await store.save();
    notifyListeners();
  }

  void refresh({
    required ch.Chess chess,
    required GamePhase phase,
    required bool playerIsWhite,
    required List<String> uciMoves,
    required OpeningRepository openings,
  }) {
    final h = analyzePosition(chess);
    heuristics = h;
    _playerIsWhite = playerIsWhite;

    currentLine = openings.currentLine(uciMoves);
    lastBookLine = openings.deepestLine(uciMoves) ?? lastBookLine;
    openingTags = openings.tagsFor(uciMoves);
    planInfo = openings.planFor(uciMoves) ?? planInfo;
    planPreview = null;
    activeTrap = openings.trapFor(uciMoves) ?? openings.trapAmongNext(uciMoves);
    _phase = phase;
    _chess = chess;
    _plies = uciMoves.length;
    _uciMoves = List.unmodifiable(uciMoves);
    final gain = pendingCaptureGain(chess.fen);
    final playerToMove = (chess.turn == ch.Color.WHITE) == playerIsWhite;
    settledDelta =
        h.materialDeltaFor(playerIsWhite) + (playerToMove ? gain : -gain);

    _recompute();
    notifyListeners();
  }

  List<String> _uciMoves = const [];

  ObjectiveContext? get context {
    final chess = _chess;
    final h = heuristics;
    if (chess == null || h == null) return null;
    return ObjectiveContext(
      chess: chess,
      h: h,
      playerIsWhite: _playerIsWhite,
      phase: _phase,
      plies: _plies,
      uciMoves: _uciMoves,
      settledDelta: settledDelta,
      level: level,
      trap: trapThreatens ? activeTrap : null,
    );
  }

  void _recompute() {
    final x = context;
    if (x == null) return;
    completedNow = {};
    _activityTick++;
    for (final c in trained) {
      final s = stateOf(c);
      if (s.feedbackOpen &&
          _plies - (s.feedback?.ply ?? _plies) >= feedbackPlies) {
        s.feedbackOpen = false;
      }
      final uses = c.lenses(_phase);
      final live = [
        for (final u in uses)
          if (objectiveAwake(u.lens, x)) u,
      ];
      s.awake = live.isNotEmpty;
      s.sleep = s.awake ? '' : sleepNote(uses.first.lens, x);
      if (!s.awake) {
        s.due = false;
        s.tasks = const [];
        s.armed = const [];
        s.hidden = 0;
        continue;
      }
      final front =
          live.where((u) => u.lens == s._readLens).firstOrNull ?? live.first;
      s
        ..lens = front.lens
        .._pinned = front.pin != null;
      final all = <LiveTask>[];
      final keys = <String>{};
      for (final u in live) {
        final ls = s.lensState(u.lens);
        final board = readBoard(u.lens, x);
        if (board.answer != ls.board?.answer) ls.boardSince = _plies;
        ls.board = board;
        if (u.lens == Lens.endgame && u.pin != 'mate' && mateKind(x) != null) {
          continue;
        }
        final branch = u.pin ?? branchFor(u.lens, x, ls.steer, board);
        if (branch != ls.branch) {
          ls.memory.clear();
          ls.branch = branch;
          if (u == front) s.focus = null;
        }
        for (final t in tasksFor(
          u.lens,
          branch,
          x,
          ls.memory,
          read: ls.mainRead,
        )) {
          if (keys.add(t.key)) all.add(t);
        }
      }
      _ledger(s, all);
      if (s.due && s.prompt != null && s.promptLens != null) {
        s.prompt =
            buildPrompt(s.promptLens!, s.prompt!.id, x, tasks: s.tasks) ??
            s.prompt;
      }
    }
    _schedule(x);
  }

  /// Lenses of [s] that can ask now, in stage order.
  List<LensUse> _askable(ObjectiveState s, ObjectiveContext x) => [
    for (final u in s.objective.lenses(_phase))
      if (checkRelevant(u.lens, x)) u,
  ];

  /// The next prompt for [s]: lenses take turns, never the same prompt twice
  /// in a row, and the least asked first. Maneuvering builds on the last
  /// structure read: the board's when it disagreed with yours.
  CheckPrompt? _nextPrompt(ObjectiveState s, ObjectiveContext x) {
    final uses = _askable(s, x);
    if (uses.isEmpty) return null;
    final open =
        s.tasks.where((t) => !t.done && !t.watch).length +
        s.tasks.where((t) => t.status == TaskStatus.alert).length;
    for (var i = 0; i < uses.length; i++) {
      final at = (s._rotation + i) % uses.length;
      final u = uses[at];
      final ls = s.lensState(u.lens);
      final basis = ls.mainAtRead != null && ls.mainAtRead != ls.mainRead
          ? ls.mainAtRead
          : ls.mainRead;
      final ids = [
        for (final id in promptIds(
          u.lens,
          x,
          answered: ls.answered,
          basis: basis,
          openTasks: open,
        ))
          if (u.pin == null || id != 'main') id,
      ];
      String key(String id) => '${u.lens.name}.$id';
      final ranked = [...ids]
        ..sort((a, b) {
          final byCount = (s.asked[key(a)] ?? 0).compareTo(
            s.asked[key(b)] ?? 0,
          );
          return byCount != 0 ? byCount : ids.indexOf(a) - ids.indexOf(b);
        });
      if (ranked.length > 1 && key(ranked.first) == s.lastPrompt) {
        ranked.add(ranked.removeAt(0));
      }
      for (final id in ranked) {
        final p = buildPrompt(u.lens, id, x, tasks: s.tasks);
        if (p == null) continue;
        s
          ..promptLens = u.lens
          .._rotation = at + 1;
        return p;
      }
    }
    return null;
  }

  /// Tracks completions: a task counts once when it turns done after being
  /// seen open; done tasks flash for [flashPlies], then make room.
  void _ledger(ObjectiveState s, List<LiveTask> all) {
    for (final t in all) {
      if (t.watch) continue;
      if (t.done) {
        s._doneAt.putIfAbsent(t.key, () => _plies);
        if (s._seenOpen.contains(t.key) && s._counted.add(t.key)) {
          s.done++;
          s.activity = _activityTick;
          completedNow = {...completedNow, t.key};
        }
      } else {
        s._doneAt.remove(t.key);
        if (s._seenOpen.add(t.key)) s.activity = _activityTick;
      }
    }
    bool flashing(LiveTask t) =>
        t.done &&
        s._seenOpen.contains(t.key) &&
        _plies - (s._doneAt[t.key] ?? _plies) <= flashPlies;
    final live = [
      for (final t in all)
        if (flashing(t) ||
            t.status == TaskStatus.open ||
            t.status == TaskStatus.alert)
          t,
    ];
    final ok = all.where((t) => t.status == TaskStatus.ok);
    final shown = _endgame ? endgameTasks : maxTasks;
    final pick = <LiveTask>{...live.take(shown)};
    if (!_endgame) {
      for (final t in ok) {
        if (pick.length >= shown) break;
        pick.add(t);
      }
    }
    s.tasks = [
      for (final t in all)
        if (pick.contains(t) && t.key == s.focus) t,
      for (final t in all)
        if (pick.contains(t) && t.key != s.focus) t,
    ];
    s.hidden = (live.length - shown).clamp(0, live.length);
    s.armed = [...live, ...ok];
  }

  /// Opens at most one quick check: the first objective due for a read.
  void _schedule(ObjectiveContext x) {
    for (final c in trained) {
      final s = stateOf(c);
      if (!s.due) continue;
      if (!checksEnabled || _askable(s, x).isEmpty) {
        s.due = false;
      } else if (_plies - (s.dueSince ?? _plies) >=
          (_endgame ? endgameLapse : lapsePlies)) {
        s.due = false;
        s.askedPly = _plies;
      } else {
        return;
      }
    }
    if (!checksEnabled) return;
    final last = _lastAnswerPly;
    if (last != null && _plies - last < 2) return;
    final opened = _lastOpenPly;
    if (_endgame && opened != null && _plies - opened < endgameGap) return;
    for (final c in trained) {
      final s = stateOf(c);
      if (_askable(s, x).isEmpty) continue;
      if (s.snoozedUntil != null && _plies < s.snoozedUntil!) continue;
      final reason = _askReason(s, x);
      if (reason == null) continue;
      final prompt = _nextPrompt(s, x);
      if (prompt == null) continue;
      s
        ..due = true
        ..dueSince = _plies
        ..dueReason = reason
        ..prompt = prompt;
      _lastOpenPly = _plies;
      return;
    }
  }

  /// Ply the last quick check opened, for any objective.
  int? _lastOpenPly;

  String? _askReason(ObjectiveState s, ObjectiveContext x) {
    final c = s.objective;
    final asked = s.askedPly;
    if (asked == null) {
      final first = _askable(s, x).firstOrNull;
      return first == null ? null : firstAskReason(first.lens);
    }
    final since = _plies - asked;
    var every = _endgame ? c.everyPlies * 2 : c.everyPlies;
    if (c == Objective.counter && level == CoachLevel.advanced) {
      every += c.everyPlies ~/ 2;
    }
    if (since >= every) return tr('A few moves on: read it again.');
    if (_endgame) return null;
    // A changed board asks early, once the change has held for a move
    // (reads near a threshold would otherwise flip back and forth).
    final read = s._readLens;
    if (read == null) return null;
    final ls = s.lensState(read);
    final then = ls.mainAtRead;
    final now = ls.board?.answer;
    final held = _plies - ls.boardSince >= 2;
    if (s.read != null &&
        since >= minGap &&
        held &&
        now != null &&
        then != now) {
      return tr('The position changed since your last read.');
    }
    return null;
  }

  /// One click on a quick-check option.
  void answerCheck(Objective c, String option) {
    final s = stateOf(c);
    final x = context;
    _lastAnswerPly = _plies;
    final lens = s.promptLens ?? s.lens;
    final ls = s.lensState(lens);
    final asked = s.prompt;
    final prompt = asked == null
        ? (x == null ? null : buildPrompt(lens, 'main', x))
        : (x == null
              ? asked
              : buildPrompt(lens, asked.id, x, tasks: s.tasks) ?? asked);
    final board = prompt?.board ?? ls.board;
    final pinned =
        x != null &&
        c.lenses(_phase).any((u) => u.lens == lens && u.pin != null);
    s
      ..read = option
      ..readPly = _plies
      ..askedPly = _plies
      ..due = false
      ..snoozedUntil = null
      ..prompt = null
      ..promptLens = null
      ..boardAtRead = board
      .._readLens = lens;
    ls
      ..mainAtRead = ls.board?.answer
      ..answered = true;
    if (prompt != null) {
      final key = '${lens.name}.${prompt.id}';
      s.asked[key] = (s.asked[key] ?? 0) + 1;
      s.lastPrompt = key;
      if (prompt.main) ls.mainRead = option;
      if (!pinned) {
        if (prompt.steer[option] case final branch?) ls.steer = branch;
      }
      if (prompt.focus) s.focus = option;
      final agrees = board?.agrees(option);
      s.feedback = CheckFeedback(
        question: prompt.question,
        you: prompt.label(option),
        board: board?.answer == null ? null : prompt.label(board!.answer),
        agrees: agrees,
        tip: prompt.tip(option),
        facts: board?.facts ?? '',
        squares: board?.squares ?? const {},
        ply: _plies,
      );
      s.feedbackOpen = true;
    }
    store.addRead(
      ReadRecord(
        game: gameId,
        objective: c,
        read: option,
        board: s.boardAtRead?.answer,
        ply: _plies,
      ),
    );
    store.save();
    _recompute();
    notifyListeners();
  }

  /// "Later": the check steps aside for a couple of moves.
  void snoozeCheck(Objective c) {
    final s = stateOf(c);
    s
      ..due = false
      ..prompt = null
      ..snoozedUntil = _plies + minGap;
    final x = context;
    if (x != null) _schedule(x);
    notifyListeners();
  }

  /// Opens an objective's quick check on demand (tapping its read).
  void askNow(Objective c) {
    final x = context;
    if (x == null || _askable(stateOf(c), x).isEmpty) return;
    for (final s in states.values) {
      s.due = false;
      s.feedbackOpen = false;
    }
    final s = stateOf(c)
      ..due = true
      ..dueSince = _plies
      ..dueReason = tr('You asked to read it again.');
    s.prompt = _nextPrompt(s, x);
    s.snoozedUntil = null;
    notifyListeners();
  }

  bool _trapThreatensPlayer(OpeningTrap? trap) {
    if (trap == null) return false;
    final side = trap.forSide.toLowerCase();
    return side == 'either' || side == (_playerIsWhite ? 'white' : 'black');
  }

  MaterialSnapshot materialSnapshot(ch.Chess chess, bool playerIsWhite) {
    final h = heuristics ?? analyzePosition(chess);
    return MaterialSnapshot(
      deltaForPlayer: h.materialDeltaFor(playerIsWhite),
      whitePoints: _sidePoints(chess, ch.Color.WHITE),
      blackPoints: _sidePoints(chess, ch.Color.BLACK),
    );
  }
}

class MaterialSnapshot {
  const MaterialSnapshot({
    required this.deltaForPlayer,
    required this.whitePoints,
    required this.blackPoints,
  });

  final int deltaForPlayer;
  final int whitePoints;
  final int blackPoints;
}

int _sidePoints(ch.Chess chess, ch.Color color) {
  var total = 0;
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final p = chess.get('$f$r');
      if (p == null || p.color != color) continue;
      total += switch (p.type) {
        ch.Chess.PAWN => 1,
        ch.Chess.KNIGHT => 3,
        ch.Chess.BISHOP => 3,
        ch.Chess.ROOK => 5,
        ch.Chess.QUEEN => 9,
        _ => 0,
      };
    }
  }
  return total;
}

/// The objectives a game trains when no coach is picked.
const defaultObjectives = [Objective.pressure, Objective.control];

/// Objectives for a game: the coach's own, or a set that fits the level.
List<Objective> objectivesFor(CoachId? coach, CoachLevel level) =>
    coach?.objectives ??
    switch (level) {
      CoachLevel.beginner => const [Objective.fundamentals],
      CoachLevel.club => defaultObjectives,
      CoachLevel.advanced => const [Objective.control, Objective.counter],
    };
