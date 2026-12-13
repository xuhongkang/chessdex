import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

void main() {
  test('starting position is semi-open / undeveloped', () {
    final chess = ch.Chess();
    final h = analyzePosition(chess);
    expect(h.whiteMinorsDeveloped, 0);
    expect(h.blackMinorsDeveloped, 0);
    expect(h.whiteCanCastle, isTrue);
    expect(h.materialDeltaWhite, 0);
  });

  test('Italian development counts minors off home', () {
    final chess = ch.Chess();
    for (final san in ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']) {
      expect(chess.move(san), isTrue, reason: san);
    }
    final h = analyzePosition(chess);
    expect(h.whiteMinorsDeveloped, greaterThanOrEqualTo(2));
    expect(h.pawnChainLocked, isFalse);
    expect(h.character, isNot(PositionCharacter.closed));
  });

  test('French Advance locks the center', () {
    final chess = ch.Chess();
    for (final san in ['e4', 'e6', 'd4', 'd5', 'e5', 'c5', 'c3']) {
      expect(chess.move(san), isTrue, reason: san);
    }
    final h = analyzePosition(chess);
    expect(h.pawnChainLocked, isTrue);
    expect(
      h.character == PositionCharacter.closed ||
          h.character == PositionCharacter.semiOpen,
      isTrue,
    );
  });

  test('material delta reflects a missing queen', () {
    final chess = ch.Chess();
    chess.load('4k3/8/8/8/8/8/8/3QK3 w - - 0 1');
    final h = analyzePosition(chess);
    expect(h.materialDeltaWhite, 9);
  });
}
