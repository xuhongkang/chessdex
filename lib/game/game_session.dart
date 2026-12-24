import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/practice/practice_repertoire.dart';
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_pick.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/practice/opponent_director.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/engine/live_analysis.dart';
import 'package:chessdex/engine/stockfish_analyst.dart';
import 'package:chessdex/game/accuracy_watch.dart';
import 'package:chessdex/engine/practice_difficulty.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/keywords/keyword_registry.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objectives_controller.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/objectives/position_heuristics.dart';
import 'package:chessdex/objectives/safety_check.dart';
import 'package:chessdex/openings/book_stars.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/i18n/i18n.dart';

export 'package:chessdex/board/board_arrow.dart';

enum SessionPhase { idle, signingIn, lobby, searching, playing, ended, error }

class GameSession extends ChangeNotifier {
  GameSession({
    required this.adapter,
    required this.openings,
    required this.objectivesStore,
    PositionAnalyst? analyst,
    LiveAnalysis? live,
    GameHistory? history,
  }) : objectives = ObjectivesController(store: objectivesStore),
       analyst = analyst ?? PositionAnalyst.platform(),
       live = live ?? LiveAnalysis.platform(),
       history = history ?? GameHistory.instance {
    objectives.addListener(notifyListeners);
    this.live?.addListener(_onLive);
    coach
      ..dialogue = AgnesDialogue()
      ..briefer = coachBrief
      ..addListener(notifyListeners)
      ..addListener(_onCoachForRecord);
    opponentVoice
      ..dialogue = AgnesOpponentDialogue()
      ..addListener(notifyListeners)
      ..addListener(_onCoachForRecord);
    BookStars.instance.addListener(_onStars);
  }

  void _onStars() {
    openingCards = openings.nextMoves(
      uciMoves,
      starred: BookStars.instance.paths,
    );
    notifyListeners();
  }

  final ChessPlatformAdapter adapter;
  final OpeningRepository openings;
  final ObjectivesStore objectivesStore;
  final ObjectivesController objectives;

  /// Backseat character for this game (see [AppSettings.coach]).
  final CoachDirector coach = CoachDirector();

  /// The practice opponent's voice (practice games only).
  final OpponentDirector opponentVoice = OpponentDirector();

  /// Who you face in practice (see [AppSettings.opponent]).
  PracticeOpponent get practiceOpponent {
    final o = PracticeOpponent.byName(AppSettings.instance.opponent);
    return o != null && PracticeProgress.instance.unlocked(o.tier)
        ? o
        : PracticeOpponent.tommy;
  }

  /// The practice tier this game's win opened, for the results screen.
  PracticeTier? unlockedTier;

  /// A ghost picked instead of [practiceOpponent] (see [selectGhost]).
  Ghost? ghost;

  /// Who you face in practice, as shown.
  /// Who you're about to play, short enough for a button.
  String get practiceName => ghost?.name ?? practiceOpponent.shownName;

  void selectPracticeOpponent(PracticeOpponent o) {
    ghost = null;
    AppSettings.instance.update(opponent: o.name);
    final a = adapter;
    if (a is MockDomAdapter) {
      a
        ..book = repertoireOf(o)
        ..pace = null;
    }
    selectPracticeDifficulty(o.difficulty, elo: o.elo);
  }

  /// Practice against [g]: their openings, rating and pace.
  void selectGhost(Ghost g) {
    ghost = g;
    final a = adapter;
    if (a is MockDomAdapter) {
      a
        ..book = g.book
        ..pace = g.thinkTime;
    }
    selectPracticeDifficulty(PracticeDifficulty.nearest(g.elo), elo: g.elo);
  }

  /// Full-strength engine reads for the coach (desktop only).
  final PositionAnalyst? analyst;

  /// Deepening search on the current position only; firms up grades and
  /// the accuracy letter. Null where Stockfish can't run.
  final LiveAnalysis? live;

  /// Where finished games go for playback and sharing.
  final GameHistory history;

  /// This game's entry in [history], once it is over.
  GameRecord? record;

  SessionPhase phase = SessionPhase.idle;
  PlayerProfile? profile;

  /// Ratings are being read from the site (the lobby shows a loader).
  bool readingRatings = false;
  String? errorMessage;

  /// Shown on the sign-in screen while the site web view is working.
  String? authStatus;
  TimeControlOption? selectedTimeControl;
  PracticeDifficulty practiceDifficulty = PracticeDifficulty.club;
  bool opponentThinking = false;

  final ch.Chess chess = ch.Chess();
  List<String> sanMoves = [];
  DateTime? _lastLocalMoveAt;
  String? _fenBeforeLocalMove;
  List<String> uciMoves = [];
  String whiteClock = '--:--';
  String blackClock = '--:--';

  /// The clocks at each position of this game, for playback.
  final List<ClockPair> _clockLog = [];

  /// The latest position's clocks were taken as the move landed; the next
  /// clock update (with any increment) replaces them.
  bool _clockFresh = false;
  String? gameResult;
  bool orientationWhite = true;

  String? selectedSquare;
  Set<String> legalTargets = {};
  Set<String> highlights = {};
  List<BoardArrow> arrows = [];
  String? arrowStart;

  /// Transient keyword theatre (highlight or demo FEN). Cleared on mouse leave.
  KeywordBoardEffect? keywordEffect;

  /// Who owns [keywordEffect] so nested hovers don't clobber each other wrongly.
  String? keywordEffectOwner;

  /// Stack so objective-row highlight restores after a nested keyword demo.
  final List<({String owner, KeywordBoardEffect effect})> _keywordEffectStack =
      [];

  List<OpeningCard> openingCards = [];

