import 'package:chess/chess.dart' as ch;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/chess_board.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/game_screen.dart';
import 'package:chessdex/ui/widgets/opening_cards_panel.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  Future<SessionHarness> pumpGame(
    WidgetTester tester,
    Size size, {
    bool book = false,
    bool safety = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final h = (await tester.runAsync(() => SessionHarness.start(book: book)))!;
    addTearDown(() => tester.runAsync(h.dispose));
    h.session.safetyOff = !safety;
    final controller = AppController(
      bridge: WebViewBridge(),
      credentials: CredentialStore(),
      openings: OpeningRepository(),
      objectivesStore: MemObjectivesStore(),
    )..session = h.session;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp(theme: AppTheme.dark(), home: const GameScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    return h;
  }

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('tablet', const Size(820, 1180)),
    ('desktop', const Size(1440, 900)),
  ]) {
    testWidgets('lays out without overflow on $name', (tester) async {
      final h = await pumpGame(tester, size);
      await tester.runAsync(() => h.play(['e4', 'e5']));
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.byType(ChessBoardView), findsOneWidget);
      expect(find.text('YOUR MOVE'), findsOneWidget);
      final board = tester.getSize(find.byType(ChessBoardView));
      expect(board.width, board.height);
      expect(board.width % 8, 0);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  Future<void> type(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final k in keys) {
      await tester.sendKeyEvent(k);
      await tester.pump();
    }
  }

  testWidgets('a move typed in notation plays on Enter', (tester) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    await type(tester, [
      LogicalKeyboardKey.keyN,
      LogicalKeyboardKey.keyF,
      LogicalKeyboardKey.digit3,
    ]);
    expect(find.byKey(const ValueKey('move-entry')), findsOneWidget);
    expect(find.text('Enter plays Nf3'), findsOneWidget);

    await type(tester, [LogicalKeyboardKey.enter]);
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(h.adapter.played, ['g1f3']);
    expect(find.byKey(const ValueKey('move-entry')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('right-click off the board clears arrows and highlights', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    final board = tester.getRect(find.byType(ChessBoardView));

    await tester.tapAt(
      board.topLeft + Offset(board.width / 16, board.height / 16),
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    expect(h.session.highlights, hasLength(1));

    h.session.arrows = const [BoardArrow(from: 'e2', to: 'e4')];
    await tester.tapAt(
      Offset(board.right + 40, board.center.dy),
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    expect(h.session.highlights, isEmpty);
    expect(h.session.arrows, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Fundamentals skips "Is it safe?" on the first move', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(390, 844), safety: true);
    h.session.objectives.trained = const [Objective.fundamentals];
    await tester.pump(const Duration(milliseconds: 300));

    await type(tester, const [
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.enter,
    ]);
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('safety-check')), findsNothing);
    expect(h.adapter.played, ['e2e4']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Fundamentals asks "Is it safe?" before a move goes out', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(390, 844), safety: true);
    h.session.objectives.trained = const [Objective.fundamentals];
    await tester.runAsync(() => h.play(['e4', 'e5', 'Nf3', 'Nc6']));
    await tester.pump(const Duration(milliseconds: 300));

    Future<void> enter(List<LogicalKeyboardKey> keys) async {
      await type(tester, [...keys, LogicalKeyboardKey.enter]);
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 600));
    }

    const ng5 = [
      LogicalKeyboardKey.keyN,
      LogicalKeyboardKey.keyG,
      LogicalKeyboardKey.digit5,
    ];
    await enter(ng5);
    expect(find.byKey(const ValueKey('safety-check')), findsOneWidget);
    expect(find.textContaining('knight on g5'), findsOneWidget);
    expect(find.textContaining('Qxg5'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('safety-back')));
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(h.adapter.played, isEmpty);
    expect(find.byKey(const ValueKey('safety-check')), findsNothing);

    await enter(ng5);
    await tester.tap(find.byKey(const ValueKey('safety-stop')));
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(milliseconds: 600));
    expect(h.adapter.played, ['f3g5']);
    expect(h.session.safetyOff, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('two knights on one square ask which one', (tester) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    await tester.runAsync(() => h.play(['d4', 'a6', 'Nf3', 'a5']));
    await tester.pump(const Duration(milliseconds: 300));

    await type(tester, [
      LogicalKeyboardKey.keyN,
      LogicalKeyboardKey.keyD,
      LogicalKeyboardKey.digit2,
    ]);
    expect(find.text('Which one?'), findsOneWidget);
    expect(find.byKey(const ValueKey('move-choice-Nbd2')), findsOneWidget);
    expect(find.byKey(const ValueKey('move-choice-Nfd2')), findsOneWidget);

    await type(tester, [LogicalKeyboardKey.enter]);
    expect(find.text('Which one? Press a number'), findsOneWidget);
    expect(h.adapter.played, isEmpty);

    await tester.tap(find.byKey(const ValueKey('move-choice-Nfd2')));
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(h.adapter.played, ['f3d2']);
    await tester.pump(const Duration(seconds: 5));
  });

  for (final (name, size) in const [
    ('desktop', Size(1440, 900)),
    ('laptop', Size(1024, 640)),
    ('phone', Size(390, 844)),
  ]) {
    testWidgets('the move entry never covers the board on $name', (
      tester,
    ) async {
      final h = await pumpGame(tester, size);
      await tester.runAsync(() => h.play(['d4', 'a6', 'Nf3', 'a5']));
      await tester.pump(const Duration(milliseconds: 300));
      await type(tester, [LogicalKeyboardKey.keyN, LogicalKeyboardKey.keyD]);

      final board = tester.getRect(find.byType(ChessBoardView));
      final entry = tester.getRect(find.byKey(const ValueKey('move-entry')));
      expect(board.overlaps(entry), isFalse, reason: '$board vs $entry');
      expect(board.width, greaterThan(size.width * 0.3));
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('hovering a marked square lights its objective, no bubble', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    await tester.runAsync(() => h.play(['d4', 'a6']));
    await tester.pump(const Duration(milliseconds: 300));

    final objs = h.session.objectives;
    final marks = objs.boardMarks;
    expect(marks, isNotEmpty);
    final sq = marks.keys.first;
    final board = tester.getRect(find.byType(ChessBoardView));
    final cell = board.width / 8;
    final file = sq.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final rank = int.parse(sq[1]);
    final at = board.topLeft + Offset((file + 0.5) * cell, (8.5 - rank) * cell);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: at);
    await mouse.moveTo(at);
    await tester.pump();
    expect(objs.markFocus.value, {for (final b in marks[sq]!) b.task.key});
    expect(find.byKey(const ValueKey('objective-label')), findsNothing);
    final first = marks[sq]!.first;
    expect(
      find.byKey(ValueKey('objective-mark-${first.objective.name}')),
      findsWidgets,
    );

    await mouse.moveTo(Offset(board.right + 40, board.top + 10));
    await tester.pump();
    expect(objs.markFocus.value, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('resign asks for confirmation first', (tester) async {
    final h = await pumpGame(tester, const Size(1440, 900));

    await tester.tap(find.byTooltip('Resign'));
    await tester.pump();
    expect(find.text('SURE?'), findsOneWidget);
    expect(h.adapter.resigns, 0);

    await tester.tap(find.byTooltip('Resign'));
    await tester.pump();
    expect(find.text('SURE?'), findsNothing);
    expect(h.adapter.resigns, 1);
    await tester.pump(const Duration(seconds: 4));
  });

  const french =
      'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R w KQkq - 0 6';

  void middlegame(SessionHarness h, List<Objective> objectives) {
    h.session.objectives
      ..trained = objectives
      ..states = {}
      ..refresh(
        chess: ch.Chess()..load(french),
        phase: GamePhase.middlegame,
        playerIsWhite: true,
        uciMoves: List.filled(12, 'a1a1'),
        openings: OpeningRepository(),
      );
  }

  testWidgets('a quick check is one click and steers the objective', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    middlegame(h, const [Objective.control]);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('quick-check-control')), findsOneWidget);
    expect(find.textContaining('How open is the center?'), findsOneWidget);
    // Actions mode: the pending check replaces the objective cards.
    expect(find.byKey(const ValueKey('actions-mode')), findsOneWidget);
    expect(find.byKey(const ValueKey('objective-control')), findsNothing);
    expect(find.text('OBJECTIVES'), findsOneWidget);

    // The answer stays in task mode and plays out in stages: what you said,
    // what the board says, a tip, then the task it leads to.
    await tester.tap(find.byKey(const ValueKey('quick-control-open')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('quick-check-control')), findsNothing);
    expect(find.byKey(const ValueKey('actions-mode')), findsOneWidget);
    expect(find.byKey(const ValueKey('objective-control')), findsNothing);
    expect(find.text('YOU SAID OPEN'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('BOARD SAYS CLOSED'), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback-tip-control')), findsOne);
    expect(find.byKey(const ValueKey('feedback-next-control')), findsOne);
    final s = h.session.objectives.stateOf(Objective.control);
    expect(s.tasks.map((t) => t.id), contains(TaskId.aimGoodBishop));

    await tester.tap(find.byKey(const ValueKey('feedback-ok-control')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('actions-mode')), findsNothing);
    expect(
      find.textContaining('Open · bishops & lines', findRichText: true),
      findsOneWidget,
    );

    // The follow-up is a different question, from the next lens in turn.
    await tester.tap(find.byKey(const ValueKey('objective-reread-control')));
    await tester.pump(const Duration(milliseconds: 300));
    final next = s.prompt!;
    expect(next.question, isNot('How open is the center?'));
    expect(find.textContaining(next.question), findsOne);
    expect(find.textContaining('How open is the center?'), findsNothing);
    final pick = next.options.first.id;
    await tester.tap(find.byKey(ValueKey('quick-control-$pick')));
    await tester.pump(const Duration(seconds: 3));
    expect(s.due, isFalse);
    expect(s.read, pick);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the board\'s answer closes itself after a while', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    middlegame(h, const [Objective.control]);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('quick-control-open')));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('objective-verdict-control')), findsOne);
    expect(find.byKey(const ValueKey('feedback-timer-control')), findsOne);

    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byKey(const ValueKey('objective-verdict-control')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('objective-control')), findsOne);
    expect(h.session.objectives.actions, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('later moves the check aside without blocking the board', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(390, 844));
    middlegame(h, const [Objective.control, Objective.pressure]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.session.objectives.dueCheck, Objective.control);
    // On phones the check sits above the tabs, whatever tab is open.
    await tester.tap(find.text('MOVES'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('quick-check-control')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quick-check-later-control')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('quick-check-control')), findsNothing);
    expect(h.session.objectives.dueCheck, Objective.pressure);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('game over shows results with a way to replay the game', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    await tester.runAsync(
      () => h.emit(const GameOverEvent(result: 'You won by resignation')),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('VICTORY'), findsOneWidget);
    expect(find.text('PLAY AGAIN'), findsOneWidget);
    expect(find.byKey(const ValueKey('post-game-replay')), findsOneWidget);
    expect(find.text('REVIEW BOARD'), findsNothing);
    expect(find.byTooltip('Results'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('objectives stay in view and follow the book plan', (
    tester,
  ) async {
    final h = await pumpGame(tester, const Size(1440, 900), book: true);
    await tester.runAsync(() => h.play(['e4', 'e5']));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('OBJECTIVES'), findsOneWidget);
    expect(find.text('BOOK MOVES'), findsOneWidget);
    final lead = h.session.objectives.trained.first;
    final panel = find
        .descendant(
          of: find.byType(GoalsPanel),
          matching: find.byType(Scrollable),
        )
        .first;
    final scroll = tester.state<ScrollableState>(panel).position;
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('objective-${lead.name}')),
      120,
      scrollable: panel,
    );
    expect(find.byKey(ValueKey('objective-${lead.name}')), findsOneWidget);
    // The title and stage stay pinned while the cards scroll.
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    expect(find.text('OBJECTIVES').hitTestable(), findsOneWidget);
    scroll.jumpTo(0);
    await tester.pump();

    // Hovering a book card previews the plan that move leads to.
    final first = h.session.openingCards.first.moveSan;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text(first).first));
    await tester.pump();
    expect(find.byKey(const ValueKey('plan-preview')), findsOneWidget);
    expect(find.text('IF YOU PLAY $first'), findsOneWidget);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.byKey(const ValueKey('plan-preview')), findsNothing);

    await tester.runAsync(() => h.play(['f4', 'exf4']));
    await tester.pump(const Duration(milliseconds: 300));
    // Pending checks hold the panel in actions mode; set them aside.
    for (final c in h.session.objectives.dueChecks) {
      h.session.objectives.snoozeCheck(c);
    }
    h.session.objectives.notifyListeners();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.session.objectives.plan, OpeningPlan.aggro);
    expect(find.byKey(const ValueKey('plan-card')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('plan-card')),
        matching: find.text('AGGRO'),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  for (final (name, size) in [
    ('desktop', const Size(1440, 900)),
    ('phone', const Size(390, 844)),
  ]) {
    testWidgets('out of the book, its slot becomes a lesson on $name', (
      tester,
    ) async {
      final h = await pumpGame(tester, size, book: true);
      await tester.runAsync(() => h.play(['e4', 'e5']));
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.session.outOfBook, isFalse);
      expect(find.text('LESSON'), findsNothing);

      await tester.runAsync(() => h.play(['h4', 'h5']));
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.session.outOfBook, isTrue);
      expect(find.text('BOOK MOVES'), findsNothing);
      expect(find.text('BOOK'), findsNothing);
      expect(find.text('LESSON'), findsOneWidget);
      if (name == 'phone') {
        await tester.tap(find.text('LESSON'));
        await tester.pump(const Duration(milliseconds: 300));
      }
      final lead = h.session.objectives.ordered.firstWhere(
        (c) => h.session.objectives.stateOf(c).awake,
      );
      expect(find.byKey(const ValueKey('objective-lesson')), findsOneWidget);
      final branch = h.session.objectives.stateOf(lead).branchDef;
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('lesson-branch'))).data,
        branch.title,
      );
      await tester.scrollUntilVisible(
        find.text(branch.theory),
        60,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('objective-lesson')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(branch.theory), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('the accuracy letter sounds its rises and drops', (tester) async {
    final heard = <FeedbackIntent>[];
    FeedbackSystem.instance.debugSink = heard.add;
    final h = await pumpGame(tester, const Size(1440, 900));
    await tester.runAsync(() => h.play(['e4', 'Nf6']));
    await tester.pump(const Duration(milliseconds: 300));
    heard.clear();

    await tester.runAsync(() => h.play(['Qg4']));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      heard.where((i) => i.name.startsWith('accuracyDown')),
      hasLength(1),
      reason: 'hanging the queen drops the letter',
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a fork gets called out and graded on the board', (tester) async {
    final h = await pumpGame(tester, const Size(1440, 900));
    await tester.runAsync(() => h.play(['Nc3', 'e5', 'Nb5', 'd6', 'Nxc7+']));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('FORK!'), findsOneWidget);
    expect(find.byKey(const ValueKey('grade-coin')), findsOneWidget);
    expect(h.session.lastInsight?.grade, MoveGrade.mistake);
    await tester.pump(const Duration(seconds: 3));
  });
}
