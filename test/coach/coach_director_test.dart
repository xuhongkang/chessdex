import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  test('every coach has lines for every cue', () {
    for (final c in CoachId.values) {
      for (final cue in CoachCue.values) {
        if (cue == CoachCue.thinking) continue; // practice opponents only
        expect(c.lines(cue), isNotEmpty, reason: '${c.name} / ${cue.name}');
      }
    }
  });

  test('a busy game never gets more than a dozen lines, none repeated', () {
    final d = CoachDirector(random: math.Random(1))..begin(CoachId.volkov);
    expect(d.current?.cue, CoachCue.start);

    final insights = <int, MoveInsight>{};
    const loud = [
      MoveGrade.brilliant,
      MoveGrade.blunder,
      MoveGrade.great,
      MoveGrade.mistake,
    ];
    for (var ply = 0; ply < 120; ply++) {
      insights[ply] = MoveInsight(
        uci: 'e2e4',
        byWhite: ply.isEven,
        grade: loud[ply % loud.length],
        tactics: const [
          TacticHit(TacticKind.fork, 'e4', ['d6', 'f6']),
        ],
      );
      d.observe(
        CoachSnapshot(
          plies: ply + 1,
          playerWhite: true,
          insights: insights,
          grade: ply.isEven ? PositionGrade.aPlus : PositionGrade.f,
          tasksJustDone: 1,
        ),
      );
    }
    expect(d.history.length, lessThanOrEqualTo(CoachDirector.budget - 1));
    final texts = d.history.map((l) => l.text).toList();
    expect(texts.toSet().length, texts.length);
    for (var i = 1; i < d.history.length; i++) {
      expect(d.history[i].ply - d.history[i - 1].ply, greaterThanOrEqualTo(2));
    }

    d.observe(
      CoachSnapshot(
        plies: 121,
        playerWhite: true,
        insights: insights,
        result: '1-0',
      ),
    );
    expect(d.current?.cue, CoachCue.win);
    expect(d.history.length, lessThanOrEqualTo(CoachDirector.budget));
  });

  test('task counts per objective reach the director', () {
    final d = CoachDirector(random: math.Random(2))..begin(CoachId.lee);
    d.observe(
      CoachSnapshot(
        plies: 20,
        playerWhite: true,
        insights: const {},
        tasksJustDone: 1,
        objectiveTasks: {CoachId.lee.objectives.first: 2},
      ),
    );
    expect(d.objectiveTasks[CoachId.lee.objectives.first], 2);
    expect(d.history.map((l) => l.cue), contains(CoachCue.objective));
  });

  test('no coach, no lines', () {
    final d = CoachDirector()..begin(null);
    d.observe(const CoachSnapshot(plies: 1, playerWhite: true, insights: {}));
    expect(d.history, isEmpty);
    expect(d.active, isFalse);
  });
}
