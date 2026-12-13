import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';

/// Answers every request; remembers what it was asked about.
class _FakeDialogue implements CoachDialogue {
  _FakeDialogue(this.reply);
  final String? reply;
  int calls = 0;
  final List<CoachPoint> points = [];

  @override
  bool available = true;

  @override
  Future<String?> say(
    CoachId who,
    CoachBrief brief,
    CoachPoint point,
    String moment,
  ) async {
    calls++;
    points.add(point);
    return reply;
  }
}

Future<CoachBrief> _brief(CoachCue cue) async => CoachBrief(
  playerWhite: true,
  phase: GamePhase.middlegame,
  points: switch (cue) {
    CoachCue.win || CoachCue.loss || CoachCue.draw => const [
      CoachPoint('review', 'No pieces were given away all game.', 100),
    ],
    _ => const [
      CoachPoint(
        'target',
        'Their pawn on d6 has no pawn to protect it.',
        42,
        squares: {'d6'},
      ),
      CoachPoint(
        'passive',
        'Your knight on a3 is on the edge and reaches only 2 squares.',
        40,
        squares: {'a3'},
      ),
      CoachPoint('general', 'Find your least active piece.', 5),
    ],
  },
);

void main() {
  group('guardCoachLine', () {
    test('keeps general talk about squares and pieces', () {
      expect(
        guardCoachLine('"That d5 square looks *awfully* soft, kiddo."'),
        'That d5 square looks awfully soft, kiddo.',
      );
      expect(
        guardCoachLine('Your bishop on c1 is asleep. Wake it up. Seriously.'),
        'Your bishop on c1 is asleep. Wake it up.',
      );
    });

    test('drops anything that reads as move advice', () {
      for (final bad in [
        'Nf3 keeps it calm.',
        'Maybe exd5 is worth a look.',
        'Castle with O-O soon.',
        'Bring the knight to d5.',
        'Take on f7!',
        'That was a good move.',
        'You should play for the center now.',
        'e2-e4 is the classic.',
      ]) {
        expect(guardCoachLine(bad), isNull, reason: bad);
      }
    });

    test('drops squares the talking point never mentioned', () {
      expect(
        guardCoachLine('That pawn on d6 is lonely.', allowed: {'d6'}),
        'That pawn on d6 is lonely.',
      );
      expect(
        guardCoachLine('Your bishop on c1 is stuck.', allowed: {'d6'}),
        isNull,
      );
    });

    test('squaresIn finds the squares a line points at', () {
      expect(squaresIn('Look at d5 and the e-file near e4.'), {'d5', 'e4'});
    });
  });

  group('director with a dialogue writer', () {
    Future<CoachDirector> playLongGame(_FakeDialogue dialogue) async {
      final d = CoachDirector(
        random: math.Random(3),
        dialogue: dialogue,
        briefer: _brief,
      )..begin(CoachId.dre);
      final insights = <int, MoveInsight>{};
      for (var ply = 0; ply < 160; ply++) {
        insights[ply] = MoveInsight(
          uci: 'e2e4',
          byWhite: ply.isEven,
          grade: ply % 7 == 0 ? MoveGrade.mistake : null,
          tactics: ply % 9 == 0
              ? const [
                  TacticHit(TacticKind.pin, 'b5', ['c6']),
                ]
              : const [],
        );
        d.observe(
          CoachSnapshot(
            plies: ply + 1,
            playerWhite: true,
            insights: insights,
            grade: (ply ~/ 20).isEven ? PositionGrade.a : PositionGrade.dMinus,
          ),
        );
        await pumpEventQueue();
      }
      d.observe(
        CoachSnapshot(
          plies: 161,
          playerWhite: true,
          insights: insights,
          result: '0-1',
        ),
      );
      await pumpEventQueue();
      return d;
    }

    test('writes only a handful of lines, spaced out', () async {
      final dialogue = _FakeDialogue('That lonely pawn is a real target.');
      final d = await playLongGame(dialogue);
      expect(dialogue.calls, inInclusiveRange(1, CoachDirector.aiBudget));
      final ai = d.history.where((l) => l.ai).toList();
      expect(ai, isNotEmpty);
      for (var i = 1; i < ai.length; i++) {
        if (ai[i].cue != CoachCue.loss) {
          expect(
            ai[i].ply - ai[i - 1].ply,
            greaterThanOrEqualTo(CoachDirector.aiGap),
          );
        }
      }
      expect(d.history.length, lessThanOrEqualTo(CoachDirector.budget));
      expect(d.current?.cue, CoachCue.loss);
      expect(d.review?.text, 'No pieces were given away all game.');
    });

    test('never repeats a talking point', () async {
      final dialogue = _FakeDialogue('Something to look at.');
      await playLongGame(dialogue);
      final said = [
        for (final p in dialogue.points)
          if (p.kind != 'general') p.text,
      ];
      expect(said.toSet().length, said.length);
    });

    test('falls back to built-in lines when the writer fails', () async {
      final dialogue = _FakeDialogue(null);
      final d = await playLongGame(dialogue);
      expect(dialogue.calls, greaterThan(0));
      expect(d.history.where((l) => l.ai), isEmpty);
      expect(d.history, isNotEmpty);
    });

    test('three light-bulb thoughts a game, on their own budget', () async {
      final dialogue = _FakeDialogue('That d6 pawn has no friends.');
      final d = CoachDirector(dialogue: dialogue, briefer: _brief)
        ..begin(CoachId.ruth);
      for (var i = 0; i < 5; i++) {
        await d.hint();
      }
      final hints = d.history.where((l) => l.hint).toList();
      expect(hints, hasLength(CoachDirector.hintBudget));
      expect(hints.every((l) => l.ai), isTrue);
      expect(hints.first.squares, {'d6'});
      expect(d.canHint, isFalse);
      expect(d.aiUsed, 0);
    });
  });

  test('without a key, the coach states the point plainly', () async {
    final d = CoachDirector(briefer: _brief)..begin(CoachId.lee);
    await d.hint();
    await d.hint();
    final hints = d.history.where((l) => l.hint).toList();
    expect(hints.map((l) => l.text), [
      'Their pawn on d6 has no pawn to protect it.',
      'Your knight on a3 is on the edge and reaches only 2 squares.',
    ]);
    expect(hints.first.squares, {'d6'});
    expect(hints.any((l) => l.ai), isFalse);
  });

  test('the prompt carries the point, not the board', () {
    const point = CoachPoint('target', 'Their pawn on d6 is weak.', 40);
    final prompt = coachUserPrompt(
      const CoachBrief(
        playerWhite: true,
        phase: GamePhase.middlegame,
        eval: 'you are slightly better',
      ),
      point,
      'A quiet stretch.',
      const [],
    );
    expect(prompt, contains('TALKING POINT: Their pawn on d6 is weak.'));
    expect(prompt, contains('you are slightly better'));
    expect(prompt, isNot(contains('/pppp')));
    expect(
      coachSystemPrompt(CoachId.lee),
      contains(CoachLevel.beginner.speech),
    );
  });

  test('every coach speaks as the player\'s coach, in their own voice', () {
    for (final c in CoachId.values) {
      final system = coachSystemPrompt(c);
      expect(system, contains('COACH'));
      expect(system, contains('"You" and "your" always mean the player'));
      expect(system, contains('Never speak as the opponent'));
      expect(system, contains(c.voice));
    }
    for (final c in CoachId.values) {
      expect(
        coachSystemPrompt(c),
        contains('no accents, dialect, foreign words or catchphrases'),
      );
    }
  });
}
