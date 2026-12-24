@Tags(['manual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/maia/maia_encoder.dart';
import 'package:chessdex/engine/maia/maia_policy.dart';

/// Runs the exported model through ONNX Runtime and checks its favourite
/// moves against the PyTorch reference. Needs `tool/export_maia2_onnx.py`
/// output and the plugin's runtime on the library path, e.g. on macOS:
///
///   MAIA_MODEL=build/maia2/maia2-rapid.onnx \
///   DYLD_LIBRARY_PATH=~/.pub-cache/hosted/pub.dev/onnxruntime-1.4.1/macos \
///   flutter test --tags manual test/manual/maia_onnx_test.dart
void main() {
  final model =
      Platform.environment['MAIA_MODEL'] ?? 'build/maia2/maia2-rapid.onnx';

  test('ONNX model agrees with the reference', () async {
    final moves = MaiaMoves(
      (jsonDecode(File('assets/maia/moves.json').readAsStringSync()) as List)
          .cast<String>(),
    );
    final policy = MaiaPolicy(OrtMaiaNet.load(model), moves);
    final fixtures = (jsonDecode(
      File('test/fixtures/maia2_reference.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    var inTop3 = 0;
    final watch = Stopwatch()..start();
    for (final f in fixtures) {
      final ranked = await policy.moves(
        f['fen'] as String,
        elo: f['elo_self'] as int,
        opponentElo: f['elo_oppo'] as int,
      );
      final top = (f['top_moves'] as List).cast<String>();
      if (top.contains(ranked!.first.uci)) inTop3++;
      // ignore: avoid_print
      print('${f['fen']} @${f['elo_self']}: ${ranked.first.uci} vs $top');
    }
    // ignore: avoid_print
    print(
      '${fixtures.length} positions in ${watch.elapsedMilliseconds} ms; '
      '$inTop3 in the reference top 3',
    );
    expect(inTop3, fixtures.length);
  });
}
