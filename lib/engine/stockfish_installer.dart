import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:chessdex/i18n/i18n.dart';

class StockfishInstallProgress {
  const StockfishInstallProgress({
    required this.receivedBytes,
    required this.totalBytes,
    required this.phase,
  });

  final int receivedBytes;
  final int? totalBytes;
  final String phase;

  double? get fraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }

  String get label {
    if (totalBytes != null && totalBytes! > 0) {
      final pct = ((fraction ?? 0) * 100).round();
      return tr('{phase} · {percent}% ({done} / {total} MB)', {
        'phase': phase,
        'percent': pct,
        'done': _mb(receivedBytes),
        'total': _mb(totalBytes!),
      });
    }
    if (receivedBytes > 0) {
      return tr('{phase} · {done} MB', {
        'phase': phase,
        'done': _mb(receivedBytes),
      });
    }
    return phase;
  }

  static String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);
}

/// Downloads and caches Stockfish inside the app sandbox (desktop process path).
///
/// Mobile (iOS/Android) uses the in-app FFI plugin and does not need this.
class StockfishInstaller {
  static const cacheVersion = '2';
  static const releaseTag = 'sf_17.1';
  static const releaseBase =
      'https://github.com/official-stockfish/Stockfish/releases/download';

  /// Desktop needs a one-time ~75MB download. Phones ship Stockfish via FFI.
  static bool get requiresDownload {
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  }

  static String get approximateSizeLabel => '~75 MB';

