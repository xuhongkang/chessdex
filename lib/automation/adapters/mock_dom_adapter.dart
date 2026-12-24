import 'dart:async';
import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/engine/chess_engine.dart';
import 'package:chessdex/engine/engine_factory.dart';
import 'package:chessdex/engine/practice_difficulty.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Offline practice opponent powered by a local Stockfish (UCI Elo tiers).
class MockDomAdapter implements ChessPlatformAdapter {
  MockDomAdapter({
    ChessEngine? engine,
    this.replyDelay = const Duration(milliseconds: 200),
  }) : _engine = engine ?? createPracticeEngine(),
       pack = SelectorPack(
         version: 1,
         platform: 'practice',
         baseUrl: 'practice://local',
         loginUrl: 'practice://local',
         lobbyUrl: 'practice://local',
         selectors: const {},
         timeControls: [
           TimeControlOption(
             id: 'unlimited',
             label: tr('Unlimited'),
             minutes: 0,
             increment: 0,
             category: 'unlimited',
           ),
           const TimeControlOption(
             id: '1+0',
             label: '1+0',
             minutes: 1,
             increment: 0,
             category: 'bullet',
           ),
           const TimeControlOption(
             id: '3+2',
             label: '3+2',
             minutes: 3,
             increment: 2,
             category: 'blitz',
           ),
           const TimeControlOption(
             id: '5+0',
             label: '5+0',
             minutes: 5,
             increment: 0,
             category: 'blitz',
           ),
           const TimeControlOption(
             id: '10+0',
             label: '10+0',
             minutes: 10,
             increment: 0,
             category: 'rapid',
           ),
           const TimeControlOption(
             id: '15+0',
             label: '15+0',
             minutes: 15,
             increment: 0,
             category: 'rapid',
           ),
           const TimeControlOption(
             id: '15+10',
             label: '15+10',
             minutes: 15,
             increment: 10,
             category: 'rapid',
           ),
           const TimeControlOption(
             id: '30+0',
             label: '30+0',
             minutes: 30,
             increment: 0,
             category: 'classical',
           ),
           const TimeControlOption(
             id: '30+20',
             label: '30+20',
             minutes: 30,
             increment: 20,
             category: 'classical',
           ),
           const TimeControlOption(
             id: '60+0',
             label: '60+0',
             minutes: 60,
             increment: 0,
             category: 'classical',
           ),
           const TimeControlOption(
             id: '60+30',
             label: '60+30',
             minutes: 60,
             increment: 30,
             category: 'classical',
           ),
         ],
       );

  /// Artificial pause before showing the engine reply (0 in tests).
  final Duration replyDelay;

  final ChessEngine _engine;
  PracticeDifficulty difficulty = PracticeDifficulty.club;

  @override
  ChessPlatform get platform => ChessPlatform.practice;

  @override
  final SelectorPack pack;

  // sync: true so MatchFound/clocks aren't delayed a microtask past await seek().
  final _controller = StreamController<MatchEvent>.broadcast(sync: true);
  final _chess = ch.Chess();

  TimeControlOption? _tc;
  int _whiteMs = 0;
  int _blackMs = 0;
  bool _unlimited = false;
  bool _playing = false;
  bool _engineThinking = false;
  int? _thinkingGen;
  Timer? _clockTimer;
  Timer? _thinkWatchdog;
  DateTime? _lastTick;
  int _replyGen = 0;
  bool _engineStarted = false;

  bool get engineThinking => _engineThinking;

  /// When the player's clock started for the move they're on.
  DateTime? _turnStartedAt;
  Duration _lastPlayerThink = Duration.zero;
  Duration _thinkTarget = Duration.zero;

  /// How long the opponent means to think on the current reply.
  Duration get thinkTarget => _thinkTarget;

  /// Wall-clock ceiling for one engine search (it normally uses less).
  Duration get _replyBudget => _thinkTarget + const Duration(seconds: 4);

  /// Fast time controls keep replies short: a 40th of the base time.
  Duration? get _clockCap {
    final tc = _tc;
    if (_unlimited || tc == null) return null;
    final ms = tc.minutes * 60 * 1000 ~/ 40;
    return Duration(milliseconds: ms < 1000 ? 1000 : ms);
  }

  @override
  Stream<MatchEvent> events() => _controller.stream;

