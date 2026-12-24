import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import 'package:chessdex/engine/maia/maia_encoder.dart';
import 'package:chessdex/engine/maia/maia_installer.dart';
import 'package:chessdex/ui/settings/app_settings.dart';

/// Runs the Maia-2 network: policy logits for one encoded position.
abstract class MaiaNet {
  Future<Float32List?> logits(Float32List planes, int eloSelf, int eloOppo);
  void dispose();
}

/// [MaiaNet] on ONNX Runtime, off the UI isolate.
class OrtMaiaNet implements MaiaNet {
  OrtMaiaNet._(this._session);

  static bool _envReady = false;

  static OrtMaiaNet load(String modelPath) {
    if (!_envReady) {
      OrtEnv.instance.init();
      _envReady = true;
    }
    final options = OrtSessionOptions()..setIntraOpNumThreads(2);
    final session = OrtSession.fromFile(File(modelPath), options);
    options.release();
    return OrtMaiaNet._(session);
  }

  final OrtSession _session;
  Future<void> _queue = Future.value();

  @override
  Future<Float32List?> logits(Float32List planes, int eloSelf, int eloOppo) {
    final done = Completer<Float32List?>();
    _queue = _queue.then((_) async {
      final inputs = {
        'boards': OrtValueTensor.createTensorWithDataList(planes, [
          1,
          18,
          8,
          8,
        ]),
        'elo_self': OrtValueTensor.createTensorWithDataList(
          Int64List.fromList([eloSelf]),
          [1],
        ),
        'elo_oppo': OrtValueTensor.createTensorWithDataList(
          Int64List.fromList([eloOppo]),
          [1],
        ),
      };
      final run = OrtRunOptions();
      try {
        final out = await _session.runAsync(run, inputs, ['logits']);
        final value = out?.firstOrNull?.value;
        for (final o in out ?? const <OrtValue?>[]) {
          o?.release();
        }
        final row = value is List && value.isNotEmpty ? value.first : null;
        done.complete(
          row is List
              ? Float32List.fromList([
                  for (final x in row) (x as num).toDouble(),
                ])
              : null,
        );
      } catch (e) {
        debugPrint('Maia inference failed: $e');
        done.complete(null);
      } finally {
        for (final v in inputs.values) {
          v.release();
        }
        run.release();
      }
    });
    return done.future;
  }

  @override
  void dispose() => _session.release();
}

/// One candidate from the model: a legal move and its probability.
typedef MaiaMove = ({String uci, double p});

/// Human move probabilities from Maia-2 for a player of a given rating.
class MaiaPolicy {
  MaiaPolicy(this._net, this._moves);

  final MaiaNet _net;
  final MaiaMoves _moves;

  /// Ratings Maia-2 was trained to tell apart (its buckets run from under
  /// 1100 to 2000+); outside this the original picker plays.
  static const minElo = 1000;
  static const maxElo = 2100;

  static bool covers(int elo) => elo >= minElo && elo <= maxElo;

  /// Legal moves for the side to move in [fen], most likely first.
  /// [opponentElo] is the rating of the player they face.
  Future<List<MaiaMove>?> moves(
    String fen, {
    required int elo,
    int? opponentElo,
  }) async {
    final input = encodeMaia(fen, _moves);
    if (input == null) return null;
    final logits = await _net.logits(
      input.planes,
      MaiaElo.bucket(elo),
      MaiaElo.bucket(opponentElo ?? elo),
    );
    if (logits == null || logits.length != _moves.length) return null;
    return softmaxLegal(input, logits);
  }

  static List<MaiaMove> softmaxLegal(MaiaInput input, List<double> logits) {
    final top = input.legal.map((m) => logits[m.index]).reduce(math.max);
    final weights = [
      for (final m in input.legal) math.exp(logits[m.index] - top),
    ];
    final total = weights.fold<double>(0, (a, b) => a + b);
    return [
      for (var i = 0; i < input.legal.length; i++)
        (uci: input.legal[i].uci, p: weights[i] / total),
    ]..sort((a, b) => b.p.compareTo(a.p));
  }

  /// A move drawn from [moves], sharpened (below 1) or flattened (above 1)
  /// by [temperature], skipping anything in [exclude].
  static String? sample(
    List<MaiaMove> moves,
    math.Random rng, {
    double temperature = 1,
    Set<String> exclude = const {},
  }) {
    final pool = [
      for (final m in moves)
        if (!exclude.contains(m.uci)) m,
    ];
    if (pool.isEmpty) return null;
    final weights = [
      for (final m in pool) math.pow(m.p, 1 / temperature).toDouble(),
    ];
    final total = weights.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return pool.first.uci;
    var r = rng.nextDouble() * total;
    for (var i = 0; i < pool.length; i++) {
      r -= weights[i];
      if (r <= 0) return pool[i].uci;
    }
    return pool.last.uci;
  }
}

/// Loads [MaiaPolicy] once the model is downloaded and the player hasn't
/// turned it off; null otherwise, and the original picker plays.
class MaiaService {
  MaiaService._();

  static final MaiaService instance = MaiaService._();

  MaiaPolicy? _policy;
  Future<MaiaPolicy?>? _loading;
  bool _failed = false;

  /// For tests: a policy over a fake net.
  @visibleForTesting
  set debugPolicy(MaiaPolicy? policy) => _policy = policy;

  /// The policy for a player rated [elo], or null if Maia shouldn't play.
  Future<MaiaPolicy?> forElo(int elo) async {
    if (!MaiaPolicy.covers(elo)) return null;
    if (_policy != null) return _policy;
    if (!AppSettings.instance.humanEngine || _failed) return null;
    return _loading ??= _load();
  }

  Future<MaiaPolicy?> _load() async {
    try {
      if (!await MaiaInstaller.isInstalled()) return null;
      final moves = MaiaMoves(
        (jsonDecode(
          await rootBundle.loadString('assets/maia/moves.json'),
        ) as List).cast<String>(),
      );
      final path = (await MaiaInstaller.file()).path;
      _policy = MaiaPolicy(OrtMaiaNet.load(path), moves);
      return _policy;
    } catch (e) {
      debugPrint('Maia load failed: $e');
      _failed = true;
      return null;
    } finally {
      _loading = null;
    }
  }

  /// Drops the loaded model (after it is removed or turned off).
  void unload() {
    final net = _policy?._net;
    _policy = null;
    _failed = false;
    net?.dispose();
  }
}