  static Future<Directory> _engineDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'engines', 'v$cacheVersion'));
    await dir.create(recursive: true);
    return dir;
  }

  static String _executableName() =>
      Platform.isWindows ? 'stockfish.exe' : 'stockfish';

  static Future<File> _targetFile() async {
    final dir = await _engineDir();
    return File(p.join(dir.path, _executableName()));
  }

  static Future<List<File>> _candidateBinaries() async => [await _targetFile()];

  static Future<bool> isInstalled() async {
    if (!requiresDownload) return true;
    for (final file in await _candidateBinaries()) {
      if (await file.exists() && await file.length() > 1024 * 1024) {
        return true;
      }
    }
    return await _findBundledBinary() != null;
  }

  /// Path to an already-installed binary. Does **not** download.
  static Future<String> resolveInstalled() async {
    if (!requiresDownload) {
      throw StateError('Process Stockfish is not used on this platform');
    }
    final bundled = await _findBundledBinary();
    if (bundled != null) return bundled;

    for (final file in await _candidateBinaries()) {
      if (await file.exists() && await file.length() > 1024 * 1024) {
        await _ensureExecutable(file);
        return file.path;
      }
    }
    throw StateError(
      'Stockfish is not installed yet. Open Practice and install the engine pack.',
    );
  }

  /// Download + extract Stockfish into Application Support.
  static Future<String> install({
    void Function(StockfishInstallProgress progress)? onProgress,
  }) async {
    if (!requiresDownload) {
      onProgress?.call(
        StockfishInstallProgress(
          receivedBytes: 0,
          totalBytes: 1,
          phase: tr('Ready'),
        ),
      );
      return '';
    }

    final target = await _targetFile();
    if (await target.exists() && await target.length() > 1024 * 1024) {
      await _ensureExecutable(target);
      onProgress?.call(
        StockfishInstallProgress(
          receivedBytes: await target.length(),
          totalBytes: await target.length(),
          phase: tr('Already installed'),
        ),
      );
      return target.path;
    }

    final asset = _downloadAssetName();
    final url = '$releaseBase/$releaseTag/$asset';
    debugPrint('StockfishInstaller: downloading $url');

    onProgress?.call(
      StockfishInstallProgress(
        receivedBytes: 0,
        totalBytes: null,
        phase: tr('Connecting'),
      ),
    );

    final tmpDir = await Directory.systemTemp.createTemp('chessdex_sf_');
    try {
      final archivePath = p.join(tmpDir.path, asset);
      final client = HttpClient();
      try {
        final req = await client.getUrl(Uri.parse(url));
        final res = await req.close();
        if (res.statusCode != 200) {
          throw StateError('Stockfish download failed (${res.statusCode})');
        }
        final total = res.contentLength >= 0 ? res.contentLength : null;
        final sink = File(archivePath).openWrite();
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
          receivedBytes: await File(archivePath).length(),
          totalBytes: await File(archivePath).length(),
          phase: tr('Extracting'),
        ),
      );

      final extracted = await _extractBinary(archivePath, tmpDir.path);
      await extracted.copy(target.path);
      await _ensureExecutable(target);

      onProgress?.call(
        StockfishInstallProgress(
          receivedBytes: await target.length(),
          totalBytes: await target.length(),
          phase: tr('Installed'),
        ),
      );
      return target.path;
    } finally {
      try {
        await tmpDir.delete(recursive: true);
      } catch (_) {}
    }
  }

  static Future<String?> _findBundledBinary() async {
    final exe = File(Platform.resolvedExecutable);
    final exeDir = exe.parent.path;
    final candidates = <String>[];

    if (Platform.isMacOS) {
      candidates.add(
        p.normalize(p.join(exeDir, '..', 'Resources', 'stockfish')),
      );
      candidates.add(p.join(exeDir, 'stockfish'));
    } else if (Platform.isWindows) {
      candidates.add(p.join(exeDir, 'stockfish.exe'));
    } else if (Platform.isLinux) {
      candidates.add(p.join(exeDir, 'stockfish'));
      candidates.add(p.join(exeDir, 'lib', 'stockfish'));
    }

    for (final path in candidates) {
      final file = File(path);
      if (await file.exists() && await file.length() > 1024 * 1024) {
        await _ensureExecutable(file);
        return file.path;
      }
    }
    return null;
  }

  static String _downloadAssetName() {
    if (Platform.isMacOS) {
      return Abi.current() == Abi.macosArm64
          ? 'stockfish-macos-m1-apple-silicon.tar'
          : 'stockfish-macos-x86-64-sse41-popcnt.tar';
    }
    if (Platform.isWindows) {
      return 'stockfish-windows-x86-64-sse41-popcnt.zip';
    }
    if (Platform.isLinux) {
      return 'stockfish-ubuntu-x86-64-sse41-popcnt.tar';
    }
    throw UnsupportedError('No Stockfish download for this platform');
  }

  static Future<File> _extractBinary(String archivePath, String outDir) async {
    if (archivePath.endsWith('.zip')) {
      if (Platform.isWindows) {
        final ps = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          "Expand-Archive -Path '$archivePath' -DestinationPath '$outDir' -Force",
        ]);
        if (ps.exitCode != 0) {
          throw StateError('Failed to unzip Stockfish: ${ps.stderr}');
        }
      } else {
        final result = await Process.run('unzip', [
          '-qo',
          archivePath,
          '-d',
          outDir,
        ]);
        if (result.exitCode != 0) {
          throw StateError('Failed to unzip Stockfish: ${result.stderr}');
        }
      }
    } else {
      final result = await Process.run('tar', [
        '-xf',
        archivePath,
        '-C',
        outDir,
      ]);
      if (result.exitCode != 0) {
        throw StateError('Failed to untar Stockfish: ${result.stderr}');
      }
    }

    final matches = <File>[];
    await for (final entity in Directory(outDir).list(recursive: true)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path).toLowerCase();
      if (name.contains('stockfish') &&
          !name.endsWith('.md') &&
          !name.endsWith('.txt') &&
          !name.endsWith('.tar') &&
          !name.endsWith('.zip')) {
        matches.add(entity);
      }
    }
    if (matches.isEmpty) {
      throw StateError('Stockfish binary missing from downloaded archive');
    }
    matches.sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
    return matches.first;
  }

  static Future<void> _ensureExecutable(File file) async {
    if (Platform.isWindows) return;
    final chmod = await Process.run('chmod', ['+x', file.path]);
    if (chmod.exitCode != 0) {
      debugPrint('StockfishInstaller: chmod failed: ${chmod.stderr}');
    }
    // Gatekeeper quarantine on downloaded binaries → "Operation not permitted".
    if (Platform.isMacOS) {
      await Process.run('xattr', ['-dr', 'com.apple.quarantine', file.path]);
      await Process.run('xattr', ['-cr', file.path]);
    }
  }
}

/// Formats a human-friendly remaining hint while downloading.
String stockfishEtaHint(StockfishInstallProgress progress, DateTime started) {
  final frac = progress.fraction;
  if (frac == null || frac <= 0.02) return tr('This is a one-time install.');
  final elapsed = DateTime.now().difference(started).inMilliseconds;
  if (elapsed < 500) return tr('This is a one-time install.');
  final totalMs = elapsed / frac;
  final left = Duration(milliseconds: math.max(0, (totalMs - elapsed).round()));
  if (left.inSeconds < 2) return tr('Almost done');
  if (left.inMinutes >= 1) {
    return tr('About {minutes} min left', {'minutes': left.inMinutes});
  }
  return tr('About {seconds}s left', {'seconds': left.inSeconds});
}