  void _emit(MatchEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  void setDifficulty(PracticeDifficulty value, {int? elo}) {
    difficulty = value;
    this.elo = elo;
  }

  /// Exact engine rating for the picked opponent (see [PracticeOpponent]).
  int? elo;

  /// The opponent's own opening moves, played before the engine is asked.
  OpeningTree? book;

  /// The opponent's own pace, instead of [PracticeDifficulty.thinkTimeFor].
  Duration Function(math.Random rng, {Duration? cap})? pace;

  final _rng = math.Random();

  Future<void> _ensureEngine() async {
    if (_engineStarted) return;
    await _engine.start();
    await _engine.setDifficulty(difficulty, elo: elo);
    _engineStarted = true;
  }

  @override
  Future<void> attach() async {
    try {
      await _ensureEngine();
    } catch (e) {
      _emit(AdapterErrorEvent(code: 'engine_missing', message: '$e'));
    }
  }

  @override
  Future<AuthResult> signIn({
    required String user,
    required String pass,
  }) async {
    return AuthResult(success: true, username: user.isEmpty ? 'You' : user);
  }

  @override
  Future<PlayerProfile> readProfile() async {
    return const PlayerProfile(username: 'You');
  }

  @override
  List<TimeControlOption> timeControls() => pack.timeControls;

  @override
  Future<void> seek(TimeControlOption tc) async {
    try {
      await _ensureEngine();
      await _engine.setDifficulty(difficulty, elo: elo);
    } catch (e) {
      _emit(AdapterErrorEvent(code: 'engine_missing', message: '$e'));
      return;
    }

    _tc = tc;
    _unlimited = tc.category == 'unlimited' || tc.minutes <= 0;
    _stopClock();
    _clearThinking();
    _replyGen++;
    _playing = false;
    _emit(const SearchingEvent());

    _resetBoard();
    if (_unlimited) {
      _whiteMs = 0;
      _blackMs = 0;
    } else {
      _whiteMs = tc.minutes * 60 * 1000;
      _blackMs = tc.minutes * 60 * 1000;
    }
    _playing = true;
    _turnStartedAt = DateTime.now();
    _lastPlayerThink = Duration.zero;
    _emit(const MatchFoundEvent(url: 'practice://local'));
    _emitClocks();
    if (!_unlimited) _startClock();
  }

  @override
  Future<void> cancelSeek() async {
    _playing = false;
    _clearThinking();
    _stopClock();
    _emit(const SeekCancelledEvent());
  }

  Future<void> _supersedeInflightReply() async {
    _replyGen++;
    _clearThinking();
    try {
      await _engine.cancelSearch().timeout(const Duration(milliseconds: 600));
    } catch (_) {}
  }

  void _setThinking(int gen) {
    _thinkWatchdog?.cancel();
    _thinkingGen = gen;
    _engineThinking = true;
    _emit(const OpponentThinkingEvent(thinking: true));
    // Absolute UI safety net — never leave the spinner on.
    _thinkWatchdog = Timer(_replyBudget + const Duration(seconds: 8), () {
      if (_thinkingGen == gen) {
        _clearThinking();
        if (_playing &&
            !_gameOver &&
            _chess.turn == ch.Color.BLACK &&
            gen == _replyGen) {
          _playSafeFallback();
        }
      }
    });
  }

  void _clearThinking({int? onlyGen}) {
    if (onlyGen != null && _thinkingGen != onlyGen) return;
    _thinkWatchdog?.cancel();
    _thinkWatchdog = null;
    _thinkingGen = null;
    if (_engineThinking) {
      _engineThinking = false;
      _emit(const OpponentThinkingEvent(thinking: false));
    }
  }

  @override
  Future<void> playMove(String uci) async {
    if (!_playing) return;

    // Never block the player's move on a stuck search — cancel and proceed.
    if (_engineThinking) {
      await _supersedeInflightReply();
    }

    if (uci.length < 4) {
      throw StateError('Invalid UCI: $uci');
    }

    if (!_applyUci(uci)) {
      throw StateError('Illegal move: $uci');
    }
    final started = _turnStartedAt;
    _lastPlayerThink = started == null
        ? Duration.zero
        : DateTime.now().difference(started);

    _creditIncrement(movedWhite: _chess.turn == ch.Color.BLACK);
    _emitMoves();
    _emitClocks();

    if (_gameOver) {
      _finishGame();
      return;
    }

    final gen = ++_replyGen;
    // ignore: unawaited_futures
    _replyAsOpponent(gen);
  }

  Future<void> _replyAsOpponent(int gen) async {
    if (replyDelay > Duration.zero) {
      await Future<void>.delayed(replyDelay);
    }
    if (gen != _replyGen || !_playing || _controller.isClosed) return;
    if (_chess.turn != ch.Color.BLACK) return;

    _thinkTarget =
        pace?.call(_rng, cap: _clockCap) ??
        difficulty.thinkTimeFor(_lastPlayerThink, cap: _clockCap);
    final started = DateTime.now();
    _setThinking(gen);

    try {
      final fen = _chess.fen;
      final uciMoves = _historyUci();
      final booked = book?.pick(uciMoves, _rng);
      var best =
          booked ?? await _search(fen, uciMoves, _thinkTarget, _replyBudget);
      if (gen != _replyGen || !_playing) return;
      // One short retry before anything else: a stalled first search
      // (cold engine, slow disk) shouldn't hand the game a weak move.
      best ??= await _search(
        fen,
        uciMoves,
        const Duration(milliseconds: 600),
        const Duration(seconds: 4),
      );
      if (gen != _replyGen || !_playing) return;

      // Shallow searches answer instantly; pace them like a person.
      if (replyDelay > Duration.zero) {
        final left = _thinkTarget - DateTime.now().difference(started);
        if (left > Duration.zero) await Future<void>.delayed(left);
        if (gen != _replyGen || !_playing) return;
      }

      if (best == null || !_applyUci(best)) {
        _playSafeFallback();
        return;
      }
      _turnStartedAt = DateTime.now();
      _creditIncrement(movedWhite: false);
      _emitMoves();
      _emitClocks();

      if (_gameOver) {
        _finishGame();
      }
    } finally {
      if (_playing &&
          gen == _replyGen &&
          !_gameOver &&
          _chess.turn == ch.Color.BLACK) {
        _playSafeFallback();
      }
      _clearThinking(onlyGen: gen);
      _emitClocks();
    }
  }

  List<String> _historyUci() => List.of(_ucis);

  /// The engine's move, or null when it errors or runs past [limit].
  Future<String?> _search(
    String fen,
    List<String> uciMoves,
    Duration moveTime,
    Duration limit,
  ) async {
    try {
      return await _engine
          .bestMove(
            fen: fen,
            uciMoves: uciMoves,
            difficulty: difficulty,
            moveTime: moveTime,
          )
          .timeout(limit);
    } catch (_) {
      // Cancel the wedged search so the next one isn't queued behind it.
      try {
        await _engine.cancelSearch().timeout(const Duration(milliseconds: 800));
      } catch (_) {}
      return null;
    }
  }

  /// Plays [uci], keeping the move lists and position counts as it goes
  /// (the chess package rebuilds both from the whole game on every ask).
  bool _applyUci(String uci) {
    if (uci.length < 4) return false;
    final from = uci.substring(0, 2);
    final to = uci.substring(2, 4);
    final promo = uci.length > 4 ? uci[4] : null;
    for (final m in _chess.generate_moves()) {
      if (m.fromAlgebraic != from ||
          m.toAlgebraic != to ||
          (m.promotion != null && m.promotion!.name != promo)) {
        continue;
      }
      final san = _chess.move_to_san(m);
      _chess.move(m);
      _sans.add(san);
      _ucis.add('$from$to${m.promotion?.name ?? ''}');
      final key = _positionKey;
      _seen[key] = (_seen[key] ?? 0) + 1;
      return true;
    }
    return false;
  }

  final _sans = <String>[];
  final _ucis = <String>[];
  final _seen = <String, int>{};

  String get _positionKey => _chess.fen.split(' ').take(4).join(' ');

  void _resetBoard() {
    _chess.reset();
    _sans.clear();
    _ucis.clear();
    _seen
      ..clear()
      ..[_positionKey] = 1;
  }

  /// Mate, stalemate, dead material, the fifty-move rule or a threefold
  /// repetition.
  bool get _gameOver =>
      _chess.generate_moves().isEmpty ||
      _chess.insufficient_material ||
      _chess.half_moves >= 100 ||
      (_seen[_positionKey] ?? 0) >= 3;

  /// Last resort when the engine can't answer: mate if there is one,
  /// otherwise the move that wins the most material without leaving a
  /// piece to be taken. Never a blind first-legal-move.
  void _playSafeFallback() {
    if (!_playing || _chess.turn != ch.Color.BLACK) return;
    final pick = safestMove(_chess.fen);
    if (pick == null || !_applyUci(pick)) {
      _finishGame();
      return;
    }
    _turnStartedAt = DateTime.now();
    _creditIncrement(movedWhite: false);
    _emitMoves();
    _emitClocks();
    if (_gameOver) _finishGame();
  }

  void _creditIncrement({required bool movedWhite}) {
    if (_unlimited) return;
    final inc = (_tc?.increment ?? 0) * 1000;
    if (inc <= 0) return;
    if (movedWhite) {
      _whiteMs += inc;
    } else {
      _blackMs += inc;
    }
  }

  void _emitMoves() {
    _emit(
      MovesEvent(
        moves: List.of(_sans),
        uciMoves: List.of(_ucis),
        fen: _chess.fen,
        url: 'practice://local',
      ),
    );
  }

  void _emitClocks() {
    if (_unlimited) {
      _emit(const ClocksEvent(white: '∞', black: '∞'));
      return;
    }
    _emit(ClocksEvent(white: _formatMs(_whiteMs), black: _formatMs(_blackMs)));
  }

  String _formatMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 99 * 60);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  void _startClock() {
    _stopClock();
    if (_unlimited) return;
    _lastTick = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!_playing || _unlimited) return;
      // Pause while the engine thinks so the player isn't punished for AI latency.
      if (_engineThinking) {
        _lastTick = DateTime.now();
        return;
      }
      final now = DateTime.now();
      final last = _lastTick ?? now;
      final delta = now.difference(last).inMilliseconds;
      _lastTick = now;
      if (delta <= 0) return;

