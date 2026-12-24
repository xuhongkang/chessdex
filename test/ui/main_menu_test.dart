import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/home_screen.dart';
import 'package:chessdex/ui/screens/town_screen.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() {
    FeedbackSystem.instance.debugSink = null;
    AppSettings.instance.townMap = false;
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = AppController(
      bridge: WebViewBridge(),
      credentials: CredentialStore(),
      openings: OpeningRepository(),
      objectivesStore: MemObjectivesStore(),
    );
    Widget stub(String name) => Scaffold(body: Text('at $name'));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        for (final r in ['puzzles', 'replay', 'database', 'sign-in', 'lobby'])
          GoRoute(path: '/$r', builder: (_, _) => stub(r)),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('menu order and the merged online entry', (tester) async {
    await pump(tester);
    final keys = [
      for (final k in ['practice', 'puzzles', 'online', 'playback', 'database'])
        find.byKey(ValueKey('menu-$k')),
    ];
    final ys = [for (final k in keys) tester.getTopLeft(k).dy];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(find.text('Lichess'), findsNothing);

    await tester.tap(keys[2]);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('online-lichess')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-chesscom')), findsOneWidget);
    await tester.tap(find.text('Cancel'.toUpperCase()).hitTestable().first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('online-lichess')), findsNothing);

    await tester.tap(keys[1]);
    await settle(tester);
    expect(find.text('at puzzles'), findsOneWidget);
  });

  testWidgets('the town replaces the menu and opens places', (tester) async {
    AppSettings.instance.townMap = true;
    await pump(tester);
    expect(find.byType(TownScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-practice')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('town-database')));
    await settle(tester);
    expect(find.text('at database'), findsOneWidget);
  });
}
