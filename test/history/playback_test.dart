import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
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
    expect(find.byKey(const ValueKey('playback-opponent')), findsNothing);
    // Opened at the end: the latest line types out a letter at a time.
    final bubble = find.descendant(
      of: find.byKey(const ValueKey('playback-coach')),
      matching: find.byType(PxTypewriter),
    );
    expect(tester.widget<PxTypewriter>(bubble).text, 'Theory. Good.');
    expect(
      find.descendant(of: bubble, matching: find.text('Theory. Good.')),
      findsOneWidget,
      reason: 'only the hidden full line, while it types',
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: bubble, matching: find.text('Theory. Good.')),
      findsNWidgets(2),
    );
    await tester.tap(find.byKey(const ValueKey('coach-line-0')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(plyLabel(tester), '0/4');
    expect(tester.widget<PxTypewriter>(bubble).text, 'Hmph. Another game.');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a practice opponent talks in their own box under the coach', (
    tester,
  ) async {
    final history = GameHistory(persist: false);
    final game = GameRecord.fromPgn('1. e4 e5 2. Nf3 Nc6', id: 'both')!;
    const opp = PracticeOpponent.tony;
    await history.save(
      GameRecord(
        id: game.id,
        playedAt: game.playedAt,
        white: 'You',
        black: opp.title,
        opponent: opp.name,
        result: '*',
        playerWhite: true,
        uci: game.uci,
        san: game.san,
        coach: 'GM Volkov',
        dialogue: const [
          SpokenLine(1, 'Hmph. Another game.'),
          SpokenLine(2, 'Bring it on.', speaker: Speaker.opponent),
          SpokenLine(3, 'Theory. Good.'),
        ],
      ),
    );
    await pump(tester, PlaybackScreen(history: history, id: 'both'));
    final coachBox = find.byKey(const ValueKey('playback-coach'));
    final oppBox = find.byKey(const ValueKey('playback-opponent'));
    expect(coachBox, findsOneWidget);
    expect(oppBox, findsOneWidget);
    expect(
      tester.getTopLeft(oppBox).dy,
      greaterThan(tester.getBottomLeft(coachBox).dy),
    );
    String said(Finder box) => tester
        .widget<PxTypewriter>(
          find.descendant(of: box, matching: find.byType(PxTypewriter)),
        )
        .text;
    expect(said(coachBox), 'Theory. Good.');
    expect(said(oppBox), 'Bring it on.');
    expect(
      find.descendant(of: oppBox, matching: find.text(opp.title.toUpperCase())),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ply-1')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('playback-opponent-waiting')),
      findsOneWidget,
    );
    expect(said(coachBox), 'Hmph. Another game.');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });

  test('the clocks after each move are saved with the game', () async {
    final h = await SessionHarness.start();
    await h.emit(const ClocksEvent(white: '3:00', black: '3:00'));
    await h.play(['e4']);
    await h.emit(const ClocksEvent(white: '3:02', black: '3:00'));
    await h.play(['e5']);
    await h.emit(const ClocksEvent(white: '3:02', black: '2:51'));
    await h.emit(const ClocksEvent(white: '3:01', black: '2:51'));
    await h.play(['Nf3']);
    await h.emit(const GameOverEvent(result: 'You won on time'));
    expect(h.session.record!.clocks, const [
      (white: '3:00', black: '3:00'),
      // The increment after the move counts; later ticks do not.
      (white: '3:02', black: '3:00'),
      (white: '3:02', black: '2:51'),
      (white: '3:01', black: '2:51'),
    ]);
    await h.dispose();
  });

  test('untimed games save no clocks', () async {
    final h = await SessionHarness.start();
    await h.emit(const ClocksEvent(white: '∞', black: '∞'));
    await h.play(['e4', 'e5']);
    await h.emit(const GameOverEvent(result: 'You won on time'));
    expect(h.session.record!.clocks, isEmpty);
    await h.dispose();
  });

  testWidgets('the replay shows both clocks at each move, and no waiting '
      'lines', (tester) async {
    final history = GameHistory(persist: false);
    final game = GameRecord.fromPgn('1. e4 e5 2. Nf3 Nc6', id: 'timed')!;
    const wait = PracticeOpponent.tony;
    final waitLine = wait.lines(CoachCue.thinking).first;
    await history.save(
      GameRecord(
        id: game.id,
        playedAt: game.playedAt,
        white: 'You',
        black: wait.title,
        opponent: wait.name,
        result: '*',
        playerWhite: true,
        uci: game.uci,
        san: game.san,
        clocks: const [
          (white: '5:00', black: '5:00'),
          (white: '4:47', black: '5:00'),
          (white: '4:47', black: '4:31'),
          (white: '4:40', black: '4:31'),
          (white: '4:40', black: '4:29'),
        ],
        dialogue: [
          const SpokenLine(1, 'Nice and central.', speaker: Speaker.opponent),
          SpokenLine(2, waitLine, speaker: Speaker.opponent),
        ],
      ),
    );
    await pump(tester, PlaybackScreen(history: history, id: 'timed'));
    String strip(String side) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(ValueKey('pb-strip-$side')),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .join(' ');
    expect(strip('w'), contains('4:40'));
    expect(strip('b'), contains('4:29'));
    // Black's last move took two seconds.
    expect(strip('b'), contains('2s'));
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(strip('b'), contains('4:31'));
    expect(strip('b'), contains('29s'));
    expect(find.text(waitLine), findsNothing);
    expect(find.text('Nice and central.'), findsWidgets);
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
    const p = FeedbackIntent.movePawn;
    const n = FeedbackIntent.moveKnight;
    const b = FeedbackIntent.moveBishop;
    const k = FeedbackIntent.moveKing;
    const x = FeedbackIntent.capture;
    expect(sounds, [
      p,
      p,
      n,
      p,
      b,
      b,
      n,
      p,
      x,
      FeedbackIntent.captureHeavy,
      // Bxf7+ takes a pawn, but the check is what is heard.
      FeedbackIntent.check,
      k,
      // Mate is left to the knight; the result has its own sound.
      n,
    ]);

    // Back steps play the move being taken back.
    sounds.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(sounds, [n, k, x]);

    // A jump is one plain move; autoplay sounds every step.
    sounds.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(sounds, [FeedbackIntent.move]);
    sounds.clear();
    await tester.tap(find.byKey(const ValueKey('pb-play')));
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pump(const Duration(milliseconds: 950));
    expect(sounds, [p, p]);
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
