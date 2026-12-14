import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/engine/stockfish_analyst.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/position_heuristics.dart';
import 'package:chessdex/tactics/move_insight.dart';

List<CoachPoint> _points(
  String fen, {
  bool white = true,
  GamePhase phase = GamePhase.middlegame,
  EngineView engine = const EngineView(),
}) => coachPoints(
  fen: fen,
  playerWhite: white,
  phase: phase,
  h: analyzePosition(ch.Chess()..load(fen)),
  engine: engine,
);

void main() {
  test('a piece that loses to an exchange comes first', () {
    // White knight on e5, attacked by the d6 pawn, defended by nothing.
    final points = _points('4k3/8/3p4/4N3/8/8/8/4K3 w - - 0 1');
    expect(points.first.kind, 'loose');
    expect(points.first.text, contains('knight on e5'));
    expect(points.first.squares, {'e5'});
  });

  test('a bishop in front of its pawns is not called passive', () {
    // French Advance: White's bishop on d3 sits ahead of the chain.
    final points = _points(
      'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2PB1N2/PP3PPP/RNBQK2R w KQkq - 3 6',
      phase: GamePhase.opening,
    );
    expect(points.where((p) => p.text.contains('bishop on d3')), isEmpty);
  });

  test('a bishop walled in by its own pawns is', () {
    // Bishop on e2 with pawns on d3 and f3, and the d1/f1 squares taken.
    final points = _points('4k3/8/8/8/8/3P1P2/4B3/3QKR2 w - - 0 1');
    final passive = points.where((p) => p.kind == 'passive').toList();
    expect(passive, hasLength(1));
    expect(passive.first.text, contains('bishop on e2'));
    expect(passive.first.text, contains('d3'));
  });

  test('undeveloped pieces are named', () {
    final points = _points(
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 0 2',
      phase: GamePhase.opening,
    );
    final dev = points.firstWhere((p) => p.kind == 'develop');
    expect(
      dev.text,
      'Your knight on b1, bishop on c1 and bishop on f1 have '
      'not moved yet.',
    );
  });

  test('an engine threat is named by piece and square', () {
    const fen = '4k3/8/8/8/2b5/8/8/3NK3 w - - 0 1';
    final points = _points(
      fen,
      engine: const EngineView(
        best: [
          EngineLine(pv: ['e1e2'], cp: 0),
        ],
        threat: [
          EngineLine(pv: ['c4d3'], cp: 250),
        ],
      ),
    );
    expect(points.any((p) => p.kind == 'threat'), isTrue);
  });

  test('a lone critical idea is flagged without naming it', () {
    final points = _points(
      '4k3/8/8/3q4/8/8/3R4/4K3 w - - 0 1',
      engine: const EngineView(
        best: [
          EngineLine(pv: ['d2d5'], cp: 900),
          EngineLine(pv: ['e1e2'], cp: 0),
        ],
      ),
    );
    final critical = points.firstWhere((p) => p.kind == 'critical');
    expect(critical.text, contains('something to win'));
    expect(critical.text, isNot(contains('d5')));
    expect(critical.squares, isEmpty);
  });

  test('slipPoint names what the last move left hanging', () {
    final slip = slipPoint(
      fen: '4k3/8/3p4/4N3/8/8/8/4K3 b - - 0 1',
      playerWhite: true,
      engine: const EngineView(
        best: [
          EngineLine(pv: ['d6e5'], cp: 300),
        ],
      ),
    );
    expect(slip?.text, contains('knight on e5'));
  });

  test('the game review picks out the first big slip', () {
    // 1.e4 e5 2.Nf3 Nc6 3.Bc4 d6 4.Nxe5?? (the knight on f3 takes on e5).
    const game = ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'd7d6', 'f3e5'];
    final review = gameReview(
      uciMoves: game,
      mine: [
        (0, const MoveInsight(uci: 'e2e4', byWhite: true)),
        (
          6,
          const MoveInsight(
            uci: 'f3e5',
            byWhite: true,
            grade: MoveGrade.blunder,
            note: 'Hangs the knight on e5',
          ),
        ),
      ],
      readsMade: 2,
      readsAgreed: 1,
      tasksDone: 3,
    );
    expect(
      review.text,
      contains(
        'on the turn where you took their pawn on e5 with your knight on f3',
      ),
    );
    expect(review.text, contains('left your knight on e5 undefended'));
    expect(review.text, isNot(contains('move 4')));
    expect(review.text, isNot(contains('%')));
    expect(review.text, contains('agreed with 1 of your 2 reads'));
    expect(review.text, contains('3 tasks done'));
  });

  test('moves are described by piece, not by number', () {
    const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    expect(describeMove(start, 'e2e4'), 'pushed your e-pawn to e4');
    expect(describeMove(start, 'g1f3'), 'moved your knight on g1 to f3');
    const italian =
        'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4';
    expect(
      describeMove(italian, 'c4f7'),
      'took their pawn on f7 with your light-squared bishop on c4',
    );
    expect(describeMove(italian, 'e1g1'), 'castled kingside');
    expect(describeMove(italian, 'e2e5'), isNull);
  });

  test('a slip with no plain reason gives no engine numbers', () {
    final review = gameReview(
      mine: [
        (
          0,
          const MoveInsight(
            uci: 'e2e4',
            byWhite: true,
            grade: MoveGrade.blunder,
            note: 'A big swing against you',
          ),
        ),
      ],
      uciMoves: const ['e2e4'],
      readsMade: 0,
      readsAgreed: 0,
      tasksDone: 0,
    );
    expect(
      review.text,
      startsWith(
        'One big slip changed the game on the turn where you pushed '
        'your e-pawn to e4.',
      ),
    );
  });

  test('engine info lines parse into scored lines', () {
    final parsed = StockfishAnalyst.parseInfo(
      'info depth 12 seldepth 18 multipv 2 score cp -31 nodes 1 pv e7e5 g1f3',
    );
    expect(parsed?.$1, 2);
    expect(parsed?.$2.score, -31);
    expect(parsed?.$2.move, 'e7e5');
    final mate = StockfishAnalyst.parseInfo(
      'info depth 5 multipv 1 score mate 2 pv d1h5 g7g6',
    );
    expect(mate?.$2.score, 9998);
    expect(
      passTurn('8/8/8/8/8/8/8/K6k w - e3 0 1'),
      '8/8/8/8/8/8/8/K6k b - - 0 1',
    );
  });

  test('eval words read from the player side', () {
    expect(evalWords(150, playerToMove: true), 'you are clearly better');
    expect(evalWords(150, playerToMove: false), 'you are clearly worse');
    expect(evalWords(10, playerToMove: true), 'the position is roughly equal');
  });
}
