import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:stockfish/stockfish.dart';

import 'package:chessdex/engine/chess_engine.dart';
import 'package:chessdex/engine/human_move_picker.dart';
import 'package:chessdex/engine/maia/maia_policy.dart';
import 'package:chessdex/engine/practice_difficulty.dart';

/// In-process Stockfish via the official Flutter FFI plugin (iOS / Android).
///
/// Ships inside the app binary — no separate install.
class StockfishFfiEngine implements ChessEngine {
  Stockfish? _stockfish;
  StreamSubscription<String>? _sub;
  StreamController<String> _lines = StreamController<String>.broadcast();
  bool _ready = false;
  PracticeDifficulty? _difficulty;
  Future<void> _queue = Future<void>.value();
  Completer<String>? _inflight;
  int _searchEpoch = 0;

  @override
  Future<void> start() async {
    if (_ready) return;
    final engine = Stockfish();
    _stockfish = engine;
    if (_lines.isClosed) {
      _lines = StreamController<String>.broadcast();
    }
    _sub = engine.stdout.listen(_lines.add);

    final ready = Completer<void>();
    void listener() {
      if (engine.state.value == StockfishState.ready && !ready.isCompleted) {
        ready.complete();
      }
    }

    engine.state.addListener(listener);
    try {
      await ready.future.timeout(const Duration(seconds: 12));
    } finally {
      engine.state.removeListener(listener);
    }

    _write('uci');
    await _waitFor((l) => l == 'uciok', timeout: const Duration(seconds: 8));
    _write('setoption name Threads value 1');
    _write('setoption name Hash value 64');
    _write('setoption name Ponder value false');
    _write('isready');
    await _waitFor((l) => l == 'readyok', timeout: const Duration(seconds: 8));
    _ready = true;
  }

  @override
  Future<void> setDifficulty(PracticeDifficulty difficulty, {int? elo}) async {
    await _ensureReady();
    _difficulty = difficulty;
    _elo = elo;
    await _applyDifficulty(difficulty);
  }

  int? _elo;
  final _rng = math.Random();

  HumanStyle get _style => HumanStyle.forElo(_elo ?? _difficulty?.elo ?? 1500);

  /// Full strength with several lines scored; [playHumanMove] plays the
  /// rating (Stockfish's own limiter blunders in runs in sharp positions).
  Future<void> _applyDifficulty(PracticeDifficulty difficulty) async {
    _write('setoption name UCI_LimitStrength value false');
    _write('setoption name Skill Level value 20');
    _write('setoption name MultiPV value ${_style.multiPv}');
    _write('isready');
    await _waitFor((l) => l == 'readyok', timeout: const Duration(seconds: 5));
  }

  @override
  Future<String> bestMove({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    Duration? moveTime,
  }) {
    final done = Completer<String>();
    final epoch = _searchEpoch;
    _queue = _queue.catchError((_) {}).then((_) async {
      if (epoch != _searchEpoch) {
        done.completeError(StateError('search cancelled'));
        return;
      }
      _inflight = done;
      try {
        final move = await _bestMoveLocked(
          fen: fen,
          uciMoves: uciMoves,
          difficulty: difficulty,
          moveTime: moveTime,
          epoch: epoch,
        );
        if (!done.isCompleted) done.complete(move);
      } catch (e, st) {
        if (!done.isCompleted) done.completeError(e, st);
      } finally {
        if (identical(_inflight, done)) _inflight = null;
      }
    });
    return done.future;
  }

  Future<String> _bestMoveLocked({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    required int epoch,
    Duration? moveTime,
  }) async {
    await _ensureReady();
    if (epoch != _searchEpoch) throw StateError('search cancelled');
    if (_difficulty != difficulty) {
      _difficulty = difficulty;
      await _applyDifficulty(difficulty);
    }
    if (epoch != _searchEpoch) throw StateError('search cancelled');

    // FEN avoids startpos+moves desync (same fix as the process engine).
    _write('position fen $fen');

    final ms = (moveTime ?? difficulty.moveTime).inMilliseconds.clamp(
      100,
      20000,
    );
    final elo = _elo ?? difficulty.elo;
    final maia = await MaiaService.instance.forElo(elo);
    final move = await playHumanMove(
      style: _style,
      rng: _rng,
      moveTime: ms,
      last: uciMoves.lastOrNull,
      propose: maia == null ? null : () => maia.moves(fen, elo: elo),
      search: (go) async {
        if (epoch != _searchEpoch) throw StateError('search cancelled');
        final lines = MultiPvCollector();
        final sub = _lines.stream.listen(lines.add);
        try {
          final bestFuture = _waitFor(
            (l) => l.startsWith('bestmove '),
            timeout: Duration(milliseconds: ms + 2500),
          );
          _write(go);
          final line = await bestFuture;
          if (epoch != _searchEpoch) throw StateError('search cancelled');
          final parts = line.split(RegExp(r'\s+'));
          final best = parts.length < 2 || parts[1] == '(none)'
              ? null
              : parts[1];
          return (lines: lines.candidates, best: best);
        } on TimeoutException {
          try {
            _write('stop');
          } catch (_) {}
          rethrow;
        } finally {
          await sub.cancel();
        }
      },
    );
    if (move == null) throw StateError('Stockfish returned no move');
    return move;
  }

  @override
  Future<void> cancelSearch() async {
    _searchEpoch++;
    final pending = _inflight;
    _inflight = null;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(StateError('search cancelled'));
    }
    _queue = Future<void>.value();
    try {
      _write('stop');
    } catch (_) {}
  }

  Future<void> _ensureReady() async {
    if (!_ready) await start();
  }

  void _write(String command) {
    final engine = _stockfish;
    if (engine == null) throw StateError('Stockfish FFI not started');
    debugPrint('SF >> $command');
    engine.stdin = command;
  }

  Future<String> _waitFor(
    bool Function(String line) predicate, {
    required Duration timeout,
  }) async {
    final completer = Completer<String>();
    late StreamSubscription<String> sub;
    sub = _lines.stream.listen((line) {
      debugPrint('SF << $line');
      if (predicate(line) && !completer.isCompleted) {
        completer.complete(line);
      }
    });
    try {
      return await completer.future.timeout(timeout);
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> dispose() async {
    _searchEpoch++;
    _ready = false;
    try {
      _write('quit');
    } catch (_) {}
    await _sub?.cancel();
    _sub = null;
    try {
      _stockfish?.dispose();
    } catch (e) {
      debugPrint('StockfishFfiEngine dispose: $e');
    }
    _stockfish = null;
    if (!_lines.isClosed) await _lines.close();
  }
}
