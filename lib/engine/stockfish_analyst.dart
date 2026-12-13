import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chessdex/engine/stockfish_installer.dart';

/// One principal variation from a multi-line search.
class EngineLine {
  const EngineLine({required this.pv, this.cp, this.mate});

  final List<String> pv;
  final int? cp;

  /// Moves to mate: positive for the side to move, negative against it.
  final int? mate;

  String get move => pv.first;

  /// Centipawns for the side to move; mates are ±(10000 - moves).
  int get score => switch (mate) {
    final m? when m > 0 => 10000 - m,
    final m? => -10000 - m,
    null => cp ?? 0,
  };
}

/// Reads positions for commentary. Separate from the practice opponent, and
/// always at full strength.
abstract class PositionAnalyst {
  /// Best [lines] for the side to move in [fen]; empty when unavailable.
  Future<List<EngineLine>> analyse(
    String fen, {
    int lines = 3,
    Duration time = const Duration(milliseconds: 300),
  });

  /// Requests still waiting in line answer empty instead of searching:
  /// their position is gone.
  void cancelPending();

  Future<void> dispose();

  /// The desktop Stockfish, or null where it can't run (mobile, tests).
  static PositionAnalyst? platform() {
    if (kIsWeb) return null;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
    if (!StockfishInstaller.requiresDownload) return null;
    return StockfishAnalyst();
  }
}

class StockfishAnalyst implements PositionAnalyst {
  StockfishAnalyst({this.binaryPath});

  final String? binaryPath;
  Process? _process;
  final _lines = StreamController<String>.broadcast(sync: true);
  Future<void> _queue = Future<void>.value();
  bool _broken = false;
  bool _disposed = false;
  int _generation = 0;

  @override
  void cancelPending() => _generation++;

  Future<bool> _start() async {
    if (_process != null) return true;
    if (_broken || _disposed) return false;
    try {
      final path = binaryPath ?? await StockfishInstaller.resolveInstalled();
      final proc = await Process.start(path, const []);
      _process = proc;
      proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((l) {
            if (!_lines.isClosed) _lines.add(l);
          });
      proc.stderr.drain<void>();
      unawaited(
        proc.exitCode.then((_) {
          if (identical(_process, proc)) _process = null;
        }),
      );
      await _ask('uci', (l) => l == 'uciok');
      _send('setoption name Threads value 1');
      _send('setoption name Hash value 32');
      await _ask('isready', (l) => l == 'readyok');
      return true;
    } catch (e) {
      debugPrint('Coach analyst unavailable: $e');
      _broken = true;
      _process?.kill();
      _process = null;
      return false;
    }
  }

  void _send(String cmd) => _process?.stdin.writeln(cmd);

  Future<String> _ask(
    String cmd,
    bool Function(String) done, {
    Duration timeout = const Duration(seconds: 5),
    void Function(String)? onLine,
  }) async {
    final c = Completer<String>();
    final sub = _lines.stream.listen((l) {
      onLine?.call(l);
      if (!c.isCompleted && done(l)) c.complete(l);
    });
    _send(cmd);
    try {
      return await c.future.timeout(timeout);
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<List<EngineLine>> analyse(
    String fen, {
    int lines = 3,
    Duration time = const Duration(milliseconds: 300),
  }) {
    final done = Completer<List<EngineLine>>();
    final generation = _generation;
    _queue = _queue.then((_) async {
      if (generation != _generation) return done.complete(const []);
      try {
        done.complete(await _analyse(fen, lines, time));
      } catch (e) {
        debugPrint('Coach analysis failed: $e');
        done.complete(const []);
      }
    });
    return done.future;
  }

  Future<List<EngineLine>> _analyse(
    String fen,
    int lines,
    Duration time,
  ) async {
    if (!await _start()) return const [];
    _send('setoption name MultiPV value $lines');
    _send('position fen $fen');
    final best = <int, EngineLine>{};
    try {
      await _ask(
        'go movetime ${time.inMilliseconds}',
        (l) => l.startsWith('bestmove'),
        timeout: time + const Duration(seconds: 3),
        onLine: (l) {
          final parsed = parseInfo(l);
          if (parsed != null) best[parsed.$1] = parsed.$2;
        },
      );
    } on TimeoutException {
      _send('stop');
      return const [];
    }
    return [
      for (final k in best.keys.toList()..sort())
        if (best[k]!.pv.isNotEmpty) best[k]!,
    ];
  }

  /// `info ... multipv 2 score cp 31 ... pv e2e4 e7e5` → (2, line).
  static (int, EngineLine)? parseInfo(String l) {
    if (!l.startsWith('info ') || !l.contains(' pv ')) return null;
    if (l.contains(' lowerbound') || l.contains(' upperbound')) return null;
    final t = l.split(' ');
    int? cp;
    int? mate;
    var multi = 1;
    for (var i = 0; i < t.length - 1; i++) {
      switch (t[i]) {
        case 'multipv':
          multi = int.tryParse(t[i + 1]) ?? 1;
        case 'score':
          if (i + 2 < t.length) {
            final v = int.tryParse(t[i + 2]);
            if (t[i + 1] == 'cp') cp = v;
            if (t[i + 1] == 'mate') mate = v;
          }
      }
    }
    final pv = t.sublist(t.indexOf('pv') + 1);
    if (cp == null && mate == null) return null;
    return (multi, EngineLine(pv: pv, cp: cp, mate: mate));
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    try {
      _send('quit');
    } catch (_) {}
    _process?.kill();
    _process = null;
    await _lines.close();
  }
}

/// [fen] with the other side to move, for "what would they do if it were
/// their turn" (their threat). Null when that side is giving check.
String? passTurn(String fen) {
  final parts = fen.split(' ');
  if (parts.length < 4) return null;
  parts[1] = parts[1] == 'w' ? 'b' : 'w';
  parts[3] = '-';
  return parts.join(' ');
}
