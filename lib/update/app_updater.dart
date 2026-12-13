import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Checks GitHub Releases for a newer build and downloads the asset for this
/// platform. No server of our own — public `releases/latest` only.
class AppUpdater {
  AppUpdater({
    http.Client? client,
    this.owner = 'xuhongkang',
    this.repo = 'ChessDex',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String owner;
  final String repo;

  static const _ua = 'ChessDex-Updater/1.0';

  /// True when [remote] is strictly newer than [local] (semver major.minor.patch).
  @visibleForTesting
  static bool isNewer(String remote, String local) {
    List<int> parts(String v) {
      final cleaned = v.trim().replaceFirst(
        RegExp(r'^v', caseSensitive: false),
        '',
      );
      final core = cleaned.split(RegExp(r'[-+]')).first;
      return core.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    }

    final a = parts(remote);
    final b = parts(local);
    final n = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < n; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  @visibleForTesting
  static String? assetSuffix() {
    if (kIsWeb) return null;
    if (Platform.isMacOS) return '-macos.dmg';
    if (Platform.isWindows) return '-windows-x64.zip';
    if (Platform.isLinux) return '-linux-x64.tar.gz';
    if (Platform.isAndroid) return '-android-arm64.apk';
    return null;
  }

  /// What the user should do after the downloaded file opens.
  static String installHint() {
    if (Platform.isMacOS) {
      return 'Drag ChessDex into Applications (replace the old one), then reopen.';
    }
    if (Platform.isWindows) {
      return 'Extract the zip and replace your ChessDex folder, then reopen.';
    }
    if (Platform.isLinux) {
      return 'Extract the archive over your ChessDex folder, then reopen.';
    }
    if (Platform.isAndroid) {
      return 'Allow the install if asked, then open the new ChessDex.';
    }
    return 'Install the update, then reopen ChessDex.';
  }

  Future<AppUpdate?> check() async {
    final suffix = assetSuffix();
    if (suffix == null) return null;

    final local = (await PackageInfo.fromPlatform()).version;
    final res = await _client.get(
      Uri.https('api.github.com', '/repos/$owner/$repo/releases/latest'),
      headers: {
        HttpHeaders.acceptHeader: 'application/vnd.github+json',
        HttpHeaders.userAgentHeader: _ua,
      },
    );
    if (res.statusCode != 200) {
      throw StateError(
        res.statusCode == 404
            ? 'Release feed not found (is the GitHub repo public?)'
            : 'Update check failed (${res.statusCode})',
      );
    }

    final body = jsonDecode(res.body);
    if (body is! Map) throw const FormatException('Bad release payload');
    final tag = '${body['tag_name'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    if (tag.isEmpty || !isNewer(tag, local)) return null;

    final assets = body['assets'];
    if (assets is! List) return null;
    Map? match;
    for (final a in assets) {
      if (a is Map && '${a['name']}'.endsWith(suffix)) {
        match = a;
        break;
      }
    }
    if (match == null) return null;

    final url = '${match['browser_download_url'] ?? ''}';
    final name = '${match['name'] ?? ''}';
    if (url.isEmpty || name.isEmpty) return null;

    return AppUpdate(
      localVersion: local,
      remoteVersion: tag,
      assetName: name,
      assetUrl: Uri.parse(url),
      releaseNotes: '${body['body'] ?? ''}'.trim(),
      releasePage: Uri.parse(
        '${body['html_url'] ?? 'https://github.com/$owner/$repo/releases/latest'}',
      ),
    );
  }

  Future<File> download(
    AppUpdate update, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final out = File(p.join(dir.path, update.assetName));
    final req = http.Request('GET', update.assetUrl);
    req.headers[HttpHeaders.userAgentHeader] = _ua;
    final res = await _client.send(req);
    if (res.statusCode != 200) {
      throw StateError('Download failed (${res.statusCode})');
    }
    final total = res.contentLength ?? 0;
    final sink = out.openWrite();
    var got = 0;
    await for (final chunk in res.stream) {
      sink.add(chunk);
      got += chunk.length;
      if (total > 0) onProgress?.call(got / total);
    }
    await sink.close();
    onProgress?.call(1);
    return out;
  }

  /// Opens [file] with the OS, then quits so install can replace this build.
  Future<void> openAndQuit(File file) async {
    await OpenFilex.open(file.path);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    exit(0);
  }
}

class AppUpdate {
  const AppUpdate({
    required this.localVersion,
    required this.remoteVersion,
    required this.assetName,
    required this.assetUrl,
    required this.releaseNotes,
    required this.releasePage,
  });

  final String localVersion;
  final String remoteVersion;
  final String assetName;
  final Uri assetUrl;
  final String releaseNotes;
  final Uri releasePage;
}