      if (_chess.turn == ch.Color.WHITE) {
        _whiteMs = (_whiteMs - delta).clamp(0, 24 * 60 * 60 * 1000);
        if (_whiteMs <= 0) {
          _playing = false;
          _stopClock();
          _emitClocks();
          _emit(const GameOverEvent(result: 'Black wins on time'));
          return;
        }
      } else {
        _blackMs = (_blackMs - delta).clamp(0, 24 * 60 * 60 * 1000);
        if (_blackMs <= 0) {
          _playing = false;
          _stopClock();
          _emitClocks();
          _emit(const GameOverEvent(result: 'White wins on time'));
          return;
        }
      }
      _emitClocks();
    });
  }

  void _stopClock() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _lastTick = null;
  }

  void _finishGame() {
    _playing = false;
    _clearThinking();
    _stopClock();
    final result = _chess.in_checkmate
        ? (_chess.turn == ch.Color.WHITE
              ? 'Black wins by checkmate'
              : 'White wins by checkmate')
        : _chess.in_stalemate
        ? 'Draw by stalemate'
        : 'Draw';
    _emit(GameOverEvent(result: result));
  }

  @override
  Future<void> resign() async {
    if (!_playing) return;
    _playing = false;
    _replyGen++;
    _clearThinking();
    _stopClock();
    try {
      await _engine.cancelSearch();
    } catch (_) {}
    _emit(const GameOverEvent(result: 'You resigned'));
  }

  @override
  @override
  Future<void> offerDraw() async {
    if (!_playing) return;
    _playing = false;
    _replyGen++;
    _clearThinking();
    _stopClock();
    try {
      await _engine.cancelSearch();
    } catch (_) {}
    _emit(const GameOverEvent(result: 'Draw by agreement'));
  }

  @override
  Future<void> dispose() async {
    _playing = false;
    _replyGen++;
    _clearThinking();
    _stopClock();
    await _engine.dispose();
    await _controller.close();
  }
}

/// A sound move without search: mate in one if there is one, otherwise the
/// best material trade after the reply's best capture. Null when no moves.
String? safestMove(String fen) {
  final board = ch.Chess()..load(fen);
  final white = board.turn == ch.Color.WHITE;
  String? best;
  var bestScore = -1 << 30;
  for (final m in board.moves({'verbose': true})) {
    if (m is! Map) continue;
    final uci = '${m['from']}${m['to']}${m['promotion'] ?? ''}';
    final after = ch.Chess()..load(fen);
    if (!after.move(m)) continue;
    if (after.in_checkmate) return uci;
    final captured = m['captured']?.toString();
    var score = captured == null ? 0 : BoardScan.value(captured) * 10;
    if (m['promotion'] != null) score += 80;
    final scan = BoardScan(after.fen);
    var risk = 0;
    for (final sq in scan.loose(white, pawns: true)) {
      final lost = scan.see(sq, !white);
      if (lost > risk) risk = lost;
    }
    score -= risk * 10;
    if (after.in_draw) score -= 5;
    if (after.in_check) score += 1;
    if (score > bestScore) {
      bestScore = score;
      best = uci;
    }
  }
  return best;
}
