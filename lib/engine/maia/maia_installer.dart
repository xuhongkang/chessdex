import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/engine/stockfish_installer.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Downloads the Maia-2 rapid model (`tool/export_maia2_onnx.py`) once and
/// keeps it in Application Support. The file lives on a pre-release so it
/// never shows up as the app's latest release.
class MaiaInstaller {
  static const fileName = 'maia2-rapid-v1.onnx';
  static const url =
      'https://github.com/xuhongkang/ChessDex/releases/download/'
      'maia2-rapid-v1/maia2-rapid.onnx';
  static const sha256Hex =
      '81f9396cfa3296bc0966cbcab8f9711d9b311152dc7087bff05be376763f7572';
  static const approximateSizeLabel = '~40 MB';

  static Future<File> file() async {
    final support = await getApplicationSupportDirectory();
    return File(p.join(support.path, 'models', fileName));
  }

  static Future<bool> isInstalled() async {
    final f = await file();
    return await f.exists() && await f.length() > 1024 * 1024;
  }

  /// Downloads and verifies the model; returns its path.
  static Future<String> install({
    void Function(StockfishInstallProgress progress)? onProgress,
  }) async {
    final target = await file();
    if (await isInstalled()) return target.path;
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    onProgress?.call(
      StockfishInstallProgress(
        receivedBytes: 0,
        totalBytes: null,
        phase: tr('Connecting'),
      ),
    );
    final client = HttpClient();
    try {
      final res = await (await client.getUrl(Uri.parse(url))).close();
      if (res.statusCode != 200) {
        throw StateError('Model download failed (${res.statusCode})');
      }
      final total = res.contentLength >= 0 ? res.contentLength : null;
      final sink = part.openWrite();
      var received = 0;
      await for (final chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(
          StockfishInstallProgress(
            receivedBytes: received,
            totalBytes: total,
            phase: tr('Downloading'),
          ),
        );
      }
      await sink.close();
    } finally {
      client.close(force: true);
    }
    onProgress?.call(
      StockfishInstallProgress(
        receivedBytes: await part.length(),
        totalBytes: await part.length(),
        phase: tr('Checking'),
      ),
    );
    final digest = await sha256.bind(part.openRead()).first;
    if (digest.toString() != sha256Hex) {
      await part.delete();
      throw StateError('Model download is corrupt');
    }
    await part.rename(target.path);
    debugPrint('MaiaInstaller: installed ${target.path}');
    onProgress?.call(
      StockfishInstallProgress(
        receivedBytes: await target.length(),
        totalBytes: await target.length(),
        phase: tr('Installed'),
      ),
    );
    return target.path;
  }

  static Future<void> remove() async {
    final f = await file();
    if (await f.exists()) await f.delete();
  }
}
