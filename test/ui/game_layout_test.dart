import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/game_screen.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  // Desktop windows get the board plus two full-height columns from about
  // 1100 wide; only the minimum window falls back to one.
  const sizes = [
    (Size(1024, 720), 'layout-one-column'),
    (Size(1100, 760), 'layout-two-columns'),
    (Size(1280, 720), 'layout-two-columns'),
    (Size(1280, 800), 'layout-two-columns'),
    (Size(1440, 920), 'layout-two-columns'),
    (Size(1920, 1080), 'layout-two-columns'),
  ];
  for (final (size, layout) in sizes) {
    testWidgets('$size mid-game: $layout, nothing overflows', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = (await tester.runAsync(
        () => SessionHarness.start(platform: ChessPlatform.practice),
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
            ..platform = ChessPlatform.practice;
      final router = GoRouter(
        initialLocation: '/game',
        routes: [GoRoute(path: '/game', builder: (_, _) => const GameScreen())],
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
      await tester.runAsync(
        () => h.play(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.runAsync(
        () => h.play([
          'b4',
          'Bxb4',
          'c3',
          'Ba5',
          'd4',
          'exd4',
          'O-O',
          'd3',
          'Qb3',
          'Qf6',
          'e5',
          'Qg6',
          'Re1',
          'Nge7',
          'Ba3',
          'b5',
        ]),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(ValueKey(layout)), findsOneWidget);
      // Lets the longest opponent line finish typing, then any late
      // animation the background analysis started.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
