@Tags(['manual'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/scouting/game_importer.dart';

/// Imports a few real games from each site's public API.
/// Run with: flutter test --tags manual test/manual/scout_live_test.dart
void main() {
  final importer = GameImporter();

  for (final (site, name) in [
    (ChessPlatform.lichess, 'DrNykterstein'),
    (ChessPlatform.chesscom, 'hikaru'),
  ]) {
    test('imports $name from ${site.displayName}', () async {
      final games = await importer.fetch(
        site,
        name,
        since: DateTime.now().subtract(const Duration(days: 60)),
        max: 20,
      );
      for (final g in games.take(5)) {
        // ignore: avoid_print
        print(
          '${g.endedAt.toIso8601String().substring(0, 10)} ${g.speed} '
          '${g.white ? 'W' : 'B'} ${g.score} vs ${g.opponent} '
          '(${g.opponentRating}) ${g.opening ?? ''} '
          '${g.secondsPerMove?.toStringAsFixed(1) ?? '-'}s/move '
          '${g.uci.take(6).join(' ')}',
        );
      }
      // ignore: avoid_print
      print('${games.length} games');
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
