import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/engine/chess_engine.dart';
import 'package:chessdex/engine/human_move_picker.dart';
import 'package:chessdex/engine/maia/maia_policy.dart';
import 'package:chessdex/engine/practice_difficulty.dart';
import 'package:chessdex/engine/stockfish_installer.dart';

/// Stockfish over UCI stdin/stdout using a binary installed into app support.
class StockfishEngine implements ChessEngine {
  StockfishEngine({String? binaryPath}) : _binaryPathOverride = binaryPath;

  final String? _binaryPathOverride;
  Process? _process;
  StreamSubscription<String>? _stdoutSub;
  StreamController<String> _lines = StreamController<String>.broadcast(
    sync: true,
  );
  final List<String> _log = <String>[];
  bool _ready = false;
  PracticeDifficulty? _difficulty;
  Future<void> _queue = Future<void>.value();
  Completer<String>? _inflight;
  int _searchEpoch = 0;

  void _record(String direction, String line) {
    final entry = '${DateTime.now().toIso8601String()} $direction $line';
    _log.add(entry);
    if (_log.length > 400) {
      _log.removeRange(0, _log.length - 400);
    }
    debugPrint('SF $direction $line');
  }

  Future<void> _dumpLog(String reason) async {
    debugPrint('Stockfish hang/error ($reason). Last UCI traffic:');
    for (final line in _log) {
      debugPrint(line);
    }
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'stockfish_uci.log'));
      await file.writeAsString('${_log.join('\n')}\n');
      debugPrint('Wrote UCI log to ${file.path}');
    } catch (e) {
      debugPrint('Could not write UCI log: $e');
    }
  }

  @override
  Future<void> start() async {
    if (_process != null && _ready) return;
    await _killProcess();
    if (_lines.isClosed) {
      _lines = StreamController<String>.broadcast(sync: true);
    }

    String path;
    try {
      path = _binaryPathOverride ?? await StockfishInstaller.resolveInstalled();
    } catch (e) {
      throw StateError('$e');
    }

    try {
      _process = await Process.start(
        path,
        const [],
        workingDirectory: File(path).parent.path,
        mode: ProcessStartMode.normal,
      );
    } on ProcessException catch (e) {
      throw StateError('Failed to launch Stockfish at $path (${e.message}).');
    }

    _stdoutSub = _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            _record('<<', line);
            if (!_lines.isClosed) _lines.add(line);
          },
          onError: (Object e) {
            debugPrint('Stockfish stdout error: $e');
          },
        );
    _process!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => debugPrint('Stockfish stderr: $line'));

    _process!.exitCode.then((code) {
      debugPrint('Stockfish exited with $code');
      _ready = false;
      _process = null;
    });

    await _sendAndWait('uci', (l) => l == 'uciok');
    await _send('setoption name Threads value 1');
    await _send('setoption name Hash value 128');
    await _send('setoption name Ponder value false');
    await _sendAndWait('isready', (l) => l == 'readyok');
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
    await _send('setoption name UCI_LimitStrength value false');
    await _send('setoption name Skill Level value 20');
    await _send('setoption name MultiPV value ${_style.multiPv}');
    await _sendAndWait('isready', (l) => l == 'readyok');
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
    // Keep the FIFO chain alive even when a search errors.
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

  @override
  Future<void> cancelSearch() async {
    _searchEpoch++;
    final pending = _inflight;
    _inflight = null;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(StateError('search cancelled'));
    }
    // Unblock the queue for the next caller.
    _queue = Future<void>.value();
    try {
      await _recoverAfterHang();
    } catch (e) {
      debugPrint('cancelSearch recover: $e');
      _ready = false;
    }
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
    try {
      if (_difficulty != difficulty) {
        _difficulty = difficulty;
        await _applyDifficulty(difficulty);
      }
      if (epoch != _searchEpoch) throw StateError('search cancelled');

      // Prefer the live FEN so we never desync from startpos+moves history.
      await _send('position fen $fen');
      if (epoch != _searchEpoch) throw StateError('search cancelled');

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
          final String line;
          try {
            // Engine-side ceiling: movetime + small grace, never multi-minute.
            line = await _sendAndWait(
              go,
              (l) => l.startsWith('bestmove '),
              timeout: Duration(milliseconds: ms + 2500),
            );
          } finally {
            await sub.cancel();
          }
          if (epoch != _searchEpoch) throw StateError('search cancelled');
          final parts = line.split(RegExp(r'\s+'));
          final best = parts.length < 2 || parts[1] == '(none)'
              ? null
              : parts[1];
          return (lines: lines.candidates, best: best);
        },
      );
      if (move == null) throw StateError('Stockfish returned no move');
      return move;
    } on TimeoutException catch (e) {
      await _dumpLog('bestMove timeout: $e');
      await _recoverAfterHang();
      rethrow;
    } catch (e) {
      if (e is StateError && e.message == 'search cancelled') rethrow;
      await _dumpLog('bestMove error: $e');
      rethrow;
    }
  }

  Future<void> _drainBestmove(Duration timeout) async {
    try {
      await _waitFor((l) => l.startsWith('bestmove '), timeout: timeout);
    } catch (_) {}
  }

  Future<void> _recoverAfterHang() async {
    try {
      await _send('stop');
      await _drainBestmove(const Duration(milliseconds: 400));
    } catch (_) {}
    // Hard restart — soft isready after a stuck search is unreliable.
    _ready = false;
    await start();
    final d = _difficulty;
    if (d != null) {
      await _applyDifficulty(d);
    }
  }

  Future<void> _ensureReady() async {
    if (!_ready || _process == null) {
      await start();
    }
  }

  Future<void> _send(String command) async {
    final proc = _process;
    if (proc == null) throw StateError('Stockfish not started');
    _record('>>', command);
    proc.stdin.writeln(command);
    // A blocked pipe used to hang forever here — bound the flush.
    try {
      await proc.stdin.flush().timeout(const Duration(milliseconds: 800));
    } on TimeoutException {
      throw TimeoutException('stdin flush blocked');
    }
  }

  Future<String> _sendAndWait(
    String command,
    bool Function(String line) predicate, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final future = _waitFor(predicate, timeout: timeout);
    await _send(command);
    return future;
  }

  Future<String> _waitFor(
    bool Function(String line) predicate, {
    required Duration timeout,
  }) async {
    final completer = Completer<String>();
    late StreamSubscription<String> sub;
    sub = _lines.stream.listen((line) {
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

  Future<void> _killProcess() async {
    _ready = false;
    await _stdoutSub?.cancel();
    _stdoutSub = null;
    try {
      _process?.kill();
    } catch (_) {}
    _process = null;
  }

  @override
  Future<void> dispose() async {
    _searchEpoch++;
    try {
      await _send('quit');
    } catch (_) {}
    await _killProcess();
    if (!_lines.isClosed) await _lines.close();
  }
}

/// Deterministic engine for unit tests.
class ScriptedEngine implements ChessEngine {
  ScriptedEngine(this._pick);
  final String Function(String fen) _pick;

  @override
  Future<void> start() async {}

  @override
  Future<void> setDifficulty(PracticeDifficulty difficulty, {int? elo}) async {}

  @override
  Future<String> bestMove({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    Duration? moveTime,
  }) async {
    return _pick(fen);
  }

  @override
  Future<void> cancelSearch() async {}

  @override
  Future<void> dispose() async {}
}
