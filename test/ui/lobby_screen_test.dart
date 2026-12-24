import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/lobby_screen.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() {
    FeedbackSystem.instance.debugSink = (_) {};
    AppSettings.instance.update(opponent: PracticeOpponent.tommy.name);
  });
  tearDown(() {
    FeedbackSystem.instance.debugSink = null;
    AppSettings.instance.update(opponent: PracticeOpponent.tommy.name);
  });

  testWidgets(
    'picking an opponent mid-game stays in the lobby with the new pick',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final h = (await tester.runAsync(SessionHarness.start))!;
      addTearDown(() => tester.runAsync(h.dispose));
      expect(h.session.phase, SessionPhase.playing);

      final controller =
          AppController(
              bridge: WebViewBridge(),
              credentials: CredentialStore(),
              openings: OpeningRepository(),
              objectivesStore: MemObjectivesStore(),
            )
            ..session = h.session
            ..platform = ChessPlatform.practice;

      final router = GoRouter(
        initialLocation: '/lobby',
        routes: [
          GoRoute(path: '/lobby', builder: (_, _) => const LobbyScreen()),
          GoRoute(path: '/game', builder: (_, _) => const Text('IN_GAME')),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appControllerProvider.overrideWith((_) => controller)],
          child: MaterialApp.router(
            theme: AppTheme.dark(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(LobbyScreen), findsOneWidget);

      // Same notify path as tapping a card while the old game is still
      // marked playing — must not bounce to /game.
      h.session.selectPracticeOpponent(PracticeOpponent.ellie);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('IN_GAME'), findsNothing, reason: 'stayed in the lobby');
      expect(find.byType(LobbyScreen), findsOneWidget);
      expect(h.session.practiceOpponent, PracticeOpponent.ellie);
    },
  );

  testWidgets('objective tags filter the coaches; new players see a hint', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(PracticeProgress.instance.reset);
    PracticeProgress.instance.reset();

    final h = (await tester.runAsync(SessionHarness.start))!;
    addTearDown(() => tester.runAsync(h.dispose));
    await tester.runAsync(h.session.returnToLobby);
    final controller =
        AppController(
            bridge: WebViewBridge(),
            credentials: CredentialStore(),
            openings: OpeningRepository(),
            objectivesStore: MemObjectivesStore(),
          )
          ..session = h.session
          ..platform = ChessPlatform.practice;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp(theme: AppTheme.dark(), home: const LobbyScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('browse-coaches')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(
        const ValueKey('coach-filter-recommended'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    for (final c in CoachId.values) {
      expect(
        find.byKey(ValueKey('coach-${c.name}'), skipOffstage: false),
        findsOneWidget,
        reason: 'every coach before a tag is picked',
      );
    }

    final tag = find.byKey(const ValueKey('coach-filter-counter'));
    await tester.ensureVisible(tag);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(tag);
    await tester.pump(const Duration(milliseconds: 300));
    for (final c in CoachId.values) {
      expect(
        find.byKey(ValueKey('coach-${c.name}'), skipOffstage: false),
        c.objectives.contains(Objective.counter)
            ? findsOneWidget
            : findsNothing,
        reason: c.name,
      );
    }
    expect(
      find.byKey(const ValueKey('coach-none'), skipOffstage: false),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('picking a lower-tier opponent keeps the card on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(PracticeProgress.instance.reset);
    PracticeProgress.instance.reset([
      PracticeOpponent.tommy,
      PracticeOpponent.ellie,
      PracticeOpponent.aisha,
      PracticeOpponent.jun,
      PracticeOpponent.nadia,
      PracticeOpponent.marcus,
      PracticeOpponent.hoffmann,
      PracticeOpponent.benny,
      PracticeOpponent.lupe,
      PracticeOpponent.rahul,
    ]);

    final adapter = MockDomAdapter();
    addTearDown(() => tester.runAsync(adapter.dispose));
    final session = GameSession(
      adapter: adapter,
      openings: OpeningRepository(),
      objectivesStore: MemObjectivesStore(),
    )..enterLobbyLocally('You');
    session.selectTimeControl(adapter.timeControls().first);
    final controller =
        AppController(
            bridge: WebViewBridge(),
            credentials: CredentialStore(),
            openings: OpeningRepository(),
            objectivesStore: MemObjectivesStore(),
          )
          ..session = session
          ..platform = ChessPlatform.practice;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp(theme: AppTheme.dark(), home: const LobbyScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('tier-king')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('opponent-kofi')));
    await tester.pump(const Duration(milliseconds: 100));

    expect(session.practiceOpponent, PracticeOpponent.kofi);
    expect(find.byKey(const ValueKey('opponent-profile')), findsOneWidget);
    expect(find.text(PracticeOpponent.kofi.blurb), findsOneWidget);
    final profile = tester.getRect(
      find.byKey(const ValueKey('opponent-profile')),
    );
    expect(profile.top, greaterThanOrEqualTo(0));
    expect(profile.bottom, lessThanOrEqualTo(900));
  });

  test('returnToLobby leaves a playing practice game', () async {
    final h = await SessionHarness.start();
    addTearDown(h.dispose);
    expect(h.session.phase, SessionPhase.playing);
    await h.session.returnToLobby();
    expect(h.session.phase, SessionPhase.lobby);
  });
}
