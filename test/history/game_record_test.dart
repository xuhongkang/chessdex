import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/tactics/move_insight.dart';

GameRecord _game() => GameRecord(
  id: 'g1',
  playedAt: DateTime(2026, 12, 10, 9, 30),
  white: 'You',
  black: 'Stockfish',
  result: '1-0',
  resultText: 'You won by checkmate',
  playerWhite: true,
  uci: const ['f2f3', 'e7e5', 'g2g4', 'd8h4'],
  san: const ['f3', 'e5', 'g4', 'Qh4#'],
  opening: "Fool's Mate",
  event: 'Practice · Club',
  coach: 'Grandpa Joe',
  grades: const [null, MoveGrade.book, MoveGrade.blunder, MoveGrade.great],
  tactics: const [null, null, null, TacticKind.checkmate],
  review: 'One big slip on move 2 changed the game.',
  dialogue: const [
    SpokenLine(0, 'Sit, sit. I will pour the tea.'),
    SpokenLine(3, 'Ah. A loose bolt. It happens to everyone.'),
    SpokenLine(4, 'Ha, got you!', speaker: Speaker.opponent),
  ],
);

void main() {
  test('every famous game replays legally to the end', () {
    for (final f in famousGames) {
      final r = f.record;
      expect(r.uci, isNotEmpty, reason: f.id);
      expect(r.result, f.result, reason: f.id);
      final last = ch.Chess()..load(r.positions().last);
      if (f.moves.endsWith('#')) {
        expect(last.in_checkmate, isTrue, reason: f.id);
      }
    }
    expect(famousGames.map((g) => g.id).toSet().length, famousGames.length);
  });

  test('the dialogue rides along in the link, only when there is one', () {
    final back = GameRecord.fromShared(_game().shareLink())!;
    expect(back.dialogue, _game().dialogue);
    expect(back.dialogue.last.speaker, Speaker.opponent);
    final silent = _game().copyWith(dialogue: const []);
    expect(silent.toJson().containsKey('d'), isFalse);
    expect(GameRecord.fromShared(silent.shareLink())!.dialogue, isEmpty);
  });

  test('a share link carries the whole game back', () {
    final link = _game().shareLink();
    expect(link, startsWith('chessdex://replay/'));
    expect(link.length, lessThan(600));
    final back = GameRecord.fromShared(
      'Watch this: $link  (sent from ChessDex)',
    )!;
    expect(back.source, GameSource.shared);
    expect(back.uci, _game().uci);
    expect(back.san, _game().san);
    expect(back.white, 'You');
    expect(back.resultText, 'You won by checkmate');
    expect(back.grades, _game().grades);
    expect(back.tactics, _game().tactics);
    expect(back.review, _game().review);
    expect(back.playerWhite, isTrue);
  });

  test('old saves without grades or tactics still load, with no marks', () {
    final old = _game().toJson()
      ..remove('g')
      ..remove('k');
    final back = GameRecord.fromJson(old)!;
    expect(back.uci, _game().uci);
    expect(back.grades, everyElement(isNull));
    expect(back.tactics, isEmpty);
    // Letters from a newer version read as nothing.
    final newer = GameRecord.fromJson({..._game().toJson(), 'k': '..Z?'})!;
    expect(newer.tactics, [null, null, null, null]);
  });

  test('long games still make short links', () {
    final immortal = famousById('century')!.record;
    expect(immortal.shareLink().length, lessThan(1200));
    expect(GameRecord.fromShared(immortal.shareLink())?.uci, immortal.uci);
  });

  test('damaged links and junk are refused', () {
    expect(
      GameRecord.fromShared('chessdex://replay/AAAAAAAAAAAAAAAAAAAAAAAAAA'),
      isNull,
    );
    expect(GameRecord.fromShared('hello there'), isNull);
    final json = _game().toJson()..['m'] = 'e2e4 e2e4';
    expect(GameRecord.fromJson(json), isNull);
  });

  test('PGN goes out and comes back in', () {
    final pgn = _game().toPgn();
    expect(pgn, contains('[White "You"]'));
    expect(pgn, contains('1. f3 e5 2. g4 Qh4# 1-0'));
    final back = GameRecord.fromShared(pgn)!;
    expect(back.uci, _game().uci);
    expect(back.result, '1-0');
  });

  test('history keeps the newest games and replaces by id', () async {
    final h = GameHistory(persist: false);
    await h.save(_game());
    await h.save(_game().copyWith(review: 'Updated'));
    expect(h.games, hasLength(1));
    expect(h.games.first.review, 'Updated');
    await h.save(GameRecord.fromShared(_game().shareLink())!);
    expect(h.played, hasLength(1));
    expect(h.shared, hasLength(1));
  });
}
