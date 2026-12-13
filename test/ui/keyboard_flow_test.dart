import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/lobby_screen.dart';
import 'package:chessdex/ui/screens/sign_in_screen.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

/// Keyboard-only flows: no taps anywhere.
void main() {
  setUp(() {
    FeedbackSystem.instance.debugSink = (_) {};
    AppSettings.instance.update(opponent: PracticeOpponent.tommy.name);
  });
  tearDown(() {
    FeedbackSystem.instance.debugSink = null;
    AppSettings.instance.update(opponent: PracticeOpponent.tommy.name);
  });

  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    GameSession? session,
    ChessPlatform? platform,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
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
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('HOME')),
        GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
        GoRoute(path: '/lobby', builder: (_, _) => const LobbyScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  FocusNode? primary() => FocusManager.instance.primaryFocus;
  bool typing() =>
      primary()?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
  String? focusedButton() =>
      primary()?.context?.findAncestorWidgetOfExactType<PxButton>()?.title;

  Set<String> focusedKeys() {
    final keys = <String>{};
    primary()?.context?.visitAncestorElements((e) {
      if (e.widget.key case ValueKey<String>(:final value)) keys.add(value);
      return true;
    });
    return keys;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('sign-in: letters type, Esc leaves the field, Esc goes back', (
    tester,
  ) async {
    await pumpAt(tester, '/sign-in');
    expect(typing(), isTrue, reason: 'username field starts focused');

    for (final k in [
      LogicalKeyboardKey.keyW,
      LogicalKeyboardKey.keyS,
      LogicalKeyboardKey.keyM,
      LogicalKeyboardKey.keyV,
    ]) {
      await press(tester, k);
    }
    expect(typing(), isTrue, reason: 'WASD / M / V do not steal typing');
    final music = FeedbackSystem.instance.settings.musicEnabled;
    expect(find.byType(SignInScreen), findsOneWidget);

    await press(tester, LogicalKeyboardKey.tab);
    expect(typing(), isTrue, reason: 'Tab reaches the password field');

    await press(tester, LogicalKeyboardKey.escape);
    expect(typing(), isFalse);
    expect(find.byType(SignInScreen), findsOneWidget);

    await press(tester, LogicalKeyboardKey.keyM);
    expect(FeedbackSystem.instance.settings.musicEnabled, isNot(music));
    await press(tester, LogicalKeyboardKey.keyM);

    await press(tester, LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('sign-in: Tab walks every control down to Continue', (
    tester,
  ) async {
    await pumpAt(tester, '/sign-in');
    for (var i = 0; i < 6 && focusedButton() != 'Continue'; i++) {
      await press(tester, LogicalKeyboardKey.tab);
    }
    expect(focusedButton(), 'Continue');
  });

  testWidgets('lobby: Play has focus, WASD moves it, Esc goes home', (
    tester,
  ) async {
    final adapter = MockDomAdapter();
    addTearDown(() => tester.runAsync(adapter.dispose));
    final session = GameSession(
      adapter: adapter,
      openings: OpeningRepository(),
      objectivesStore: MemObjectivesStore(),
    )..enterLobbyLocally('You');
    await pumpAt(
      tester,
      '/lobby',
      session: session,
      platform: ChessPlatform.practice,
    );
    expect(focusedButton(), isNull, reason: 'no time yet: Play is off');
    await press(tester, LogicalKeyboardKey.enter);
    expect(session.selectedTimeControl, isNotNull, reason: 'Enter picks it');
    await tester.pumpWidget(Container());
    await pumpAt(
      tester,
      '/lobby',
      session: session,
      platform: ChessPlatform.practice,
    );
    expect(focusedButton(), startsWith('Play'));

    for (var i = 0; i < 8 && !focusedKeys().contains('loadout-opponent'); i++) {
      await press(tester, LogicalKeyboardKey.keyW);
    }
    expect(focusedKeys(), contains('loadout-opponent'));

    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      focusedKeys(),
      contains('opponent-tommy'),
      reason: 'Enter on a section lands on its current pick',
    );

    await press(tester, LogicalKeyboardKey.keyD);
    expect(focusedKeys(), contains('opponent-ellie'));
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 100));
    expect(session.practiceOpponent, PracticeOpponent.ellie);
    expect(
      focusedKeys(),
      contains('opponent-ellie'),
      reason: 'focus stays on the new pick',
    );

    await press(tester, LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('HOME'), findsOneWidget);
  });
}
