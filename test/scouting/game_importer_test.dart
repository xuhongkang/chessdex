import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/scouting/game_importer.dart';
import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/scouting/scout_store.dart';
import 'package:chessdex/scouting/scouted_game.dart';

Map<String, dynamic> lichessGame({
  String id = 'abcd1234',
  String white = 'Alice',
  String black = 'Bob',
  String? winner = 'white',
  String moves = 'e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5',
  int at = 1766000000000,
}) => {
  'id': id,
  'rated': true,
  'variant': 'standard',
  'speed': 'blitz',
  'status': 'resign',
  'createdAt': at - 600000,
  'lastMoveAt': at,
  'players': {
    'white': {
      'user': {'name': white, 'id': white.toLowerCase()},
      'rating': 1612,
    },
    'black': {
      'user': {'name': black, 'id': black.toLowerCase()},
      'rating': 1580,
    },
  },
  'winner': ?winner,
  'opening': {'eco': 'C84', 'name': 'Ruy Lopez: Closed'},
  'moves': moves,
  // White spends 3 s a move with a 2 s increment, black 5 s.
  'clocks': [
    for (var i = 0; i < 12; i++)
      i.isEven ? 18000 - (i ~/ 2 + 1) * 100 : 18000 - (i ~/ 2 + 1) * 300,
  ],
  'clock': {'initial': 180, 'increment': 2, 'totalTime': 260},
};

