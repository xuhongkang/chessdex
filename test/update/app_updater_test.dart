import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:chessdex/update/app_updater.dart';

void main() {
  test('isNewer compares dotted versions', () {
    expect(AppUpdater.isNewer('1.1.1', '1.1.0'), isTrue);
    expect(AppUpdater.isNewer('1.2.0', '1.1.9'), isTrue);
    expect(AppUpdater.isNewer('2.0.0', '1.9.9'), isTrue);
    expect(AppUpdater.isNewer('1.1.0', '1.1.0'), isFalse);
    expect(AppUpdater.isNewer('1.0.9', '1.1.0'), isFalse);
    expect(AppUpdater.isNewer('v1.1.2', '1.1.1'), isTrue);
  });

  test('bundleOf finds the .app around the executable', () {
    expect(
      AppUpdater.bundleOf('/Applications/ChessDex.app/Contents/MacOS/ChessDex'),
      '/Applications/ChessDex.app',
    );
    expect(AppUpdater.bundleOf('/usr/local/bin/chessdex'), isNull);
    expect(AppUpdater.bundleOf('/x/Contents/MacOS/ChessDex'), isNull);
  });

  test(
    'swap script replaces the bundle and keeps the old one on failure',
    () async {
      final dir = await Directory.systemTemp.createTemp('swap');
      addTearDown(() => dir.delete(recursive: true));
      final app = p.join(dir.path, 'ChessDex.app');
      final staged = p.join(dir.path, '.ChessDex-update.app');
      final old = p.join(dir.path, '.ChessDex-old.app');
      final dmg = File(p.join(dir.path, 'u.dmg'))..writeAsStringSync('');
      Directory(app).createSync();
      File(p.join(app, 'v')).writeAsStringSync('old');
      Directory(staged).createSync();
      File(p.join(staged, 'v')).writeAsStringSync('new');
      final script = File(p.join(dir.path, 's.sh'))
        ..writeAsStringSync(
          AppUpdater.macSwapScript.replaceFirst('open "\$APP"', 'true'),
        );

      Future<void> swap() async {
        final r = await Process.run('/bin/sh', [
          script.path,
          '999999',
          app,
          staged,
          old,
          dmg.path,
        ]);
        expect(r.exitCode, 0, reason: '${r.stderr}');
      }

      await swap();
      expect(File(p.join(app, 'v')).readAsStringSync(), 'new');
      expect(Directory(staged).existsSync(), isFalse);
      expect(Directory(old).existsSync(), isFalse);
      expect(dmg.existsSync(), isFalse);

      // Nothing staged: the running copy stays in place.
      await swap();
      expect(File(p.join(app, 'v')).readAsStringSync(), 'new');
    },
    skip: Platform.isWindows,
  );
}
