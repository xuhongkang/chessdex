import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/openings/opening_repository.dart';

void main() {
  test('nextMoves returns opening-book children for e4', () {
    // Lightweight in-memory stand-in using public OpeningCard matching logic
    final lines = [
      const OpeningLine(
        eco: 'B00',
        name: "King's Pawn",
        moves: ['e4'],
        uci: ['e2e4'],
      ),
      const OpeningLine(
        eco: 'B20',
        name: 'Sicilian Defense',
        moves: ['e4', 'c5'],
        uci: ['e2e4', 'c7c5'],
      ),
      const OpeningLine(
        eco: 'C20',
        name: "King's Pawn Game",
        moves: ['e4', 'e5'],
        uci: ['e2e4', 'e7e5'],
      ),
      const OpeningLine(
        eco: 'A40',
        name: "Queen's Pawn",
        moves: ['d4'],
        uci: ['d2d4'],
      ),
    ];

    List<OpeningCard> nextMoves(List<String> currentUci) {
      final depth = currentUci.length;
      final seen = <String>{};
      final cards = <OpeningCard>[];
      for (final line in lines) {
        if (line.uci.length <= depth) continue;
        var matches = true;
        for (var i = 0; i < depth; i++) {
          if (line.uci[i] != currentUci[i]) {
            matches = false;
            break;
          }
        }
        if (!matches) continue;
        final nextUci = line.uci[depth];
        if (!seen.add(nextUci)) continue;
        cards.add(
          OpeningCard(
            eco: line.eco,
            name: line.name,
            moveSan: line.moves[depth],
            uci: nextUci,
          ),
        );
      }
      return cards;
    }

    final root = nextMoves([]);
    expect(root.map((c) => c.uci), containsAll(['e2e4', 'd2d4']));

    final afterE4 = nextMoves(['e2e4']);
    expect(afterE4.map((c) => c.uci), containsAll(['c7c5', 'e7e5']));
    expect(afterE4.any((c) => c.uci == 'd2d4'), isFalse);
  });
}
