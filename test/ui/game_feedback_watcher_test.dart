import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';

import '../support/fake_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionHarness h;
  late List<FeedbackIntent> heard;
  late GameFeedbackWatcher watcher;
  late List<FeedbackIntent> onOpen;

  setUp(() async {
    heard = [];
    final harness = SessionHarness.start();
    h = await harness;
    watcher = GameFeedbackWatcher(h.session, emit: heard.add);
    onOpen = List.of(heard);
    heard.clear();
  });

  test('a game screen opening on a fresh game plays the start sound', () {
    expect(onOpen, [FeedbackIntent.gameStart]);
  });

  test('a new game on the same screen plays the start sound', () async {
    await h.play(['e4']);
    heard.clear();
    await h.emit(const MatchFoundEvent(url: 'test://next'));
    expect(heard, contains(FeedbackIntent.gameStart));
  });

  tearDown(() async {
    watcher.dispose();
    await h.dispose();
  });

  test('quiet move, capture, check', () async {
    await h.play(['e4']);
    expect(heard, [FeedbackIntent.movePawn]);

    await h.play(['d5']);
    await h.play(['exd5']);
    expect(heard.last, FeedbackIntent.capture);

    heard.clear();
    await h.play(['e5', 'Bb5+']);
    // Two plies at once: only the last is heard, and a check drowns out
    // the bishop's own sound.
    expect(heard, [FeedbackIntent.check]);
  });

  test(
    'each piece has its own move sound; taking a rook or queen is heavy',
    () async {
      await h.play(['Nf3']);
      expect(heard.last, FeedbackIntent.moveKnight);
      await h.play(['d5', 'g3', 'Qd6', 'Bg2', 'Qb4', 'O-O', 'Qxb2']);
      heard.clear();
      await h.play(['Bxb2']);
      expect(heard, [FeedbackIntent.captureHeavy]);
    },
  );

  test('castling and en passant', () async {
    await h.play(['e4', 'a6', 'e5', 'a5', 'Nf3', 'a4', 'Bc4', 'h6']);
    heard.clear();
    await h.play(['O-O']);
    expect(heard, [FeedbackIntent.castle]);

    await h.play(['d5']);
    await h.play(['exd6']);
    expect(heard.last, FeedbackIntent.capture);
  });

  test('mate plays the result sound, not check', () async {
    await h.play(['f3', 'e5', 'g4']);
    heard.clear();
    await h.play(['Qh4#']);
    expect(heard, [FeedbackIntent.moveQueen]);

    await h.emit(const GameOverEvent(result: 'Black wins'));
    expect(heard.last, FeedbackIntent.gameLose);
  });

  test('low time fires once', () async {
    await h.emit(const ClocksEvent(white: '0:09', black: '1:00'));
    await h.emit(const ClocksEvent(white: '0:08', black: '1:00'));
    expect(heard.where((i) => i == FeedbackIntent.lowTime), hasLength(1));
  });

  test('classifyResult from the player perspective', () {
    expect(classifyResult('1-0', playerWhite: true), FeedbackIntent.gameWin);
    expect(classifyResult('1-0', playerWhite: false), FeedbackIntent.gameLose);
    expect(
      classifyResult('Draw by repetition', playerWhite: true),
      FeedbackIntent.gameDraw,
    );
    expect(
      classifyResult('You resigned', playerWhite: true),
      FeedbackIntent.gameLose,
    );
  });
}
