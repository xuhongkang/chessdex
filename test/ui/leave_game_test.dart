import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/game_screen.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  Future<SessionHarness> pump(
    WidgetTester tester,
    ChessPlatform platform,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = (await tester.runAsync(
      () => SessionHarness.start(platform: platform),
    ))!;
    addTearDown(() => tester.runAsync(h.dispose));
    final controller =
        AppController(
            bridge: WebViewBridge(),
            credentials: CredentialStore(),
            openings: OpeningRepository(),
            objectivesStore: MemObjectivesStore(),
          )
          ..session = h.session
          ..platform = platform;
    final router = GoRouter(
      initialLocation: '/game',
      routes: [
        GoRoute(path: '/game', builder: (_, _) => const GameScreen()),
        GoRoute(path: '/lobby', builder: (_, _) => const Text('LOBBY')),
        GoRoute(
          path: '/replay',
          builder: (_, s) => Text('REPLAY ${s.uri.queryParameters['id']}'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    return h;
  }

  testWidgets('leaving a live game asks first, then resigns it', (
    tester,
  ) async {
    final h = await pump(tester, ChessPlatform.lichess);
    expect(find.byTooltip('Offer draw'), findsOneWidget);

    await tester.tap(find.byTooltip('Lobby'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('LEAVE THIS GAME?'), findsOneWidget);
    expect(find.textContaining('resigns this game on the site'), findsOne);

    await tester.tap(find.text('STAY'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(h.adapter.resigns, 0);
    expect(find.text('LOBBY'), findsNothing);

    await tester.tap(find.byTooltip('Lobby'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('leave-resign')));
    await tester.pump();
    expect(h.adapter.resigns, 1);
    await tester.runAsync(
      () => h.emit(const GameOverEvent(result: 'You resigned')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('LOBBY'), findsOneWidget);
    expect(h.session.phase, SessionPhase.lobby);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('review & replay opens the finished game in Playback', (
    tester,
  ) async {
    final h = await pump(tester, ChessPlatform.practice);
    await tester.runAsync(() => h.play(['e4', 'e5']));
    await tester.runAsync(
      () => h.emit(const GameOverEvent(result: 'White wins on time')),
    );
    await tester.pump(const Duration(seconds: 1));
    final id = h.session.record?.id;
    expect(id, isNotNull);

    final replay = find.byKey(const ValueKey('post-game-replay'));
    await tester.ensureVisible(replay);
    await tester.pump();
    await tester.tap(replay);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('REPLAY $id'), findsOneWidget);
    expect(h.session.phase, SessionPhase.lobby);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('practice has no draw offer', (tester) async {
    await pump(tester, ChessPlatform.practice);
    expect(find.byTooltip('Offer draw'), findsNothing);
    expect(find.byTooltip('Resign'), findsOneWidget);
  });
}
