import 'dart:async';
import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/game_session.dart';

import '../support/fake_session.dart';

/// A long legal game of random moves that never ends early.
List<String> _longGame(int plies) {
  final rng = Random(7);
  final g = ch.Chess();
  final sans = <String>[];
  while (sans.length < plies && !g.game_over) {
    final all = [for (final m in g.moves()) '$m'];
    final quiet = all.where((m) => !m.contains('#')).toList();
    final pool = quiet.isEmpty ? all : quiet;
    final m = pool[rng.nextInt(pool.length)];
    g.move(m);
    sans.add(m);
  }
  return sans;
}

double _avgMs(List<int> micros) =>
    micros.reduce((a, b) => a + b) / micros.length / 1000;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Each move used to replay the whole game several times, so late moves
  // cost many times what early ones did. They should cost about the same.
  test(
    'a move late in a long game costs about what an early one does',
    () async {
      final sans = _longGame(160);
      final h = await SessionHarness.start();
      final times = <int>[];
      for (var i = 0; i < sans.length; i++) {
        final sw = Stopwatch()..start();
        await h.emit(MovesEvent(moves: sans.sublist(0, i + 1), url: 'x'));
        times.add(sw.elapsedMicroseconds);
      }
      expect(h.session.sanMoves.length, sans.length);
      final early = _avgMs(times.sublist(20, 40));
      final late = _avgMs(times.sublist(times.length - 20));
      expect(
        late,
        lessThan(early * 3 + 10),
        reason: 'early $early, late $late',
      );
      await h.dispose();
    },
  );

  test(
    'the piece moves and the move goes out before the analysis runs',
    () async {
      final frame = Completer<void>();
      GameSession.afterFrame = () => frame.future;
      addTearDown(() => GameSession.afterFrame = null);
      final h = await SessionHarness.start();
      await h.emit(const SideEvent(playerWhite: true));

      await h.session.onDragDrop('e2', 'e4');
      expect(h.session.chess.get('e4')?.type, ch.Chess.PAWN);
      expect(h.adapter.played, ['e2e4']);
      expect(h.session.analysing, isTrue);
      expect(h.session.insights[0], isNull);

      frame.complete();
      await pumpEventQueue();
      expect(h.session.analysing, isFalse);
      expect(h.session.insights[0], isNotNull);
      await h.dispose();
    },
  );
}
