@Tags(['manual'])
library;

import 'dart:io';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/engine/stockfish_analyst.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

/// Live board reads (Stockfish) and coach dialogue (Agnes AI). Never runs by
/// default:
///   STOCKFISH_PATH=$(which stockfish) AGNES_API_KEY=sk-... \
///     flutter test --tags manual test/manual
void main() {
  final key = Platform.environment['AGNES_API_KEY'];
  final engine = Platform.environment['STOCKFISH_PATH'];

  const positions = [
    // French Advance: White's light bishop sits in front of its pawns.
    (
      'French Advance',
      'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2PB1N2/PP3PPP/RNBQK2R b KQkq - 3 5',
      false,
      GamePhase.opening,
    ),
    // Black's queen on d8 is hit after a loose ...Nd4?
    (
      'Italian',
      'r1bqk2r/pppp1ppp/5n2/2b1p3/2BnP3/3P1N2/PPP2PPP/RNBQK2R w KQkq - 3 5',
      true,
      GamePhase.opening,
    ),
    (
      'Sicilian middlegame',
      'r1bq1rk1/pp2bppp/2np1n2/4p3/4P3/1NN5/PPP1BPPP/R1BQ1RK1 w - - 2 9',
      true,
      GamePhase.middlegame,
    ),
  ];

  test(
    'coach reads real positions',
    () async {
      AgnesKeyStore.debugKey = key;
      addTearDown(() => AgnesKeyStore.debugKey = null);
      final analyst = StockfishAnalyst(binaryPath: engine);
      addTearDown(analyst.dispose);
      final dialogue = AgnesDialogue();
      for (final (name, fen, white, phase) in positions) {
        final chess = ch.Chess()..load(fen);
        final toMove = (chess.turn == ch.Color.WHITE) == white;
        final best = await analyst.analyse(fen);
        final pass = toMove && !chess.in_check ? passTurn(fen) : null;
        final threat = pass == null
            ? const <EngineLine>[]
            : await analyst.analyse(pass, lines: 1);
        final points = coachPoints(
          fen: fen,
          playerWhite: white,
          phase: phase,
          h: analyzePosition(chess),
          engine: EngineView(best: best, threat: threat),
        );
        final brief = CoachBrief(
          playerWhite: white,
          phase: phase,
          eval: best.isEmpty
              ? null
              : evalWords(best.first.score, playerToMove: toMove),
          points: points,
        );
        // ignore: avoid_print
        print('\n== $name (${brief.eval})\n  ${points.take(4).join('\n  ')}');
        if (key == null) continue;
        for (final who in [CoachId.lee, CoachId.volkov]) {
          final line = await dialogue.say(
            who,
            brief,
            points.first,
            'The player asked what you see in the position.',
          );
          // ignore: avoid_print
          print('  ${who.title}: $line');
        }
      }
    },
    skip: engine == null ? 'set STOCKFISH_PATH (and AGNES_API_KEY)' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