Map<String, dynamic> chesscomGame({
  String white = 'Carol',
  String black = 'dave',
  String whiteResult = 'repetition',
  String blackResult = 'repetition',
  int end = 1766000000,
}) => {
  'url': 'https://www.chess.com/game/live/987654',
  'pgn':
      '[Event "Live Chess"]\n[White "$white"]\n[Black "$black"]\n'
      '[Result "1/2-1/2"]\n\n'
      '1. d4 {[%clk 0:09:55]} 1... Nf6 {[%clk 0:09:50]} 2. c4 {[%clk 0:09:50]} '
      '2... e6 {[%clk 0:09:40]} 3. Nc3 {[%clk 0:09:45]} 3... Bb4 {[%clk 0:09:30]} '
      '4. Qc2 {[%clk 0:09:40]} 4... O-O {[%clk 0:09:20]} 5. a3 {[%clk 0:09:35]} '
      '5... Bxc3+ {[%clk 0:09:10]} 1/2-1/2',
  'time_control': '600',
  'end_time': end,
  'rated': true,
  'time_class': 'rapid',
  'rules': 'chess',
  'eco': 'https://www.chess.com/openings/Nimzo-Indian-Defense-Classical-Variation-5.a3',
  'white': {'rating': 1450, 'result': whiteResult, 'username': white},
  'black': {'rating': 1475, 'result': blackResult, 'username': black},
};

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('parsing', () {
    test('a Lichess game from either side', () {
      final w = parseLichessGame(lichessGame(), 'alice')!;
      expect(w.white, isTrue);
      expect(w.score, 1);
      expect(w.opponent, 'Bob');
      expect(w.rating, 1612);
      expect(w.opponentRating, 1580);
      expect(w.uci.take(4), ['e2e4', 'e7e5', 'g1f3', 'b8c6']);
      expect(w.uci[8], 'e1g1');
      expect(w.secondsPerMove, closeTo(3, 0.01));
      expect(w.opening, 'Ruy Lopez: Closed');
      final b = parseLichessGame(lichessGame(), 'BOB')!;
      expect(b.white, isFalse);
      expect(b.score, 0);
      expect(b.secondsPerMove, closeTo(5, 0.01));
      expect(parseLichessGame(lichessGame(winner: null), 'bob')!.score, 0.5);
    });

    test('Lichess variants, bots and strangers are skipped', () {
      expect(
        parseLichessGame({...lichessGame(), 'variant': 'chess960'}, 'alice'),
        isNull,
      );
      expect(parseLichessGame(lichessGame(), 'zoe'), isNull);
      final bot = lichessGame()
        ..['players'] = {
          'white': {
            'user': {'name': 'Alice'},
          },
          'black': {'aiLevel': 3},
        };
      expect(parseLichessGame(bot, 'alice'), isNull);
    });

    test('a Chess.com game with clocks and a draw', () {
      final g = parseChesscomGame(chesscomGame(), 'DAVE')!;
      expect(g.white, isFalse);
      expect(g.score, 0.5);
      expect(g.opponent, 'Carol');
      expect(g.speed, 'rapid');
      expect(g.id, '987654');
      expect(g.uci, [
        'd2d4', 'g8f6', 'c2c4', 'e7e6', 'b1c3', 'f8b4', 'd1c2', 'e8g8', //
        'a2a3', 'b4c3',
      ]);
      expect(g.secondsPerMove, closeTo(10, 0.01));
      expect(g.opening, 'Nimzo Indian Defense Classical Variation');
      expect(
        chesscomOpening(
          'https://www.chess.com/openings/Bogo-Indian-Defense-Vitolins-Variation...6.g3-b6',
        ),
        'Bogo Indian Defense Vitolins Variation',
      );
    });

    test('Chess.com results', () {
      expect(
        parseChesscomGame(
          chesscomGame(whiteResult: 'win', blackResult: 'resigned'),
          'carol',
        )!.score,
        1,
      );
      expect(
        parseChesscomGame(
          chesscomGame(whiteResult: 'win', blackResult: 'timeout'),
          'dave',
        )!.score,
        0,
      );
      expect(
        parseChesscomGame({...chesscomGame(), 'rules': 'bughouse'}, 'dave'),
        isNull,
      );
    });
  });

  group('importing', () {
    late ScoutStore store;
    late List<Uri> requests;

    setUp(() async {
      store = await ScoutStore.open(path: inMemoryDatabasePath);
      requests = [];
    });
    tearDown(() => store.close());

    ScoutService service(http.Client client) => ScoutService(
      importer: GameImporter(client: client),
      open: () async => store,
    );

    test('Lichess imports, then asks only for newer games', () async {
      final client = MockClient((req) async {
        requests.add(req.url);
        if (requests.length == 1) {
          return http.Response(
            [
              jsonEncode(lichessGame(id: 'g2', at: 1766000000000)),
              jsonEncode(lichessGame(id: 'g1', at: 1765000000000)),
            ].join('\n'),
            200,
          );
        }
        return http.Response('', 200);
      });
      final s = service(client);
      expect(await s.sync(ChessPlatform.lichess, 'Alice'), 2);
      expect(requests.single.queryParameters.containsKey('since'), isFalse);
      expect(await s.sync(ChessPlatform.lichess, 'alice', force: true), 0);
      expect(requests.last.queryParameters['since'], '1766000000001');
      final games = await store.games(ChessPlatform.lichess, 'alice');
      expect(games.map((g) => g.id), ['g2', 'g1']);
      final sync = await store.sync(ChessPlatform.lichess, 'ALICE');
      expect(sync!.name, 'Alice');
    });

    test('Chess.com reads monthly archives newest first', () async {
      final client = MockClient((req) async {
        requests.add(req.url);
        if (req.url.path.endsWith('/archives')) {
          return http.Response(
            jsonEncode({
              'archives': [
                'https://api.chess.com/pub/player/dave/games/2026/10',
                'https://api.chess.com/pub/player/dave/games/2026/11',
              ],
            }),
            200,
          );
        }
        final november = req.url.path.endsWith('11');
        return http.Response(
          jsonEncode({
            'games': [
              {
                ...chesscomGame(end: november ? 1794000000 : 1791000000),
                'url': 'https://www.chess.com/game/live/${november ? 2 : 1}',
              },
            ],
          }),
          200,
        );
      });
      final s = service(client);
      expect(await s.sync(ChessPlatform.chesscom, 'dave'), 2);
      expect(requests[1].path, endsWith('/2026/11'));
      expect(requests[2].path, endsWith('/2026/10'));
      requests.clear();
      expect(await s.sync(ChessPlatform.chesscom, 'dave', force: true), 0);
      expect(
        requests.length,
        2,
        reason: 'October is older than the newest game',
      );
    });

    test('a missing player is reported', () async {
      final client = MockClient((req) async => http.Response('', 404));
      expect(
        () => service(client).sync(ChessPlatform.lichess, 'nobody'),
        throwsA(
          isA<ImportException>().having(
            (e) => e.failure,
            'failure',
            ImportFailure.notFound,
          ),
        ),
      );
    });

    test('identifies the opponent of a game just played', () async {
      final client = MockClient(
        (req) async => http.Response(jsonEncode(lichessGame()), 200),
      );
      final who = await service(client)
          .identifyOpponent(ChessPlatform.lichess, 'alice', [
            'e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1b5', 'a7a6', 'b5a4', 'g8f6', //
            'e1g1', 'f8e7', 'f1e1', 'b7b5',
          ]);
      expect(who, 'Bob');
    });

    test('opponents are grouped by name', () async {
      await store.addGames([
        parseLichessGame(lichessGame(id: 'a'), 'alice')!,
        parseLichessGame(lichessGame(id: 'b', black: 'bob'), 'alice')!,
        parseLichessGame(lichessGame(id: 'c', black: 'Cat'), 'alice')!,
      ]);
      final opps = await store.opponentsOf(ChessPlatform.lichess, 'alice');
      expect(opps.length, 2);
      expect(opps.firstWhere((o) => o.name.toLowerCase() == 'bob').games, 2);
    });
  });
}
