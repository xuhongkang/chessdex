import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_pick.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/safety_check.dart';
import 'package:chessdex/practice/practice_opponents.dart';

PracticeOpponent _of(PracticeTier tier) =>
    PracticeOpponent.values.firstWhere((o) => o.tier == tier);

void main() {
  group('Fundamentals recommendation', () {
    test('practice: until someone from the third tier is beaten', () {
      expect(recommendFundamentals(practice: true), isTrue);
      expect(
        recommendFundamentals(
          practice: true,
          beaten: [_of(PracticeTier.pawn), _of(PracticeTier.knight)],
        ),
        isTrue,
      );
      expect(
        recommendFundamentals(
          practice: true,
          beaten: [_of(PracticeTier.bishop)],
        ),
        isFalse,
      );
    });

    test('online: the best rating across time controls is under 1200', () {
      const low = PlayerProfile(
        username: 'a',
        rating: 900,
        ratings: {'blitz': 1100, 'rapid': 1150},
      );
      const mixed = PlayerProfile(
        username: 'b',
        rating: 900,
        ratings: {'blitz': 1100, 'rapid': 1250},
      );
      expect(bestRating(mixed), 1250);
      expect(recommendFundamentals(practice: false, profile: low), isTrue);
      expect(recommendFundamentals(practice: false, profile: mixed), isFalse);
      expect(
        recommendFundamentals(
          practice: false,
          profile: const PlayerProfile(username: 'c'),
        ),
        isFalse,
        reason: 'no rating read yet',
      );
    });
  });

  test('the filter lists every coach who trains the objective', () {
    expect(coachesFor(null), CoachId.values);
    for (final o in Objective.values) {
      final list = coachesFor(o);
      expect(list, isNotEmpty, reason: o.name);
      expect(list.every((c) => c.objectives.contains(o)), isTrue);
    }
    expect(coachesFor(Objective.fundamentals), isNot(contains(CoachId.volkov)));
    expect(coachesFor(Objective.counter), contains(CoachId.volkov));
  });

  test('each objective covers every stage with its own endgame', () {
    const pins = {
      Objective.fundamentals: 'mate',
      Objective.pressure: 'winning',
      Objective.control: 'level',
      Objective.counter: 'holding',
    };
    for (final o in Objective.values) {
      for (final p in GamePhase.values) {
        expect(o.lenses(p), isNotEmpty, reason: '${o.name} ${p.name}');
      }
      final end = o
          .lenses(GamePhase.endgame)
          .where((u) => u.lens == Lens.endgame)
          .single;
      expect(end.pin, pins[o]);
      expect(Lens.endgame.def.branch(end.pin!).id, end.pin);
    }
  });

  test('old saved objective names map onto the four', () {
    expect(Objective.byName('pieceSafety'), Objective.fundamentals);
    expect(Objective.byName('attacking'), Objective.pressure);
    expect(Objective.byName('maneuvering'), Objective.control);
    expect(Objective.byName('counterplay'), Objective.counter);
  });

  group('safety check', () {
    test('names their checks, captures and what is left to be won', () {
      // 1.e4 e5 2.Nf3 Nc6, and the knight goes to g5 where nothing guards it.
      const fen =
          'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3';
      final c = SafetyCheck.read(fen, 'f3', 'g5')!;
      expect(c.san, 'Ng5');
      expect(c.captures, contains('Qxg5'));
      expect(c.loose, contains('knight on g5'));
      expect(c.clear, isFalse);
    });

    test('a quiet developing move allows nothing', () {
      const fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
      final c = SafetyCheck.read(fen, 'g1', 'f3')!;
      expect(c.clear, isTrue);
    });

    test('an illegal move reads as null', () {
      expect(SafetyCheck.read(_start, 'e2', 'e5'), isNull);
    });
  });
}

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
