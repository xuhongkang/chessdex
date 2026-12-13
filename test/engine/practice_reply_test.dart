import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/engine/practice_difficulty.dart';

void main() {
  group('think time', () {
    test('grows with your thinking, up to a ceiling', () {
      const d = PracticeDifficulty.master;
      expect(d.thinkTimeFor(Duration.zero), d.moveTime);
      expect(
        d.thinkTimeFor(const Duration(seconds: 10)),
        d.moveTime + const Duration(seconds: 4),
      );
      expect(d.thinkTimeFor(const Duration(minutes: 5)), d.thinkCeiling);
    });

    test('fast time controls cap it', () {
      const d = PracticeDifficulty.expert;
      expect(
        d.thinkTimeFor(
          const Duration(seconds: 30),
          cap: const Duration(milliseconds: 1500),
        ),
        const Duration(milliseconds: 1500),
      );
    });

    test('stronger opponents may think longer', () {
      for (var i = 1; i < PracticeDifficulty.values.length; i++) {
        final weaker = PracticeDifficulty.values[i - 1];
        final stronger = PracticeDifficulty.values[i];
        expect(
          stronger.thinkCeiling,
          greaterThanOrEqualTo(weaker.thinkCeiling),
        );
        expect(stronger.moveTime, greaterThanOrEqualTo(weaker.moveTime));
      }
    });
  });

  group('fallback move', () {
    test('takes a free queen instead of the first legal move', () {
      expect(safestMove('3rk3/8/8/8/3Q4/8/8/4K3 b - - 0 1'), 'd8d4');
    });

    test('finds mate in one', () {
      expect(safestMove('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1'), 'a1a8');
    });

    test('does not hang a piece when nothing is on offer', () {
      // The bishop on c3 covers a1 and a5: the rook must not step there.
      final move = safestMove('r3k3/8/8/8/8/2B5/8/4K3 b - - 0 1')!;
      expect(['a8a1', 'a8a5'], isNot(contains(move)));
    });
  });
}
