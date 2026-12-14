import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/tactics/position_grade.dart';

import '../support/fake_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('side event puts the player on Black and waits for White', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    expect(h.session.orientationWhite, isFalse);
    expect(h.session.isPlayerToMove, isFalse);

    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    expect(h.session.isPlayerToMove, isTrue);
    await h.session.onDragDrop('e7', 'e5');
    expect(h.adapter.played, ['e7e5']);
    await h.dispose();
  });

  test(
    'accuracy scores only the player\'s moves; a blunder drops it',
    () async {
      final h = await SessionHarness.start();
      await h.emit(const SideEvent(playerWhite: true));
      expect(h.session.accuracy.tracker, isNull);

      await h.play(['e4']);
      expect(h.session.accuracy.tracker!.moves, 1);
      expect(
        h.session.accuracyGrade!.index,
        lessThanOrEqualTo(PositionGrade.b.index),
      );

      await h.play(['Nf6']);
      expect(h.session.accuracy.tracker!.moves, 1, reason: 'their move');

      await h.play(['Qg4']);
      expect(h.session.accuracy.tracker!.moves, 2);
      expect(
        h.session.accuracyGrade!.index,
        greaterThan(PositionGrade.b.index),
        reason: 'hangs the queen',
      );
      await h.dispose();
    },
  );

  test('losing to mate ends the letter at C or below', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    await h.play(['e4', 'e5', 'Bc4', 'Nc6', 'Qh5', 'Nf6', 'Qxf7#']);
    await h.emit(const GameOverEvent(result: 'White wins by checkmate'));
    expect(
      h.session.accuracyGrade!.index,
      greaterThanOrEqualTo(PositionGrade.c.index),
    );
    await h.dispose();
  });

  test('online games grade moves and accuracy live', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: true));
    await h.play(['e4', 'e5', 'Qh5', 'Nc6', 'Qxf7+']);
    expect(h.session.insights[4]?.grade, isNotNull);
    await h.dispose();
  });

  test('a reloaded game page does not restart the game', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(const MovesEvent(moves: ['e4', 'e5'], url: 'test://game'));
    await h.emit(const MatchFoundEvent(url: 'test://game'));
    expect(h.session.sanMoves, ['e4', 'e5']);
    expect(h.session.orientationWhite, isFalse);

    await h.emit(const MatchFoundEvent(url: 'test://next'));
    expect(h.session.sanMoves, isEmpty);
    expect(h.session.orientationWhite, isTrue);
    await h.dispose();
  });

  test('a checking move from the site reaches the board', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.chesscom);
    await h.emit(const SideEvent(playerWhite: false));
    const line = [
      'e4', 'c6', 'd4', 'd5', 'Nc3', 'dxe4', 'Nxe4', 'Bf5', //
      'Ng5', 'h6', 'Nxf7', 'Kxf7', 'Bc4+',
    ];
    await h.emit(const MovesEvent(moves: line, url: 'test://game'));
    expect(h.session.sanMoves, hasLength(13));
    expect(h.session.isPlayerToMove, isTrue);

    await h.session.onDragDrop('e7', 'e6');
    expect(h.adapter.played, ['e7e6']);
    await h.emit(
      const MovesEvent(moves: [...line, 'e6', 'Qh5+'], url: 'test://game'),
    );
    expect(h.session.sanMoves.last, 'Qh5+');
    expect(h.session.isPlayerToMove, isTrue);
    await h.dispose();
  });

  test("the site's position wins over a move list we can't replay", () async {
    final h = await SessionHarness.start(platform: ChessPlatform.chesscom);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(
      const MovesEvent(
        moves: ['e4', '???'],
        url: 'test://game',
        fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2',
      ),
    );
    expect(
      h.session.chess.fen.split(' ').take(2).join(' '),
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w',
    );
    expect(h.session.isPlayerToMove, isFalse);
    await h.dispose();
  });

  test('a stale repeat does not take back the move just played', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.chesscom);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    await h.session.onDragDrop('e7', 'e5');
    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    expect(h.session.sanMoves, ['e4', 'e5']);
    await h.dispose();
  });

  test(
    "a move list behind the site's position still shows whose turn",
    () async {
      final h = await SessionHarness.start(platform: ChessPlatform.lichess);
      await h.emit(const SideEvent(playerWhite: false));
      // List stops at 1.e4 e5 but the live position is after 2.Nf3.
      await h.emit(
        const MovesEvent(
          moves: ['e4', 'e5'],
          url: 'test://game',
          fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 0 2',
        ),
      );
      expect(h.session.isPlayerToMove, isTrue);
      await h.session.onDragDrop('b8', 'c6');
      expect(h.adapter.played, ['b8c6']);
      await h.dispose();
    },
  );

  test(
    "the opponent's reply is not hidden by the player's pending move",
    () async {
      final h = await SessionHarness.start(platform: ChessPlatform.lichess);
      await h.emit(const SideEvent(playerWhite: false));
      await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
      await h.session.onDragDrop('e7', 'e5');
      // Same short list, but the live position already has 1...e5 2.Nf3.
      await h.emit(
        const MovesEvent(
          moves: ['e4'],
          url: 'test://game',
          fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 0 2',
        ),
      );
      expect(h.session.isPlayerToMove, isTrue);
      await h.dispose();
    },
  );

  test('an unconfirmed move is taken back on the next site list', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    await h.session.onDragDrop('e7', 'e5');
    await h.emit(
      const AdapterErrorEvent(
        code: 'move_unconfirmed',
        message: 'Lichess did not take that move. Try it again.',
      ),
    );
    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    expect(h.session.sanMoves, ['e4']);
    expect(h.session.isPlayerToMove, isTrue);
    await h.dispose();
  });

  test('a repeated list heals a missed update', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(const MovesEvent(moves: ['e4'], url: 'test://game'));
    await h.emit(
      const MovesEvent(moves: ['e4', 'e5', 'Nf3'], url: 'test://game'),
    );
    expect(h.session.sanMoves, ['e4', 'e5', 'Nf3']);
    expect(h.session.isPlayerToMove, isTrue);
    await h.dispose();
  });

  test('game over from the site ends the session', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const GameOverEvent(result: 'White wins by resignation'));
    expect(h.session.phase, SessionPhase.ended);
    expect(h.session.gameResult, 'White wins by resignation');
    await h.dispose();
  });

  test('auth scrape without ratings does not wipe a full profile', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    h.session.profile = const PlayerProfile(
      username: 'alice',
      rating: 1600,
      ratings: {'blitz': 1600, 'rapid': 1550},
    );
    await h.emit(
      const AuthEvent(
        loggedIn: true,
        profile: PlayerProfile(username: 'alice', rating: 1600),
      ),
    );
    expect(h.session.profile!.ratings['blitz'], 1600);
    expect(h.session.profile!.ratings['rapid'], 1550);
    await h.dispose();
  });

  test('auth events during sign-in do not advance the session', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    h.session.phase = SessionPhase.signingIn;
    h.session.profile = null;
    await h.emit(
      const AuthEvent(
        loggedIn: true,
        profile: PlayerProfile(username: 'alice', rating: 1200),
      ),
    );
    expect(h.session.phase, SessionPhase.signingIn);
    expect(h.session.profile, isNull);
    await h.dispose();
  });

  test('lichess fen heals when the move list cannot be replayed', () async {
    final h = await SessionHarness.start(platform: ChessPlatform.lichess);
    await h.emit(const SideEvent(playerWhite: false));
    await h.emit(
      const MovesEvent(
        moves: ['e4', '???'],
        url: 'test://game',
        fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2',
      ),
    );
    expect(
      h.session.chess.fen.split(' ').take(2).join(' '),
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w',
    );
    await h.dispose();
  });
}
