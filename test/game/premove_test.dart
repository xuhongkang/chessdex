import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  for (final platform in [ChessPlatform.practice, ChessPlatform.lichess]) {
    group('premoves (${platform.name})', () {
      test('a move queued on their turn plays as soon as they move', () async {
        final h = await SessionHarness.start(platform: platform);
        addTearDown(h.dispose);
        await h.play(['e4']);
        expect(h.session.canPremove, isTrue);

        h.session.onSquareTap('g1');
        expect(h.session.legalTargets, contains('f3'));
        h.session.onSquareTap('f3');
        expect(h.session.premove?.to, 'f3');
        expect(h.adapter.played, isEmpty, reason: 'never sent early');

        await h.play(['e5']);
        await pumpEventQueue();
        expect(h.adapter.played, ['g1f3']);
        expect(h.session.premove, isNull);
      });

      test('a premove their move made illegal is dropped', () async {
        final h = await SessionHarness.start(platform: platform);
        addTearDown(h.dispose);
        await h.play(['e4']);
        await h.session.onDragDrop('e4', 'e5');
        expect(h.session.premove?.from, 'e4');

        await h.play(['e5']);
        await pumpEventQueue();
        expect(h.adapter.played, isEmpty);
        expect(h.session.premove, isNull);
        expect(h.session.isPlayerToMove, isTrue);
      });

      test('a recapture can be queued onto your own piece', () async {
        final h = await SessionHarness.start(platform: platform);
        addTearDown(h.dispose);
        await h.play(['e4', 'e5', 'Nf3', 'Nc6', 'd4']);
        expect(h.session.targetsFrom('f3'), contains('d4'));
        await h.session.onDragDrop('f3', 'd4');

        await h.play(['exd4']);
        await pumpEventQueue();
        expect(h.adapter.played, ['f3d4']);
      });

      test('right-click and game over clear a premove', () async {
        final h = await SessionHarness.start(platform: platform);
        addTearDown(h.dispose);
        await h.play(['e4']);
        await h.session.onDragDrop('d2', 'd4');
        h.session.clearAnnotations();
        expect(h.session.premove, isNull);

        await h.session.onDragDrop('d2', 'd4');
        await h.emit(const GameOverEvent(result: 'Black wins on time'));
        expect(h.session.premove, isNull);
      });
    });
  }

  test('leaving a game resigns it first, then goes to the lobby', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    addTearDown(h.dispose);
    expect(h.session.gameInProgress, isTrue);

    final leaving = h.session.resignAndLeave();
    await pumpEventQueue();
    expect(h.adapter.resigns, 1);
    await h.emit(const GameOverEvent(result: 'You resigned'));
    await leaving;
    expect(h.session.phase, SessionPhase.lobby);
    expect(h.session.gameResult, 'You resigned');
  });

  test('leaving a finished game does not resign again', () async {
    final h = await SessionHarness.start();
    addTearDown(h.dispose);
    await h.emit(const GameOverEvent(result: 'White wins by checkmate'));
    await h.session.resignAndLeave();
    expect(h.adapter.resigns, 0);
    expect(h.session.phase, SessionPhase.lobby);
  });
}