  /// The game has left the opening book (its slot goes to the objectives).
  bool get outOfBook => uciMoves.isNotEmpty && openingCards.isEmpty;

  /// Grade + tactics per ply index, filled in as moves arrive.
  final Map<int, MoveInsight> insights = {};

  /// The engine-free read of each move, which [live] evaluations refine.
  final Map<int, MoveInsight> _quick = {};

  /// Static evaluation of the current position (centipawns, White's side).
  int? positionEval;
  String? _evalFen;

  /// The player's running accuracy this game.
  late final AccuracyWatch accuracy = AccuracyWatch(live: live);
  bool _disposed = false;

  /// Letter grade of the position for the player.
  PositionGrade? get playerGrade {
    final cp = positionEval;
    if (cp == null) return null;
    return PositionGrade.fromCentipawns(orientationWhite ? cp : -cp);
  }

  /// Letter for the player's running accuracy; null before a scored move.
  PositionGrade? get accuracyGrade {
    final t = accuracy.tracker;
    return t == null ? null : PositionGrade.fromAccuracy(t.score);
  }

  MoveInsight? get lastInsight =>
      uciMoves.isEmpty ? null : insights[uciMoves.length - 1];

  StreamSubscription<MatchEvent>? _sub;
  String? _matchUrl;
  Timer? _longThink;

  GamePhase get gamePhase => detectGamePhase(chess);

  bool get isPlayerToMove {
    if (phase != SessionPhase.playing) return false;
    if (opponentThinking) return false;
    final playerColor = orientationWhite ? ch.Color.WHITE : ch.Color.BLACK;
    return chess.turn == playerColor;
  }

  void selectPracticeDifficulty(PracticeDifficulty difficulty, {int? elo}) {
    practiceDifficulty = difficulty;
    final a = adapter;
    if (a is MockDomAdapter) {
      a.setDifficulty(difficulty, elo: elo);
    }
    notifyListeners();
  }

  Future<void> startListening() async {
    await _sub?.cancel();
    _sub = adapter.events().listen(_onEvent);
  }

  void _onEvent(MatchEvent e) {
    switch (e) {
      case AuthEvent(:final loggedIn, :final profile):
        // Sign-in owns phase/profile until authenticateForLobby finishes.
        if (!loggedIn || profile == null || phase == SessionPhase.signingIn) {
          return;
        }
        this.profile = _mergeProfile(this.profile, profile);
        notifyListeners();
      case SearchingEvent():
        phase = SessionPhase.searching;
        notifyListeners();
      case SeekCancelledEvent():
        phase = SessionPhase.lobby;
        notifyListeners();
      case MatchFoundEvent(:final url):
        // The site page can reload mid-game and announce it again.
        if (!adapter.platform.isPractice &&
            phase == SessionPhase.playing &&
            url == _matchUrl) {
          return;
        }
        _matchUrl = url;
        accuracy.lost = false;
        phase = SessionPhase.playing;
        orientationWhite = true;
        whiteClock = '--:--';
        blackClock = '--:--';
        _clockLog.clear();
        _clockFresh = false;
        opponentThinking = false;
        chess.reset();
        sanMoves = [];
        uciMoves = [];
        premove = null;
        selectedSquare = null;
        legalTargets = {};
        gameResult = null;
        record = null;
        unlockedTier = null;
        safetyOff = false;
        final who = CoachId.lookup(AppSettings.instance.coach);
        coach.begin(who);
        opponentVoice.begin(
          adapter.platform.isPractice && ghost == null
              ? practiceOpponent
              : null,
        );
        objectives
          ..level = CoachLevel.forRating(
            adapter.platform.isPractice
                ? practiceDifficulty.elo
                : bestRating(profile) ?? practiceDifficulty.elo,
          )
          ..trained = objectivesFor(who, objectives.level);
        // ignore: discarded_futures
        objectives.beginGame().then((_) {
          _refreshOpeningsAndObjectives();
          notifyListeners();
        });
      case SideEvent(:final playerWhite):
        if (orientationWhite == playerWhite) return;
        orientationWhite = playerWhite;
        _refreshOpeningsAndObjectives();
        notifyListeners();
      case MovesEvent(:final moves, :final fen, :final uciMoves):
        _applyExternalSans(moves, fen: fen, uciMoves: uciMoves);
      case ClocksEvent(:final white, :final black):
        if (white.isNotEmpty) {
          whiteClock = white.replaceAll(RegExp(r'\s+'), '');
        }
        if (black.isNotEmpty) {
          blackClock = black.replaceAll(RegExp(r'\s+'), '');
        }
        if (uciMoves.isEmpty) {
          _clockLog
            ..clear()
            ..add((white: whiteClock, black: blackClock));
        } else if (_clockFresh && _clockLog.length == uciMoves.length + 1) {
          _clockLog.last = (white: whiteClock, black: blackClock);
          _clockFresh = false;
        }
        notifyListeners();
      case GameOverEvent(:final result):
        _settleAnalysis();
        gameResult = result;
        accuracy
          ..lost =
              classifyResult(result, playerWhite: orientationWhite) ==
              FeedbackIntent.gameLose
          ..refresh();
        phase = SessionPhase.ended;
        premove = null;
        selectedSquare = null;
        legalTargets = {};
        _observeCoach();
        _saveRecord();
        notifyListeners();
      case AdapterErrorEvent(:final message, :final code):
        errorMessage = message;
        // The site never took the move: let its next list take it back.
        if (code == 'move_unconfirmed') _lastLocalMoveAt = null;
        if (code == 'time_control_missing' ||
            code == 'login_fields_missing' ||
            code == 'not_logged_in') {
          phase = SessionPhase.lobby;
        }
        notifyListeners();
      case BridgeReadyEvent():
        break;
      case OpponentThinkingEvent(:final thinking):
        opponentThinking = thinking;
        _longThink?.cancel();
        if (thinking) {
          _longThink = Timer(const Duration(seconds: 3), () {
            if (opponentThinking) opponentVoice.thinking(uciMoves.length);
          });
        } else {
          opponentVoice.doneThinking();
        }
        _afterTurnChange();
        notifyListeners();
    }
  }

