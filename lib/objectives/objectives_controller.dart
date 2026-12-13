import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/objective_marks.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/check_prompts.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/objectives/position_heuristics.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/tactics/move_insight.dart';

typedef MarkedTask = ({Objective objective, LiveTask task});

/// Live state of one objective in the current game.
class ObjectiveState {
  ObjectiveState(this.objective);

  final Objective objective;

  /// The player's latest quick-check answer (to any prompt), and when.
  String? read;
  int? readPly;

  /// What the board said when the player answered.
  BoardRead? boardAtRead;

  /// The latest answer to the objective's own question (the king read for
  /// fundamentals, the structure read for maneuvering).
  String? mainRead;

  /// The branch the player's answers steer to (null: the board's).
  String? steer;

  /// A task the player chose to do first.
  String? focus;

  /// The prompt waiting for an answer while [due].
  CheckPrompt? prompt;

  /// Times each prompt was asked this game, and the last one.
  final Map<String, int> asked = {};
  String? lastPrompt;

  /// The last answer beside the board's read, with a tip.
  CheckFeedback? feedback;

  /// [feedback] is still showing in task mode (until dismissed or a move
  /// or two later).
  bool feedbackOpen = false;

  /// When a task last arrived or was completed (higher is more recent).
  int activity = 0;

  String? _mainAtRead;

  /// The board's read right now, and the ply its answer last changed.
  BoardRead? board;
  int _boardSince = 0;

  /// Ply of the last ask (answered or let lapse).
  int? askedPly;
  int? dueSince;
  int? snoozedUntil;

  /// The quick check is waiting for a click.
  bool due = false;
  String? dueReason;

  bool awake = false;
  String sleep = '';
  String branch = '';

  /// Visible tasks (at most [ObjectivesController.maxTasks]).
  List<LiveTask> tasks = const [];

  /// Armed tasks that did not fit on screen.
  int hidden = 0;

  /// Every armed task, open ones first (the lesson shows them all).
  List<LiveTask> armed = const [];

  /// Tasks completed this game.
  int done = 0;

  final TaskMemory memory = {};
  final Map<String, int> _doneAt = {};
  final Set<String> _seenOpen = {};
  final Set<String> _counted = {};

  BranchDef get branchDef => objective.def.branch(branch);

  /// The branch came from the board, not from a read.
  bool get boardBranch => steer == null && objective != Objective.fundamentals;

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

  /// Plies a finished task stays on screen before handing over.
  static const flashPlies = 3;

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
    final gain = pendingCaptureGain(chess.fen);
    final playerToMove = (chess.turn == ch.Color.WHITE) == playerIsWhite;
    settledDelta =
        h.materialDeltaFor(playerIsWhite) + (playerToMove ? gain : -gain);

