import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/screens/playback_screen.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  test('a finished game is saved for playback, review included', () async {
    final h = await SessionHarness.start();
    await h.play(['e4', 'e5', 'Nf3', 'Nc6']);
    await h.emit(const GameOverEvent(result: 'You won on time'));
    final record = h.session.record!;
    expect(record.uci, ['e2e4', 'e7e5', 'g1f3', 'b8c6']);
    expect(record.san, ['e4', 'e5', 'Nf3', 'Nc6']);
    expect(record.grades, hasLength(4));
    expect(record.tactics, hasLength(4));
    expect(record.result, '1-0');
    expect(record.playerWhite, isTrue);
    expect(record.event, startsWith('Practice'));
    expect(GameHistory.instance.byId(record.id), isNotNull);
    expect(GameRecord.fromShared(record.shareLink())?.uci, record.uci);
    // The coach was on: what they said is kept, with when they said it.
    expect(record.coach, isNotNull);
    expect(record.dialogue, isNotEmpty);
    expect(record.dialogue.first.ply, 0);
    expect(
      GameRecord.fromShared(record.shareLink())?.dialogue,
      record.dialogue,
    );
    await h.dispose();
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark(), home: screen));
    await tester.pump(const Duration(milliseconds: 100));
  }

  String plyLabel(WidgetTester tester) {
    final text = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((s) => RegExp(r'^\d+/\d+$').hasMatch(s));
    return text;
  }

  testWidgets('saved coach lines play along and jump to their move', (
    tester,
  ) async {
    final history = GameHistory(persist: false);
    final game = GameRecord.fromPgn('1. e4 e5 2. Nf3 Nc6', id: 'talk')!;
    await history.save(
      GameRecord(
        id: game.id,
        playedAt: game.playedAt,
        white: 'You',
        black: 'Rival',
        result: '*',
        playerWhite: true,
        uci: game.uci,
        san: game.san,
        coach: 'GM Volkov',
        dialogue: const [
          SpokenLine(0, 'Hmph. Another game.'),
          SpokenLine(3, 'Theory. Good.'),
        ],
      ),
    );
    await pump(tester, PlaybackScreen(history: history, id: 'talk'));
    expect(find.byKey(const ValueKey('playback-coach')), findsOneWidget);
    expect(find.text('GM VOLKOV'), findsOneWidget);
    // Opened at the end: the latest line shows.
    expect(find.text('Theory. Good.'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('coach-line-0')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(plyLabel(tester), '0/4');
    expect(find.text('Hmph. Another game.'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 1));
  });

  test('a game with no moves is not saved', () async {
    final h = await SessionHarness.start();
    await h.emit(const GameOverEvent(result: 'Game aborted'));
    expect(h.session.record, isNull);
    await h.dispose();
  });

  testWidgets('famous games step with buttons and arrow keys', (tester) async {
    final history = GameHistory(persist: false);
    await pump(tester, PlaybackScreen(history: history, famous: 'legal'));
    expect(find.text('Kermur de Legal vs Saint Brie'), findsOneWidget);
    expect(plyLabel(tester), '0/13');

    await tester.tap(find.byKey(const ValueKey('pb-next')));
    await tester.pump();
    expect(plyLabel(tester), '1/13');

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(plyLabel(tester), '13/13');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(plyLabel(tester), '12/13');

    await tester.ensureVisible(find.byKey(const ValueKey('ply-3')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ply-3')));
    await tester.pump();
    expect(plyLabel(tester), '3/13');
    expect(find.byKey(const ValueKey('share-link')), findsNothing);
  });

  testWidgets('every step plays its move sound, forward, back and autoplay', (
    tester,
  ) async {
    final sounds = <FeedbackIntent>[];
    final history = GameHistory(persist: false);
    await pump(
      tester,
      PlaybackScreen(history: history, famous: 'legal', emit: sounds.add),
    );
    // 1.e4 e5 2.Nf3 d6 3.Bc4 Bg4 4.Nc3 g6 5.Nxe5 Bxd1 6.Bxf7+ Ke7 7.Nd5#
    for (var i = 0; i < 13; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.pump();
    const m = FeedbackIntent.move;
    const x = FeedbackIntent.capture;
    expect(sounds, [
      m,
      m,
      m,
      m,
      m,
      m,
      m,
      m,
      x,
      x,
      x,
      FeedbackIntent.check,
      m,
      m,
    ]);

    // Back steps play the move being taken back.
    sounds.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(sounds, [m, m, x]);

    // A jump is one plain move; autoplay sounds every step.
    sounds.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(sounds, [m]);
    sounds.clear();
    await tester.tap(find.byKey(const ValueKey('pb-play')));
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pump(const Duration(milliseconds: 950));
    expect(sounds, [m, m]);
    await tester.tap(find.byKey(const ValueKey('pb-play')));
    await tester.pump();
  });

  testWidgets('saved grades and tactics show on the board; old saves do not', (
    tester,
  ) async {
    final history = GameHistory(persist: false);
    final base = GameRecord.fromPgn('1. e4 e5 2. Nf3 Nc6 3. Bb5', id: 'x')!;
    GameRecord saved(String id, {bool marks = true}) => GameRecord(
      id: id,
      playedAt: base.playedAt,
      white: 'You',
      black: 'Rival',
      result: '*',
      playerWhite: true,
      uci: base.uci,
      san: base.san,
      grades: marks
          ? const [MoveGrade.book, null, null, null, MoveGrade.great]
          : const [],
      tactics: marks
          ? const [null, null, null, null, TacticKind.pin]
          : const [],
    );
    await history.save(saved('graded'));
    await history.save(saved('old', marks: false));

    await pump(tester, PlaybackScreen(history: history, id: 'graded'));
    expect(find.byKey(const ValueKey('mini-grade-coin')), findsOneWidget);
    expect(find.text('${TacticKind.pin.label}!'), findsOneWidget);
    // A step back to an ungraded move clears both.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.byKey(const ValueKey('mini-grade-coin')), findsNothing);
    expect(find.byKey(const ValueKey('mini-tactic')), findsNothing);

    await pump(tester, PlaybackScreen(history: history, id: 'old'));
    await tester.pump();
    expect(plyLabel(tester), '5/5');
    expect(find.byKey(const ValueKey('mini-grade-coin')), findsNothing);
    expect(find.byKey(const ValueKey('mini-tactic')), findsNothing);
  });

  testWidgets('a pasted link opens and lands in history', (tester) async {
    final history = GameHistory(persist: false);
    await pump(tester, PlaybackScreen(history: history));
    await tester.tap(find.byKey(const ValueKey('shelf-link')));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'not a game');
    await tester.tap(find.byKey(const ValueKey('open-link')));
    await tester.pump();
    expect(find.textContaining("doesn't look like"), findsOneWidget);

    final link = famousById('opera')!.record.shareLink();
    await tester.enterText(find.byType(TextField), link);
    await tester.tap(find.byKey(const ValueKey('open-link')));
    await tester.pump();
    expect(find.text('Paul Morphy vs Duke Karl & Count Isouard'), findsOne);
    expect(plyLabel(tester), '0/33');
    expect(history.shared, hasLength(1));
  });
}