  void _applyExternalSans(
    List<String> incoming, {
    String? fen,
    List<String> uciMoves = const [],
  }) {
    final cleanedIncoming = incoming
        .map(_bareSan)
        .where((s) => s.isNotEmpty && !RegExp(r'^\d+\.?$').hasMatch(s))
        .toList();
    final current = sanMoves.map(_bareSan).toList();
    final siteFen = (fen != null && fen.isNotEmpty) ? fen : null;
    if (listEquals(cleanedIncoming, current) &&
        (siteFen == null || _samePosition(chess.fen, siteFen))) {
      return;
    }

    // The site can repeat its list before it has taken the move the player
    // just made (the bridge retries for a few seconds); don't take that move
    // back unless the site's position has moved on.
    final last = _lastLocalMoveAt;
    final before = _fenBeforeLocalMove;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 6) &&
        current.isNotEmpty &&
        listEquals(cleanedIncoming, current.sublist(0, current.length - 1)) &&
        (siteFen == null ||
            (before != null && _samePosition(siteFen, before)))) {
      return;
    }

    // The mock adapter sends its exact position with a matching UCI history.
    if (siteFen != null && uciMoves.isNotEmpty && chess.load(siteFen)) {
      sanMoves = cleanedIncoming;
      this.uciMoves = List<String>.from(uciMoves);
      if (phase == SessionPhase.searching) phase = SessionPhase.playing;
      opponentThinking = false;
      opponentVoice.doneThinking();
      _analyseAfterFrame();
      _afterTurnChange();
      notifyListeners();
      return;
    }

    // Usually the site's list is ours plus a move or two: play just those.
    final grows =
        cleanedIncoming.length >= current.length &&
        listEquals(cleanedIncoming.sublist(0, current.length), current) &&
        this.uciMoves.length == current.length;
    if (!grows) {
      chess.reset();
      sanMoves = [];
      this.uciMoves = [];
    }
    for (final san in cleanedIncoming.skip(sanMoves.length)) {
      final played = _playBareSan(san);
      if (played == null) {
        debugPrint('Could not replay $san after ${sanMoves.join(' ')}');
        break;
      }
      sanMoves = [...sanMoves, played.san];
      this.uciMoves = [...this.uciMoves, played.uci];
    }
    // The site's own position wins over our replay of its move list.
    if (siteFen != null &&
        !_samePosition(chess.fen, siteFen) &&
        chess.load(siteFen)) {
      debugPrint('Board out of sync with the site; loaded its position.');
    }
    opponentThinking = false;
    opponentVoice.doneThinking();
    if (phase == SessionPhase.searching) phase = SessionPhase.playing;
    _analyseAfterFrame();
    _afterTurnChange();
    notifyListeners();
  }

  /// Same pieces on the same squares with the same side to move.
  static bool _samePosition(String a, String b) {
    final pa = a.split(' '), pb = b.split(' ');
    return pa.length > 1 && pb.length > 1 && pa[0] == pb[0] && pa[1] == pb[1];
  }

  static String _bareSan(String san) =>
      san.replaceAll(RegExp(r'[+#!?]'), '').trim();

  /// Plays [bare] (SAN without check marks) and returns the SAN as the chess
  /// package writes it, with its UCI. The package only accepts a checking
  /// move with its `+`/`#`, and sites differ on whether they send one.
  ({String san, String uci})? _playBareSan(String bare) {
    final dest = RegExp(r'[a-h][1-8]').allMatches(bare).lastOrNull?.group(0);
    for (final m in chess.generate_moves()) {
      if (dest != null && m.toAlgebraic != dest) continue;
      final san = chess.move_to_san(m);
      if (_bareSan(san) != bare) continue;
      chess.move(m);
      final uci =
          '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}';
      return (san: san, uci: uci);
    }
    return null;
  }

  void enterLobbyLocally(String username) {
    profile = PlayerProfile(username: username);
    phase = SessionPhase.lobby;
    errorMessage = null;
    authStatus = null;
    notifyListeners();
  }

  /// Keeps richer rating maps when a later scrape only has a username.
  static PlayerProfile _mergeProfile(
    PlayerProfile? current,
    PlayerProfile next,
  ) {
    if (current == null) return next;
    final sameUser =
        current.username.toLowerCase() == next.username.toLowerCase();
    if (!sameUser) return next;
    if (next.ratings.isNotEmpty) return next;
    if (current.ratings.isEmpty && next.rating == null) return next;
    return PlayerProfile(
      username: next.username,
      rating: next.rating ?? current.rating,
      ratings: current.ratings,
    );
  }

  /// Blocks until the site session is confirmed. Cloudflare / captcha is
  /// finished by the player in the site panel; we never jump ahead of that.
  Future<AuthResult> authenticateForLobby(String user, String pass) async {
    phase = SessionPhase.signingIn;
    errorMessage = null;
    authStatus = tr('Opening {platform}', {
      'platform': adapter.platform.displayName,
    });
    notifyListeners();
    try {
      final result = await adapter.signIn(user: user, pass: pass);
      if (!result.success) {
        errorMessage = result.message ?? tr('Sign-in did not finish');
        authStatus = null;
        phase = SessionPhase.idle;
        notifyListeners();
        return result;
      }
      authStatus = tr('Loading ratings');
      notifyListeners();
      profile = PlayerProfile(username: result.username ?? user);
      try {
        profile = _mergeProfile(profile, await adapter.readProfile());
      } catch (_) {}
      if (profile?.ratings.isEmpty ?? true) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        try {
          profile = _mergeProfile(profile, await adapter.readProfile());
        } catch (_) {}
      }
      errorMessage = null;
      authStatus = null;
      phase = SessionPhase.lobby;
      notifyListeners();
      ScoutService.instance.syncMineInBackground(
        adapter.platform,
        profile!.username,
      );
      return result;
    } catch (e) {
      errorMessage = tr('Site login error: {error}', {'error': e});
      authStatus = null;
      phase = SessionPhase.idle;
      notifyListeners();
      return AuthResult(success: false, message: '$e');
    }
  }

  void selectTimeControl(TimeControlOption tc) {
    selectedTimeControl = tc;
    notifyListeners();
  }

  Future<void> play() async {
    final tc = selectedTimeControl;
    if (tc == null) return;
    errorMessage = null;
    // Refresh ratings if the lobby still shows none.
    if (!adapter.platform.isPractice &&
        (profile == null || profile!.ratings.isEmpty)) {
      readingRatings = true;
      notifyListeners();
      try {
        profile = _mergeProfile(profile, await adapter.readProfile());
      } catch (_) {}
      readingRatings = false;
      notifyListeners();
    }
    phase = SessionPhase.searching;
    notifyListeners();
    try {
      await adapter.seek(tc);
      if (phase == SessionPhase.searching && errorMessage != null) {
        phase = SessionPhase.lobby;
        notifyListeners();
      }
    } catch (e) {
      errorMessage = tr('Seek failed: {error}', {'error': e});
      phase = SessionPhase.lobby;
      notifyListeners();
    }
  }

  Future<void> cancelSearch() async {
    await adapter.cancelSeek();
    phase = SessionPhase.lobby;
    notifyListeners();
  }

  /// Leave an active or finished game and sit in the lobby again.
  /// Practice stops the local engine; online just flips the phase so the
  /// selection screen can change settings without bouncing back to /game.
  /// A game is on the board and not decided yet.
  bool get gameInProgress =>
      phase == SessionPhase.playing && gameResult == null;

  /// Resigns a game in progress (on the site too, for live games) and goes
  /// back to the lobby once the result is in.
  Future<void> resignAndLeave() async {
    if (gameInProgress) {
      try {
        await adapter.resign();
      } catch (_) {}
      await _untilDecided(
        adapter.platform.isPractice
            ? const Duration(seconds: 2)
            : const Duration(seconds: 5),
      );
    }
    await returnToLobby();
  }

  Future<void> _untilDecided(Duration limit) async {
    if (!gameInProgress) return;
    final done = Completer<void>();
    void check() {
      if (!gameInProgress && !done.isCompleted) done.complete();
    }

    addListener(check);
    try {
      await done.future.timeout(limit);
    } on TimeoutException {
      // Leave anyway; a late result still lands in history.
    } finally {
      removeListener(check);
    }
  }

  Future<void> returnToLobby() async {
    premove = null;
    selectedSquare = null;
    legalTargets = {};
    if (adapter.platform.isPractice &&
        (phase == SessionPhase.playing ||
            phase == SessionPhase.searching ||
            phase == SessionPhase.ended)) {
      try {
        await adapter.cancelSeek();
      } catch (_) {}
    }
    errorMessage = null;
    opponentThinking = false;
    if (phase != SessionPhase.lobby) {
      phase = SessionPhase.lobby;
      notifyListeners();
    }
  }

  Set<String> _legalTargetsFor(String square) {
    final moves = chess.moves({'square': square, 'verbose': true});
    final targets = <String>{};
    for (final m in moves) {
      if (m is Map && m['to'] != null) {
        targets.add(m['to'].toString());
      }
    }
    return targets;
  }

  /// A move queued while the opponent is to move. It lives only in the app
  /// (never on the site) and is played the moment the turn comes back.
  ({String from, String to, String? promotion})? premove;

  /// The game is live and waiting on the opponent: moves queue as premoves.
  bool get canPremove =>
      phase == SessionPhase.playing && gameResult == null && !isPlayerToMove;

  bool _ownPiece(String square) {
    final p = chess.get(square);
    return p != null &&
        p.color == (orientationWhite ? ch.Color.WHITE : ch.Color.BLACK);
  }

  /// Where the piece on [square] may go: legal moves on your turn, and on
  /// theirs every square it could reach once they have moved (pushes as if
  /// it were your turn, plus every square it attacks, so recaptures count).
  Set<String> targetsFrom(String square) {
    if (isPlayerToMove) return _legalTargetsFor(square);
    if (!canPremove || !_ownPiece(square)) return const {};
    final parts = chess.fen.split(' ');
    parts[1] = orientationWhite ? 'w' : 'b';
    parts[3] = '-';
    final out = <String>{};
    final mine = ch.Chess();
    if (mine.load(parts.join(' '), check_validity: false)) {
      for (final m in mine.moves({'square': square, 'verbose': true})) {
        if (m is Map && m['to'] != null) out.add(m['to'].toString());
      }
    }
    out.addAll(BoardScan(chess.fen).attacksFrom(square));
    return out..remove(square);
  }

  void cancelPremove() {
    if (premove == null && selectedSquare == null) return;
    premove = null;
    selectedSquare = null;
    legalTargets = {};
    notifyListeners();
  }

  void _queuePremove(String from, String to) {
    premove = (
      from: from,
      to: to,
      promotion: _isPromotion(from, to) ? 'q' : null,
    );
    selectedSquare = null;
    legalTargets = {};
    notifyListeners();
  }

  /// Plays the queued premove once it is your turn (dropped if the
  /// opponent's move made it illegal), and refreshes a held selection.
  void _afterTurnChange() {
    if (!isPlayerToMove) return;
    final p = premove;
    if (p != null) {
      premove = null;
      scheduleMicrotask(
        () => _tryPlayMove(p.from, p.to, promotion: p.promotion),
      );
      return;
    }
    final sel = selectedSquare;
    if (sel != null) {
      legalTargets = _ownPiece(sel) ? _legalTargetsFor(sel) : {};
      if (legalTargets.isEmpty) selectedSquare = null;
    }
  }

  void _premoveTap(String square) {
    final sel = selectedSquare;
    if (sel != null && sel != square && legalTargets.contains(square)) {
      _queuePremove(sel, square);
      return;
    }
    premove = null;
    if (sel == square || !_ownPiece(square)) {
      selectedSquare = null;
      legalTargets = {};
    } else {
      selectedSquare = square;
      legalTargets = targetsFrom(square);
    }
    notifyListeners();
  }

  void onSquareTap(String square) {
    if (phase != SessionPhase.playing) return;
    if (canPremove) {
      _premoveTap(square);
      return;
    }
    if (!isPlayerToMove) return;

    if (selectedSquare == null) {
      final piece = chess.get(square);
      if (piece == null) return;
      selectedSquare = square;
      legalTargets = _legalTargetsFor(square);
      notifyListeners();
      return;
    }

    if (selectedSquare == square) {
      selectedSquare = null;
      legalTargets = {};
      notifyListeners();
      return;
    }

    if (legalTargets.contains(square)) {
      _tryPlayMove(selectedSquare!, square);
      return;
    }

    final piece = chess.get(square);
    if (piece != null) {
      selectedSquare = square;
      legalTargets = _legalTargetsFor(square);
    } else {
      selectedSquare = null;
      legalTargets = {};
    }
    notifyListeners();
  }

  Future<void> onDragDrop(String from, String to) async {
    if (canPremove) {
      if (targetsFrom(from).contains(to)) _queuePremove(from, to);
      return;
    }
    if (phase != SessionPhase.playing || !isPlayerToMove) return;
    await _tryPlayMove(from, to);
  }

  /// Asks the player to look over a move before it goes out, when they
  /// train Fundamentals. Set by the game screen; null plays at once.
  Future<SafetyAnswer> Function(SafetyCheck check)? askSafety;

  /// The player turned the move check off for the rest of this game.
  bool safetyOff = false;

  bool get checksSafety =>
      askSafety != null &&
      !safetyOff &&
      uciMoves.length >= 2 &&
      objectives.trained.contains(Objective.fundamentals);

  Future<void> _tryPlayMove(String from, String to, {String? promotion}) async {
    final needsPromo = _isPromotion(from, to);
    final promo = promotion ?? (needsPromo ? 'q' : null);
    final beforeFen = chess.fen;
    if (checksSafety) {
      final check = SafetyCheck.read(beforeFen, from, to, promo: promo);
      if (check != null) {
        final answer = await askSafety!(check);
        if (phase != SessionPhase.playing || chess.fen != beforeFen) return;
        if (answer == SafetyAnswer.back) {
          selectedSquare = null;
          legalTargets = {};
          notifyListeners();
          return;
        }
        if (answer == SafetyAnswer.playAndStop) safetyOff = true;
      }
    }
    final picked = _legalMove(from, to, promo);
    selectedSquare = null;
    legalTargets = {};
    if (picked == null) {
      notifyListeners();
      return;
    }
    final san = chess.move_to_san(picked);
    chess.move(picked);

    // The board first: the piece lands and the move goes out now; the reads
    // behind it follow once the board has been drawn.
    sanMoves = [...sanMoves, san];
    _lastLocalMoveAt = DateTime.now();
    _fenBeforeLocalMove = beforeFen;
    final uci = '$from$to${promo ?? ''}';
    uciMoves = [...uciMoves, uci];
    _analyseAfterFrame();
    notifyListeners();

    try {
      await adapter.playMove(uci);
    } catch (e) {
      chess.load(beforeFen);
      if (sanMoves.isNotEmpty) {
        sanMoves = sanMoves.sublist(0, sanMoves.length - 1);
      }
      if (uciMoves.isNotEmpty) {
        uciMoves = uciMoves.sublist(0, uciMoves.length - 1);
      }
      errorMessage = tr('Move sync failed: {error}', {'error': e});
      _refreshOpeningsAndObjectives();
      notifyListeners();
    }
  }

  ch.Move? _legalMove(String from, String to, String? promo) {
    for (final m in chess.generate_moves()) {
      if (m.fromAlgebraic == from &&
          m.toAlgebraic == to &&
          (m.promotion == null || m.promotion!.name == promo)) {
        return m;
      }
    }
    return null;
  }

  /// The board has moved and the reads behind it (insights, accuracy, book,
  /// objectives, coach) haven't caught up yet.
  bool get analysing => _analysisDue;
  bool _analysisDue = false;

  /// Waits for the moved board to be drawn. Null runs the reads at once
  /// (tests, which draw no frames).
  static Future<void> Function()? afterFrame = _inTest ? null : _nextFrame;

  static final _inTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static Future<void> _nextFrame() => SchedulerBinding.instance.endOfFrame;

  /// Queues [_refreshOpeningsAndObjectives] behind the next frame, so a
  /// move never waits on analysis to show. Moves that land before it runs
  /// share one pass.
  void _analyseAfterFrame() {
    _logClocks();
    final wait = afterFrame;
    if (wait == null) {
      _refreshOpeningsAndObjectives();
      return;
    }
    if (_analysisDue) return;
    _analysisDue = true;
    unawaited(wait().then((_) => _settleAnalysis()));
  }

  /// One entry per position: taken back moves drop theirs, new ones take
  /// the clocks as they read now.
  void _logClocks() {
    final n = uciMoves.length + 1;
    if (_clockLog.length > n) _clockLog.removeRange(n, _clockLog.length);
    while (_clockLog.length < n) {
      _clockLog.add((white: whiteClock, black: blackClock));
    }
    _clockFresh = true;
  }

  /// Runs queued reads now (before anything that needs them).
  void _settleAnalysis() {
    if (!_analysisDue || _disposed) return;
    _refreshOpeningsAndObjectives();
    notifyListeners();
  }

  bool _isPromotion(String from, String to) {
    final piece = chess.get(from);
    if (piece == null || piece.type != ch.Chess.PAWN) return false;
    final rank = to[1];
    return rank == '8' || rank == '1';
  }

  /// Plays a move the player typed (already resolved to one legal move).
  Future<void> playUci(String uci) async {
    if (!isPlayerToMove || uci.length < 4) return;
    await _tryPlayMove(
      uci.substring(0, 2),
      uci.substring(2, 4),
      promotion: uci.length > 4 ? uci.substring(4) : null,
    );
  }

  Future<void> playOpeningCard(OpeningCard card) async {
    if (!isPlayerToMove) return;
    if (card.uci.length < 4) return;
    // Still allowed for study; the trap stays flagged in the objectives.
    if (card.trap?.severity == TrapSeverity.avoid) {
      objectives.activeTrap = card.trap;
    }
    final from = card.uci.substring(0, 2);
    final to = card.uci.substring(2, 4);
    final promo = card.uci.length > 4 ? card.uci[4] : null;
    await _tryPlayMove(from, to, promotion: promo);
  }

  void toggleHighlight(String square) {
    if (highlights.contains(square)) {
      highlights = {...highlights}..remove(square);
    } else {
      highlights = {...highlights, square};
    }
    notifyListeners();
  }

  void beginArrow(String square) {
    arrowStart = square;
  }

  void endArrow(String square) {
    final start = arrowStart;
    arrowStart = null;
    if (start == null || start == square) return;
    arrows = [...arrows, BoardArrow(from: start, to: square)];
    notifyListeners();
  }

  void clearAnnotations() {
    highlights = {};
    arrows = [];
    if (premove != null) {
      premove = null;
      selectedSquare = null;
      legalTargets = {};
    }
    notifyListeners();
  }

  void setKeywordEffect(KeywordBoardEffect effect, {String owner = 'keyword'}) {
    _keywordEffectStack.removeWhere((e) => e.owner == owner);
    _keywordEffectStack.add((owner: owner, effect: effect));
    keywordEffect = effect;
    keywordEffectOwner = owner;
    notifyListeners();
  }

  void clearKeywordEffect({String? owner}) {
    if (owner != null) {
      final before = _keywordEffectStack.length;
      _keywordEffectStack.removeWhere((e) => e.owner == owner);
      if (_keywordEffectStack.length == before && keywordEffectOwner != owner) {
        return;
      }
    } else {
      _keywordEffectStack.clear();
    }
    if (_keywordEffectStack.isEmpty) {
      keywordEffect = null;
      keywordEffectOwner = null;
    } else {
      final top = _keywordEffectStack.last;
      keywordEffect = top.effect;
      keywordEffectOwner = top.owner;
    }
    notifyListeners();
  }

  void _refreshOpeningsAndObjectives() {
    _analysisDue = false;
    KeywordRegistry.perspective = orientationWhite
        ? ch.Color.WHITE
        : ch.Color.BLACK;
    live?.watch(chess.fen);
    analyst?.cancelPending();
    accuracy.update(
      uciMoves,
      playerWhite: orientationWhite,
      bookPlies: _bookPlies(),
    );
    _updateInsights();
    _refine();
    openingCards = openings.nextMoves(
      uciMoves,
      starred: BookStars.instance.paths,
    );
    objectives.refresh(
      chess: chess,
      phase: gamePhase,
      playerIsWhite: orientationWhite,
      uciMoves: uciMoves,
      openings: openings,
    );
    _observeCoach();
  }

  void _observeCoach() {
    if (coach.coach == null && !opponentVoice.active) return;
    final me = orientationWhite ? ch.Color.WHITE : ch.Color.BLACK;
    var castled = false;
    for (final f in 'abcdefgh'.split('')) {
      for (var r = 1; r <= 8; r++) {
        final p = chess.get('$f$r');
        if (p == null || p.color != me) continue;
        if (p.type == ch.Chess.KING) {
          final home = orientationWhite ? 1 : 8;
          castled = r == home && 'abcgh'.contains(f);
        }
      }
    }
    final snapshot = CoachSnapshot(
      plies: uciMoves.length,
      playerWhite: orientationWhite,
      insights: insights,
      grade: playerGrade,
      tasksJustDone: objectives.completedNow.length,
      objectiveTasks: objectives.doneByObjective,
      castled: castled,
      result: gameResult,
    );
    coach.observe(snapshot);
    opponentVoice.observe(snapshot);
  }

  String get fen => chess.fen;

  /// What the coach gets to say at [cue]: checked talking points, best
  /// first. Engine lines feed the points but never reach the coach as moves.
  Future<CoachBrief> coachBrief(CoachCue cue) async {
    final white = orientationWhite;
    final fen = chess.fen;
    final phase = gamePhase;
    final h = objectives.heuristics ?? analyzePosition(ch.Chess()..load(fen));
    final grade = playerGrade;
    final opening = (objectives.currentLine ?? objectives.lastBookLine)?.name;
    final over = gameResult != null;
    final playerToMove = (chess.turn == ch.Color.WHITE) == white;
    final inCheck = chess.in_check;

    if (over) {
      return CoachBrief(
        playerWhite: white,
        phase: phase,
        opening: opening,
        points: [_review()],
      );
    }

    var engine = const EngineView();
    final a = analyst;
    if (a != null) {
      final best = await a.analyse(fen);
      final pass = playerToMove && !inCheck ? passTurn(fen) : null;
      final threat = pass == null
          ? const <EngineLine>[]
          : await a.analyse(
              pass,
              lines: 1,
              time: const Duration(milliseconds: 200),
            );
      engine = EngineView(best: best, threat: threat);
    }

    final points = <CoachPoint>[];
    final lastMine = _lastInsight(mine: true);
    switch (cue) {
      case CoachCue.blunder || CoachCue.mistake:
        final slip = slipPoint(
          fen: fen,
          playerWhite: white,
          insight: lastMine,
          engine: playerToMove ? const EngineView() : engine,
        );
        if (slip != null) points.add(slip);
      case CoachCue.tactic:
        final hit = lastMine?.tactics.firstOrNull;
        if (hit != null) {
          points.add(
            CoachPoint(
              'tactic',
              'The player\'s piece on ${hit.from} just made a '
                  '${hit.kind.en.toLowerCase()} against '
                  '${hit.targets.join(' and ')}.',
              90,
              squares: {hit.from, ...hit.targets},
            ),
          );
        }
      case CoachCue.theirBlunder:
        final loose = BoardScan(fen).loose(!white);
        if (loose.isNotEmpty && playerToMove) {
          points.add(
            const CoachPoint(
              'chance',
              'Their last move left something of theirs short of '
                  'defenders. Count attackers and defenders.',
              90,
            ),
          );
        }
      default:
        break;
    }
    points.addAll(
      coachPoints(
        fen: fen,
        playerWhite: white,
        phase: phase,
        h: h,
        engine: playerToMove ? engine : const EngineView(),
      ),
    );

    final best = engine.best.firstOrNull;
    return CoachBrief(
      playerWhite: white,
      phase: phase,
      opening: opening,
      eval: best != null
          ? evalWords(best.score, playerToMove: playerToMove)
          : grade?.en.toLowerCase(),
      points: points,
    );
  }

  void _saveRecord() {
    final result = gameResult;
    if (result == null || uciMoves.isEmpty || record != null) return;
    final white = orientationWhite;
    final platform = adapter.platform;
    final me = profile?.username ?? 'You';
    final opp = opponentVoice.opponent;
    final spectre = platform.isPractice ? ghost : null;
    final them = platform.isPractice
        ? (spectre != null
              ? '${spectre.name} (ghost)'
              : opp?.title ?? 'Stockfish ${practiceDifficulty.label}')
        : 'Opponent';
    final pgnResult = switch (classifyResult(result, playerWhite: white)) {
      FeedbackIntent.gameDraw => '1/2-1/2',
      FeedbackIntent.gameWin => white ? '1-0' : '0-1',
      FeedbackIntent.gameLose => white ? '0-1' : '1-0',
      _ => '*',
    };
    final san = sanFromUci(uciMoves);
    if (san == null) return;
    if (platform.isPractice &&
        opp != null &&
        classifyResult(result, playerWhite: white) == FeedbackIntent.gameWin) {
      unlockedTier = PracticeProgress.instance.recordWin(opp);
    }
    record = GameRecord(
      id: 'game-${DateTime.now().millisecondsSinceEpoch}',
      playedAt: DateTime.now(),
      white: white ? me : them,
      black: white ? them : me,
      result: pgnResult,
      resultText: result,
      playerWhite: white,
      uci: List.of(uciMoves),
      san: san,
      opening: objectives.lastBookLine?.name,
      event: platform.isPractice
          ? spectre != null
                ? 'Practice · Ghost · ${spectre.site.displayName}'
                : (opp == null
                      ? 'Practice · ${practiceDifficulty.subtitleEn}'
                      : 'Practice · ${opp.tier.label} tier')
          : platform.displayName,
      coach: coach.coach?.title,
      opponent: opp?.name,
      dialogue: _dialogue(),
      grades: [for (var i = 0; i < uciMoves.length; i++) insights[i]?.grade],
      tactics: [
        for (var i = 0; i < uciMoves.length; i++)
          insights[i]?.tactics.firstOrNull?.kind,
      ],
      clocks: _recordClocks(),
      review: _recordReview(),
    );
    unawaited(history.save(record!));
  }

  /// The clock log trimmed to the game, or nothing for an untimed one.
  List<ClockPair> _recordClocks() {
    _logClocks();
    final log = _clockLog.take(uciMoves.length + 1).toList();
    final digit = RegExp(r'\d');
    final timed = log.any(
      (c) => c.white.contains(digit) || c.black.contains(digit),
    );
    return timed ? log : const [];
  }

  /// The coach's final line plus the takeaway, as it reads on the results.
  String? _recordReview() {
    final line = coach.current;
    final ending =
        line != null &&
        (line.cue == CoachCue.win ||
            line.cue == CoachCue.loss ||
            line.cue == CoachCue.draw);
    final parts = [
      if (ending && !coach.thinking) line.text,
      if (coach.review?.text case final t? when t.isNotEmpty) t,
    ];
    return parts.isEmpty ? null : parts.join('\n');
  }

  /// Everything the coach said, for playback. Empty without a coach.
  List<SpokenLine> _dialogue() {
    final lines = [
      if (coach.coach != null)
        for (final l in coach.history) SpokenLine(l.ply, l.text),
      if (opponentVoice.active)
        for (final l in opponentVoice.history)
          SpokenLine(l.ply, l.text, speaker: Speaker.opponent),
    ];
    // Stable by ply: at the same ply the opponent speaks first.
    final order = lines.indexed.toList()
      ..sort((a, b) {
        final byPly = a.$2.ply.compareTo(b.$2.ply);
        if (byPly != 0) return byPly;
        if (a.$2.speaker != b.$2.speaker) {
          return a.$2.speaker == Speaker.opponent ? -1 : 1;
        }
        return a.$1.compareTo(b.$1);
      });
    return [for (final (_, l) in order) l];
  }

  void _onCoachForRecord() {
    final saved = record;
    if (saved == null) return;
    final review = _recordReview() ?? saved.review;
    final dialogue = _dialogue();
    if (review == saved.review && listEquals(dialogue, saved.dialogue)) return;
    record = saved.copyWith(review: review, dialogue: dialogue);
    unawaited(history.save(record!));
  }

  MoveInsight? _lastInsight({required bool mine}) {
    for (var i = uciMoves.length - 1; i >= 0; i--) {
      final ins = insights[i];
      if (ins != null && ins.byWhite == (orientationWhite == mine)) return ins;
    }
    return null;
  }

  CoachPoint _review() {
    final white = orientationWhite;
    final reads = objectives.readTally;
    return gameReview(
      mine: [
        for (final e in insights.entries)
          if (e.value.byWhite == white) (e.key, e.value),
      ]..sort((a, b) => a.$1.compareTo(b.$1)),
      readsMade: reads.made,
      readsAgreed: reads.agreed,
      tasksDone: objectives.tasksDone,
      uciMoves: uciMoves,
    );
  }

  /// Analyses the newest one or two plies (a fresh move plus the reply that
  /// may have arrived with it). Older plies keep their earlier verdicts.
  void _updateEval() {
    final fen = chess.fen;
    if (fen == _evalFen) return;
    _evalFen = fen;
    positionEval = evaluateFen(fen);
  }

  /// Plies from the start that are all known opening theory. Once the game
  /// leaves the book the count is settled, so later moves don't rescan it.
  int _bookPlies() {
    final was = _bookFor;
    var n = 0;
    if (was != null &&
        was.moves.length <= uciMoves.length &&
        listEquals(was.moves, uciMoves.sublist(0, was.moves.length))) {
      if (was.plies < was.moves.length) return was.plies;
      n = was.plies;
    }
    n = _bookFrom(n);
    _bookFor = (moves: List.of(uciMoves), plies: n);
    return n;
  }

  ({List<String> moves, int plies})? _bookFor;

  int _bookFrom(int start) {
    var n = start;
    while (n < uciMoves.length &&
        openings
            .nextMoves(uciMoves.sublist(0, n))
            .any((c) => c.uci == uciMoves[n] && c.isBook)) {
      n++;
    }
    return n;
  }

  void _onLive() {
    if (_disposed) return;
    final score = accuracy.tracker?.score;
    accuracy.refresh();
    if (_refine() || accuracy.tracker?.score != score) notifyListeners();
  }

  /// Regrades moves whose positions the live search has reached. True when
  /// a grade changed.
  bool _refine() {
    final l = live;
    if (l == null) return false;
    final fens = accuracy.fens;
    var changed = false;
    for (final MapEntry(key: i, value: quick) in _quick.entries) {
      if (i + 1 >= fens.length) continue;
      final before = l.evalOf(fens[i]);
      final after = l.evalOf(fens[i + 1]);
      if (before == null || after == null) continue;
      final next = quick.withEngine(
        before: before.white,
        after: after.white,
        depth: math.min(before.depth, after.depth),
      );
      final was = insights[i];
      if (was != null &&
          was.grade == next.grade &&
          was.depth == next.depth &&
          was.note == next.note) {
        continue;
      }
      insights[i] = next;
      changed = true;
    }
    return changed;
  }

  void _updateInsights() {
    _updateEval();
    insights.removeWhere(
      (i, v) => i >= uciMoves.length || v.uci != uciMoves[i],
    );
    _quick.removeWhere((i, _) => !insights.containsKey(i));
    if (uciMoves.isEmpty) return;
    final start = uciMoves.length > 2 ? uciMoves.length - 2 : 0;
    var missing = false;
    for (var i = start; i < uciMoves.length; i++) {
      if (!insights.containsKey(i)) missing = true;
    }
    if (!missing) return;

    final fens = accuracy.fens;
    for (var i = start; i < uciMoves.length && i + 1 < fens.length; i++) {
      final uci = uciMoves[i];
      if (insights.containsKey(i)) continue;
      final book = openings
          .nextMoves(uciMoves.sublist(0, i))
          .any((c) => c.uci == uci && c.isBook);
      final quick = analyzeMove(
        fens[i],
        uci,
        inBook: book,
        previousUci: i > 0 ? uciMoves[i - 1] : null,
      );
      _quick[i] = quick;
      insights[i] = live == null ? quick : quick.withDepth(0);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _longThink?.cancel();
    live?.removeListener(_onLive);
    live?.dispose();
    objectives.removeListener(notifyListeners);
    coach.removeListener(notifyListeners);
    coach.removeListener(_onCoachForRecord);
    opponentVoice.removeListener(notifyListeners);
    opponentVoice.removeListener(_onCoachForRecord);
    opponentVoice.dispose();
    coach.dispose();
    unawaited(analyst?.dispose());
    BookStars.instance.removeListener(_onStars);
    objectives.dispose();
    _sub?.cancel();
    super.dispose();
  }
}
