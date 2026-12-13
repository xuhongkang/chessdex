import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/home_screen.dart';
import 'package:chessdex/ui/screens/lobby_screen.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  Future<void> pump(
    WidgetTester tester,
    Widget screen,
    Size size, {
    GameSession? session,
    ChessPlatform? platform,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller =
        AppController(
            bridge: WebViewBridge(),
            credentials: CredentialStore(),
            openings: OpeningRepository(),
            objectivesStore: MemObjectivesStore(),
          )
          ..session = session
          ..platform = platform;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp(theme: AppTheme.dark(), home: screen),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(1440, 900)),
  ]) {
    testWidgets('home renders on $name', (tester) async {
      await pump(tester, const HomeScreen(), size);
      expect(tester.takeException(), isNull);
      expect(find.text('ChessDex', findRichText: true), findsOneWidget);
    });

    testWidgets('practice lobby renders on $name', (tester) async {
      final adapter = MockDomAdapter();
      addTearDown(() => tester.runAsync(adapter.dispose));
      final session = GameSession(
        adapter: adapter,
        openings: OpeningRepository(),
        objectivesStore: MemObjectivesStore(),
      )..enterLobbyLocally('You');
      await pump(
        tester,
        const LobbyScreen(),
        size,
        session: session,
        platform: ChessPlatform.practice,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