    _recompute();
    notifyListeners();
  }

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
      s.awake = objectiveAwake(c, x);
      s.sleep = s.awake ? '' : sleepNote(c, x);
      final board = readBoard(c, x);
      if (board.answer != s.board?.answer) s._boardSince = _plies;
      s.board = board;
      if (!s.awake) {
        s.due = false;
        s.tasks = const [];
        s.armed = const [];
        s.hidden = 0;
        continue;
      }
      final branch = branchFor(c, x, s.steer, s.board!);
      if (branch != s.branch) {
        s.memory.clear();
        s.branch = branch;
        s.focus = null;
      }
      _ledger(s, tasksFor(c, branch, x, s.memory, read: s.mainRead));
      if (s.due && s.prompt != null) {
        s.prompt = buildPrompt(c, s.prompt!.id, x, tasks: s.tasks) ?? s.prompt;
      }
    }
    _schedule(x);
  }

  /// The next prompt for [s]: never the same one twice in a row, and the
  /// least asked first. Maneuvering builds on the last structure read: the
  /// board's when it disagreed with yours.
  CheckPrompt? _nextPrompt(ObjectiveState s, ObjectiveContext x) {
    final c = s.objective;
    final basis = s._mainAtRead != null && s._mainAtRead != s.mainRead
        ? s._mainAtRead
        : s.mainRead;
    final open =
        s.tasks.where((t) => !t.done && !t.watch).length +
        s.tasks.where((t) => t.status == TaskStatus.alert).length;
    final ids = promptIds(
      c,
      x,
      answered: s.lastPrompt != null,
      basis: basis,
      openTasks: open,
    );
    final ranked = [...ids]
      ..sort((a, b) {
        final byCount = (s.asked[a] ?? 0).compareTo(s.asked[b] ?? 0);
        return byCount != 0 ? byCount : ids.indexOf(a) - ids.indexOf(b);
      });
    if (ranked.length > 1 && ranked.first == s.lastPrompt) {
      ranked.add(ranked.removeAt(0));
    }
    for (final id in ranked) {
      final p = buildPrompt(c, id, x, tasks: s.tasks);
      if (p != null) return p;
    }
    return buildPrompt(c, 'main', x);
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
    final pick = <LiveTask>{...live.take(maxTasks)};
    for (final t in ok) {
      if (pick.length >= maxTasks) break;
      pick.add(t);
    }
    s.tasks = [
      for (final t in all)
        if (pick.contains(t) && t.key == s.focus) t,
      for (final t in all)
        if (pick.contains(t) && t.key != s.focus) t,
    ];
    s.hidden = (live.length - maxTasks).clamp(0, live.length);
    s.armed = [...live, ...ok];
  }

  /// Opens at most one quick check: the first objective due for a read.
  void _schedule(ObjectiveContext x) {
    for (final c in trained) {
      final s = stateOf(c);
      if (!s.due) continue;
      if (!checksEnabled || !checkRelevant(c, x)) {
        s.due = false;
      } else if (_plies - (s.dueSince ?? _plies) >= lapsePlies) {
        s.due = false;
        s.askedPly = _plies;
      } else {
        return;
      }
    }
    if (!checksEnabled) return;
    final last = _lastAnswerPly;
    if (last != null && _plies - last < 2) return;
    for (final c in trained) {
      final s = stateOf(c);
      if (!checkRelevant(c, x)) continue;
      if (s.snoozedUntil != null && _plies < s.snoozedUntil!) continue;
      final reason = _askReason(s);
      if (reason == null) continue;
      final prompt = _nextPrompt(s, x);
      if (prompt == null) continue;
      s
        ..due = true
        ..dueSince = _plies
        ..dueReason = reason
        ..prompt = prompt;
      return;
    }
  }

  String? _askReason(ObjectiveState s) {
    final def = s.objective.def.check;
    final asked = s.askedPly;
    if (asked == null) return firstAskReason(s.objective);
    if (def.everyPlies == 0) return null;
    final since = _plies - asked;
    if (since >= def.everyPlies) return 'A few moves on: read it again.';
    // A changed board asks early, once the change has held for a move
    // (reads near a threshold would otherwise flip back and forth).
    final then = s._mainAtRead;
    final now = s.board?.answer;
    final held = _plies - s._boardSince >= 2;
    if (s.read != null &&
        since >= minGap &&
        held &&
        now != null &&
        then != now) {
      return 'The position changed since your last read.';
    }
    return null;
  }

  /// One click on a quick-check option.
  void answerCheck(Objective c, String option) {
    final s = stateOf(c);
    final x = context;
    _lastAnswerPly = _plies;
    final asked = s.prompt;
    final prompt = asked == null
        ? (x == null ? null : buildPrompt(c, 'main', x))
        : (x == null
              ? asked
              : buildPrompt(c, asked.id, x, tasks: s.tasks) ?? asked);
    final board = prompt?.board ?? s.board;
    s
      ..read = option
      ..readPly = _plies
      ..askedPly = _plies
      ..due = false
      ..snoozedUntil = null
      ..prompt = null
      ..boardAtRead = board
      .._mainAtRead = s.board?.answer;
    if (prompt != null) {
      s.asked[prompt.id] = (s.asked[prompt.id] ?? 0) + 1;
      s.lastPrompt = prompt.id;
      if (prompt.main) s.mainRead = option;
      if (prompt.steer[option] case final branch?) s.steer = branch;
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
    if (x == null || !checkRelevant(c, x)) return;
    for (final s in states.values) {
      s.due = false;
      s.feedbackOpen = false;
    }
    final s = stateOf(c)
      ..due = true
      ..dueSince = _plies
      ..dueReason = 'You asked to read it again.';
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
const defaultObjectives = [Objective.maneuvering, Objective.attacking];

/// Objectives for a game: the coach's own, or a pair that fits the level.
List<Objective> objectivesFor(CoachId? coach, CoachLevel level) =>
    coach?.objectives ??
    switch (level) {
      CoachLevel.beginner => const [
        Objective.fundamentals,
        Objective.pieceSafety,
      ],
      CoachLevel.club => defaultObjectives,
      CoachLevel.advanced => const [
        Objective.maneuvering,
        Objective.space,
        Objective.defending,
      ],
    };
