import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/game/game_phase.dart';

void main() {
  test('start position is opening', () {
    final chess = ch.Chess();
    expect(detectGamePhase(chess), GamePhase.opening);
  });

  test('speelman-style sparse material is endgame', () {
    // King and pawn endgame.
    final chess = ch.Chess();
    chess.load('8/8/8/4k3/8/8/4P3/4K3 w - - 0 1');
    expect(detectGamePhase(chess), GamePhase.endgame);
  });
}
