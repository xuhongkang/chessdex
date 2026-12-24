@Tags(['visual'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/board/chess_board.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/puzzles/puzzle.dart';
import 'package:chessdex/puzzles/puzzle_progress.dart';
import 'package:chessdex/puzzles/puzzle_screen.dart';
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/database_screen.dart';
import 'package:chessdex/ui/screens/game_screen.dart';
import 'package:chessdex/ui/screens/home_screen.dart';
import 'package:chessdex/ui/screens/lobby_screen.dart';
import 'package:chessdex/ui/screens/playback_screen.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_theme.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';

import '../support/fake_session.dart';

/// Renders screens with the bundled pixel fonts into build/screens/*.png.
/// Run: flutter test --tags visual test/visual
/// Other languages: CHESSDEX_LANG=zh_Hans (zh_Hant, fr, ru, es) writes to
/// build/screens/<code>/ instead.
final _language = AppLanguage.values.firstWhere(
  (l) => l.code == Platform.environment['CHESSDEX_LANG'],
  orElse: () => AppLanguage.en,
);
final _outDir = _language == AppLanguage.en
    ? 'build/screens'
    : 'build/screens/${_language.code}';

Future<void> _loadFonts() async {
  for (final (family, path) in [
    (AppType.displayFamily, 'assets/fonts/PressStart2P-Regular.ttf'),
    (AppType.bodyFamily, 'assets/fonts/Jersey10-Regular.ttf'),
    (AppType.pixelSC, 'assets/fonts/FusionPixel-SC.otf'),
    (AppType.pixelTC, 'assets/fonts/FusionPixel-TC.otf'),
  ]) {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('$_outDir/$name.png')..createSync(recursive: true);
    out.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    await I18n.instance.use(_language);
  });
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});

  Future<void> pump(
    WidgetTester tester,
    Widget screen,
    Size size, {
    GameSession? session,
    ChessPlatform? platform,
    OpeningRepository? openings,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller =
        AppController(
            bridge: WebViewBridge(),
            credentials: CredentialStore(),
            openings: openings ?? OpeningRepository(),
            objectivesStore: MemObjectivesStore(),
          )
          ..session = session
          ..platform = platform
          ..openingsReady = openings != null;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: ProviderScope(
          overrides: [appControllerProvider.overrideWith((_) => controller)],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            home: screen,
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final context = tester.element(find.byType(Scaffold).first);
      for (final c in CoachId.values) {
        await precacheImage(
          AssetImage('assets/coaches/${c.sprite}.png'),
          context,
        );
      }
      for (final o in PracticeOpponent.values) {
        await precacheImage(AssetImage(o.asset), context);
      }
    });
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  for (final (name, size) in [
    ('desktop', const Size(1440, 900)),
    ('wide', const Size(1920, 1080)),
    ('phone', const Size(390, 844)),
  ]) {
    testWidgets('home $name', (tester) async {
      await pump(tester, const HomeScreen(), size);
      await _capture(tester, 'home_$name');
    });

    testWidgets('town $name', (tester) async {
      AppSettings.instance.townMap = true;
      addTearDown(() => AppSettings.instance.townMap = false);
      await pump(tester, const HomeScreen(), size);
      await _capture(tester, 'town_$name');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'town_focus_$name');
    });

    testWidgets('online picker $name', (tester) async {
      await pump(tester, const HomeScreen(), size);
      await tester.tap(find.byKey(const ValueKey('menu-online')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'online_picker_$name');
    });

    testWidgets('puzzles $name', (tester) async {
      PuzzleProgress.instance.reset();
      final bank = PuzzleBank(
        PuzzleBank.parse(File('assets/puzzles/puzzles.csv').readAsStringSync()),
      );
      await pump(tester, PuzzleScreen(bank: bank), size);
      await tester.pump(const Duration(seconds: 1));
      await _capture(tester, 'puzzles_$name');
      await tester.tap(find.text(tr('Themes').toUpperCase()));
      await tester.pump(const Duration(milliseconds: 300));
      await _capture(tester, 'puzzles_themes_$name');
    });

    testWidgets('lobby ghost $name', (tester) async {
      final adapter = MockDomAdapter();
      addTearDown(() => tester.runAsync(adapter.dispose));
      final session = GameSession(
        adapter: adapter,
        openings: OpeningRepository(),
        objectivesStore: MemObjectivesStore(),
      )..enterLobbyLocally('You');
      session.selectTimeControl(adapter.timeControls().first);
      session.selectGhost(
        Ghost(
          site: ChessPlatform.lichess,
          name: 'DrNykterstein',
          rating: 2650,
          book: OpeningTree.fromLines([
            ['e2e4', 'c7c5'],
          ], white: false),
          games: 212,
          secondsPerMove: 4.2,
        ),
      );
      await pump(
        tester,
        const LobbyScreen(),
        size,
        session: session,
        platform: ChessPlatform.practice,
      );
      await _capture(tester, 'lobby_ghost_$name');
      await tester.ensureVisible(find.byKey(const ValueKey('ghost-profile')));
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'lobby_ghost_profile_$name');
    });

    testWidgets('lobby $name', (tester) async {
      final adapter = MockDomAdapter();
      addTearDown(() => tester.runAsync(adapter.dispose));
      final session = GameSession(
        adapter: adapter,
        openings: OpeningRepository(),
        objectivesStore: MemObjectivesStore(),
      )..enterLobbyLocally('You');
      session.selectTimeControl(adapter.timeControls().first);
      PracticeProgress.instance.reset([
        PracticeOpponent.tommy,
        PracticeOpponent.kai,
        PracticeOpponent.aisha,
      ]);
      addTearDown(PracticeProgress.instance.reset);
      session.selectPracticeOpponent(PracticeOpponent.bea);
      await pump(
        tester,
        const LobbyScreen(),
        size,
        session: session,
        platform: ChessPlatform.practice,
      );
      await _capture(tester, 'lobby_$name');
      await tester.ensureVisible(
        find.byKey(const ValueKey('opponent-profile')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'lobby_opponents_$name');
      await tester.ensureVisible(find.byKey(const ValueKey('tier-rook')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('tier-rook')));
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'lobby_tiers_$name');
      if (find.byKey(const ValueKey('browse-coaches')).evaluate().isNotEmpty) {
        await tester.ensureVisible(
          find.byKey(const ValueKey('browse-coaches')),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const ValueKey('browse-coaches')));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(find.byKey(const ValueKey('coach-lee')));
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'lobby_coaches_$name');
      await tester.ensureVisible(find.byKey(const ValueKey('coach-none')));
      await tester.pump(const Duration(milliseconds: 100));
      await _capture(tester, 'lobby_coaches_more_$name');
    });

    testWidgets('game $name', (tester) async {
      final h = (await tester.runAsync(
        () => SessionHarness.start(book: true),
      ))!;
      addTearDown(() => tester.runAsync(h.dispose));
      await pump(
        tester,
        const GameScreen(),
        size,
        session: h.session,
        platform: ChessPlatform.practice,
      );
      await tester.runAsync(
        () => h.play(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']),
      );
      await tester.runAsync(
        () => h.emit(const ClocksEvent(white: '4:31', black: '0:08')),
      );
      h.session.onSquareTap('f3');
      h.session.toggleHighlight('f7');
      h.session.beginArrow('f3');
      h.session.endArrow('g5');
      await tester.runAsync(h.session.coach.hint);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'game_$name');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('tactic $name', (tester) async {
      final h = (await tester.runAsync(
        () => SessionHarness.start(book: true),
      ))!;
      addTearDown(() => tester.runAsync(h.dispose));
      await pump(
        tester,
        const GameScreen(),
        size,
        session: h.session,
        platform: ChessPlatform.practice,
      );
      await tester.runAsync(
        () => h.play([
          'e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Nd4', 'Nxe5', 'Qg5', //
        ]),
      );
      await tester.runAsync(() => h.play(['Nxf7']));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'tactic_$name');
      await tester.pump(const Duration(seconds: 5));
    });

    Future<SessionHarness> midgame(WidgetTester tester) async {
      final h = (await tester.runAsync(
        () => SessionHarness.start(book: true),
      ))!;
      addTearDown(() => tester.runAsync(h.dispose));
      await pump(
        tester,
        const GameScreen(),
        size,
        session: h.session,
        platform: ChessPlatform.practice,
      );
      final objs = h.session.objectives
        ..trained = const [Objective.control, Objective.pressure]
        ..states = {};
      // A French Advance: the center locks and the structure matters.
      await tester.runAsync(
        () => h.play([
          'e4', 'e6', 'd4', 'd5', 'e5', 'c5', 'c3', 'Nc6', 'Nf3', 'Qb6', //
          'Bd3', 'Bd7', 'O-O', 'cxd4', 'cxd4', 'Nxd4', //
        ]),
      );
      expect(objs.dueCheck, isNotNull);
      return h;
    }

    testWidgets('quickcheck $name', (tester) async {
      await midgame(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'quickcheck_$name');
      await tester.pump(const Duration(seconds: 5));
    });

    for (final (name, size) in [
      (name, size),
      if (name == 'desktop') ('laptop', const Size(1024, 640)),
    ]) {
      testWidgets('typing $name', (tester) async {
        final h = (await tester.runAsync(SessionHarness.start))!;
        addTearDown(() => tester.runAsync(h.dispose));
        await pump(
          tester,
          const GameScreen(),
          size,
          session: h.session,
          platform: ChessPlatform.practice,
        );
        await tester.runAsync(() => h.play(['d4', 'a6', 'Nf3', 'a5']));
        for (final k in [
          LogicalKeyboardKey.keyN,
          LogicalKeyboardKey.keyD,
          LogicalKeyboardKey.digit2,
        ]) {
          await tester.sendKeyEvent(k);
        }
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        await _capture(tester, 'typing_$name');
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('lesson $name', (tester) async {
      final h = await midgame(tester);
      final objs = h.session.objectives;
      objs.answerCheck(Objective.control, 'closed');
      objs.dismissFeedback(Objective.control);
      await tester.runAsync(() => h.play(['Nxd4', 'Qxd4', 'Qe2', 'a6']));
      for (final c in objs.dueChecks) {
        objs.snoozeCheck(c);
      }
      objs.notifyListeners();
      expect(h.session.outOfBook, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      if (size.width < 600) {
        await tester.tap(find.text(tr('LESSON')));
      }
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'lesson_$name');

      if (size.width >= 600) {
        final sq = objs.boardMarks.keys.first;
        final board = tester.getRect(find.byType(ChessBoardView));
        final cell = board.width / 8;
        final at =
            board.topLeft +
            Offset(
              (sq.codeUnitAt(0) - 97 + 0.5) * cell,
              (8.5 - int.parse(sq[1])) * cell,
            );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: at);
        await mouse.moveTo(at);
        await tester.pump(const Duration(milliseconds: 100));
        await _capture(tester, 'marker_$name');
        await mouse.removePointer();
      }
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('objectives $name', (tester) async {
      final h = await midgame(tester);
      final objs = h.session.objectives;
      objs.answerCheck(Objective.control, 'open');
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'readfeedback_$name');
      objs.dismissFeedback(Objective.control);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final task = objs.stateOf(Objective.control).tasks.first;
      h.session.setKeywordEffect(
        KeywordBoardEffect(
          mode: KeywordBoardMode.highlight,
          highlightSquares: task.squares,
          arrows: task.arrows,
        ),
        owner: 'task',
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'objectives_$name');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('postgame $name', (tester) async {
      final h = await midgame(tester);
      await tester.runAsync(
        () => h.emit(const GameOverEvent(result: 'You won on time')),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'postgame_$name');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('settings $name', (tester) async {
      await pump(tester, const HomeScreen(), size);
      await tester.tap(find.byTooltip(tr('Settings')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _capture(tester, 'settings_$name');
    });

    for (final section in [
      DbSection.openings,
      DbSection.keywords,
      DbSection.objectives,
      DbSection.grades,
      DbSection.coaches,
      DbSection.famous,
      DbSection.tips,
    ]) {
      testWidgets('database ${section.name} $name', (tester) async {
        final openings = OpeningRepository();
        await tester.runAsync(openings.initFromAssets);
        await pump(
          tester,
          DatabaseScreen(initial: section),
          size,
          openings: openings,
        );
        if (section == DbSection.openings) {
          await tester.enterText(find.byType(TextField), 'najdorf');
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(
            find.textContaining(tr('Najdorf Variation').split(' ').last).first,
          );
          await tester.pump(const Duration(milliseconds: 300));
        }
        await _capture(tester, 'database_${section.name}_$name');
        if (section == DbSection.grades) {
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('db-tactic-checkmate')),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pump(const Duration(milliseconds: 200));
          await _capture(tester, 'database_grades_tactics_$name');
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('db-error-dubious')),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pump(const Duration(milliseconds: 200));
          await _capture(tester, 'database_grades_mistakes_$name');
        }
        if (section == DbSection.objectives) {
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('db-branch-control-maneuvering-closed')),
            300,
            maxScrolls: 200,
            scrollable: find.descendant(
              of: find.byKey(const ValueKey('db-scroll')),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          await _capture(tester, 'database_objectives_maneuvering_$name');
        }
        if (section == DbSection.keywords && name == 'desktop') {
          for (final id in ['storm', 'space', 'initiative', 'trap']) {
            await tester.tap(find.widgetWithText(PxChip, tr(id)).first);
            await tester.pump(const Duration(milliseconds: 200));
            await _capture(tester, 'keyword_${id}_$name');
          }
        }
        await tester.pump(const Duration(seconds: 2));
      });
    }

    for (final view in ['mine', 'famous', 'link']) {
      testWidgets('playback $view $name', (tester) async {
        final history = GameHistory(persist: false);
        final mine = GameRecord.fromPgn(
          '1. e4 e5 2. Nf3 Nc6 3. Bc4 Nd4 4. Nxe5 Qg5 5. Nxf7 Qxg2 '
          '6. Rf1 Qxe4+ 7. Be2 Nf3# 0-1',
          source: GameSource.local,
          id: 'demo',
          playedAt: DateTime(2026, 12, 9),
        )!;
        await history.save(
          GameRecord(
            id: 'demo',
            playedAt: mine.playedAt,
            white: 'Stockfish 1500',
            black: 'You',
            result: '0-1',
            resultText: 'You won by checkmate',
            playerWhite: false,
            uci: mine.uci,
            san: mine.san,
            opening: 'Blackburne Shilling Gambit',
            event: 'Practice · Intermediate',
            coach: CoachId.lee.title,
            opponent: PracticeOpponent.tony.name,
            dialogue: const [
              SpokenLine(
                0,
                'A new game. Take your time, I am not going anywhere.',
              ),
              SpokenLine(
                0,
                'You\'re at Tony\'s table now. Show some respect.',
                speaker: Speaker.opponent,
              ),
              SpokenLine(6, 'That knight jumped in early. Watch your e5 pawn.'),
              SpokenLine(
                9,
                'Their queen is out hunting. Count what she attacks.',
              ),
              SpokenLine(
                12,
                'Ha! Forget about it. That piece is mine.',
                speaker: Speaker.opponent,
              ),
              SpokenLine(14, 'Now where did that come from? Beautiful.'),
            ],
            grades: [
              for (var i = 0; i < mine.uci.length; i++)
                switch (i) {
                  < 5 => MoveGrade.book,
                  8 => MoveGrade.mistake,
                  13 => MoveGrade.brilliant,
                  _ => null,
                },
            ],
            tactics: [
              for (var i = 0; i < mine.uci.length; i++)
                switch (i) {
                  8 => TacticKind.fork,
                  13 => TacticKind.checkmate,
                  _ => null,
                },
            ],
            review:
                'Smothered right in front of him! That knight never let go.\n'
                'You turned a trap line into a mate in 7. Keep the queen '
                'active like that.',
          ),
        );
        final screen = switch (view) {
          'famous' => PlaybackScreen(history: history, famous: 'opera'),
          'link' => PlaybackScreen(
            history: history,
            link: famousById('reti-tartakower')!.record.shareLink(),
          ),
          _ => PlaybackScreen(history: history, id: 'demo'),
        };
        await pump(tester, screen, size);
        if (view == 'famous') {
          await tester.tap(find.byKey(const ValueKey('pb-next')));
          for (var i = 0; i < 18; i++) {
            await tester.tap(find.byKey(const ValueKey('pb-next')));
          }
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await _capture(tester, 'playback_${view}_$name');
        if (view == 'mine') {
          // 5.Nxf7: a mistake that forks queen and rook, as stored.
          for (var i = 0; i < 5; i++) {
            await tester.tap(find.byKey(const ValueKey('pb-prev')));
            await tester.pump();
          }
          await tester.pump(const Duration(milliseconds: 300));
          await _capture(tester, 'playback_graded_$name');
        }
      });
    }

    if (name == 'desktop') {
      testWidgets('objective icons', (tester) async {
        await pump(
          tester,
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 24,
                    runSpacing: 24,
                    children: [
                      for (final o in Objective.values)
                        SizedBox(
                          width: 150,
                          child: Column(
                            children: [
                              PxSprite(objectiveSprite(o), size: 96),
                              const SizedBox(height: 8),
                              objectiveChip(o),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const PxLoader(label: 'Loading famous games', center: false),
                ],
              ),
            ),
          ),
          const Size(1100, 560),
        );
        await _capture(tester, 'objective_icons');
      });
    }
  }
}
