import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';

import 'package:chessdex/engine/stockfish_installer.dart';
import 'package:chessdex/tactics/move_insight.dart';

/// An evaluation from the live search: centipawns from White's side and
/// the depth it came from.
class LiveEval {
  const LiveEval(this.white, this.depth);

  final int white;
  final int depth;

  /// Deep enough to trust a grade built on it.
  bool get sure => depth >= LiveAnalysis.sureDepth;
}

/// Line-based UCI connection (a Stockfish process, or a fake in tests).
abstract class UciPipe {
  Stream<String> get lines;
  void send(String command);
  Future<void> close();
}

class _ProcessPipe implements UciPipe {
  _ProcessPipe(this._process)
    : lines = _process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .asBroadcastStream() {
    _process.stderr.drain<void>();
  }

  final Process _process;
  @override
  final Stream<String> lines;

  @override
  void send(String command) => _process.stdin.writeln(command);

  @override
  Future<void> close() async {
    try {
      send('quit');
    } catch (_) {}
    _process.kill();
  }
}

/// Keeps one Stockfish search on the current position only, deepening until
/// the game moves on. A new position stops the running search before the
/// next one starts, so nothing is left running on positions the game has
/// passed. Results are kept per position (the deepest seen).
class LiveAnalysis extends ChangeNotifier {
  LiveAnalysis({Future<UciPipe> Function()? connect, this.maxDepth = 22})
    : _connect = connect ?? _stockfish;

  /// Grades and evaluations below this depth are shown as unsure.
  static const sureDepth = kSureDepth;

  final int maxDepth;
  final Future<UciPipe> Function() _connect;

  /// The desktop Stockfish, or null where it can't run (mobile, tests).
  static LiveAnalysis? platform() {
    if (kIsWeb) return null;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
    if (!StockfishInstaller.requiresDownload) return null;
    return LiveAnalysis();
  }

  static Future<UciPipe> _stockfish() async =>
      process(await StockfishInstaller.resolveInstalled());

  /// A Stockfish binary at [path].
  static Future<UciPipe> process(String path) async =>
      _ProcessPipe(await Process.start(path, const []));

  final Map<String, LiveEval> _evals = {};
  UciPipe? _pipe;
  Future<bool>? _ready;
  StreamSubscription<String>? _sub;
  bool _closed = false;

  String? _wantFen;
  String? _wantKey;

  /// Position the engine is searching now (null: idle).
  String? _searching;

  /// Position the game is on.
  String? get current => _wantKey;

  /// A search is running (or stopping).
  bool get busy => _searching != null;

  LiveEval? evalOf(String fen) => _evals[key(fen)];

  /// Board, side, castling and en passant; move counters don't matter.
  static String key(String fen) => fen.split(' ').take(4).join(' ');

  /// Points the search at [fen]: the running search (if any) stops first.
  void watch(String fen) {
    if (_closed) return;
    final k = key(fen);
    if (k == _wantKey) return;
    _wantFen = fen;
    _wantKey = k;
    final end = _terminal(fen);
    if (end != null) {
      _remember(k, end);
      notifyListeners();
    }
    unawaited(_kick());
  }

  Future<void> _kick() async {
    if (!await _start()) return;
    if (_searching == _wantKey) return;
    if (_searching != null) {
      // The bestmove that answers this starts the next search.
      _pipe!.send('stop');
      return;
    }
    _go();
  }

  void _go() {
    final fen = _wantFen;
    final k = _wantKey;
    if (_closed || fen == null || k == null) return;
    if ((_evals[k]?.depth ?? 0) >= maxDepth) return;
    _searching = k;
    _pipe!
      ..send('position fen $fen')
      ..send('go depth $maxDepth');
  }

  Future<bool> _start() => _ready ??= () async {
    try {
      final pipe = await _connect();
      if (_closed) {
        await pipe.close();
        return false;
      }
      _pipe = pipe;
      final ok = Completer<void>();
      _sub = pipe.lines.listen((l) {
        if (l == 'readyok' && !ok.isCompleted) ok.complete();
        _onLine(l);
      });
      pipe
        ..send('uci')
        ..send('setoption name Threads value 2')
        ..send('setoption name Hash value 64')
        ..send('isready');
      await ok.future.timeout(const Duration(seconds: 10));
      return !_closed;
    } catch (e) {
      debugPrint('Live analysis unavailable: $e');
      return false;
    }
  }();

  void _onLine(String l) {
    if (l.startsWith('bestmove')) {
      final was = _searching;
      _searching = null;
      if (was != _wantKey) _go();
      return;
    }
    final k = _searching;
    if (k == null || !l.startsWith('info ') || !l.contains(' pv ')) return;
    if (l.contains(' lowerbound') || l.contains(' upperbound')) return;
    final t = l.split(' ');
    int? depth;
    int? cp;
    int? mate;
    var multi = 1;
    for (var i = 0; i < t.length - 1; i++) {
      switch (t[i]) {
        case 'depth':
          depth = int.tryParse(t[i + 1]);
        case 'multipv':
          multi = int.tryParse(t[i + 1]) ?? 1;
        case 'score' when i + 2 < t.length:
          final v = int.tryParse(t[i + 2]);
          if (t[i + 1] == 'cp') cp = v;
          if (t[i + 1] == 'mate') mate = v;
      }
    }
    if (depth == null || multi != 1 || (cp == null && mate == null)) return;
    if (depth <= (_evals[k]?.depth ?? 0)) return;
    final stm = switch (mate) {
      final m? when m > 0 => 10000 - m,
      final m? => -10000 - m,
      null => cp!,
    };
    final whiteToMove = k.split(' ')[1] == 'w';
    _remember(k, LiveEval(whiteToMove ? stm : -stm, depth));
    notifyListeners();
  }

  /// Evaluations kept across games; the oldest go first past this.
  static const keep = 4096;

  void _remember(String k, LiveEval e) {
    _evals.remove(k);
    if (_evals.length >= keep) _evals.remove(_evals.keys.first);
    _evals[k] = e;
  }

  /// Finished positions need no search.
  static LiveEval? _terminal(String fen) {
    final g = ch.Chess();
    if (!g.load(fen) || !g.game_over) return null;
    if (!g.in_checkmate) return const LiveEval(0, 99);
    return LiveEval(g.turn == ch.Color.WHITE ? -10000 : 10000, 99);
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(_sub?.cancel());
    unawaited(_pipe?.close());
    _pipe = null;
    super.dispose();
  }
}
