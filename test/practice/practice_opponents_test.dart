import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_dialogue.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/practice/opponent_director.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

import '../support/fake_session.dart';

class _FakeWriter implements OpponentDialogue {
  final calls = <String>[];

  @override
  bool get available => true;

  @override
  Future<String?> say(PracticeOpponent who, String moment, String example) {
    calls.add(moment);
    return Future.value('Written for ${who.title}.');
  }
}

void main() {
  setUp(() {
    FeedbackSystem.instance.debugSink = (_) {};
    PracticeProgress.instance.reset();
  });
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  test('two dozen opponents, four per tier, getting stronger', () {
    expect(PracticeOpponent.values, hasLength(24));
    var floor = 0;
    for (final t in PracticeTier.values) {
      final here = PracticeOpponent.inTier(t);
      expect(here, hasLength(4), reason: t.name);
      final elos = here.map((o) => o.elo);
      expect(elos.reduce(math.min), greaterThanOrEqualTo(floor));
      floor = elos.reduce(math.max);
      expect(PxSprites.has(t.emblem), isTrue, reason: t.emblem);
    }
    for (final a in Attitude.values) {
      expect(PracticeOpponent.values.where((o) => o.attitude == a), isNotEmpty);
    }
    final coachSprites = CoachId.values.map((c) => c.sprite).toSet();
    final coachNames = CoachId.values.map((c) => c.title).toSet();
    for (final o in PracticeOpponent.values) {
      expect(coachSprites, isNot(contains(o.sprite)));
      expect(coachNames, isNot(contains(o.title)));
      expect(o.tags, isNotEmpty);
      expect(o.background, isNotEmpty);
      expect(o.funFact, isNotEmpty);
    }
  });

  test('each opponent has an exact, unique, believable rating', () {
    final ratings = PracticeOpponent.values.map((o) => o.rating).toList();
    expect(ratings.toSet().length, ratings.length);
    for (final o in PracticeOpponent.values) {
      expect(o.rating % 10, isNot(0), reason: o.name);
      expect(
        (o.rating - o.difficulty.elo).abs(),
        lessThanOrEqualTo(270),
        reason: o.name,
      );
      expect(o.elo, o.rating, reason: o.name);
    }
  });

  test('two wins in a tier unlock the next, in order', () {
    final p = PracticeProgress();
    expect(p.unlocked(PracticeTier.pawn), isTrue);
    expect(p.unlocked(PracticeTier.knight), isFalse);
    expect(p.recordWin(PracticeOpponent.tommy), isNull);
    expect(p.recordWin(PracticeOpponent.tommy), isNull);
    expect(p.unlocked(PracticeTier.knight), isFalse);
    expect(p.recordWin(PracticeOpponent.ellie), PracticeTier.knight);
    expect(p.highest, PracticeTier.knight);
    p.recordWin(PracticeOpponent.meilin);
    p.recordWin(PracticeOpponent.lupe);
    expect(p.unlocked(PracticeTier.king), isFalse, reason: 'tiers in order');
  });

  test('no put-on accents or borrowed catchphrases in anyone\'s lines', () {
    for (final o in PracticeOpponent.values) {
      for (final cue in CoachCue.values) {
        for (final line in o.lines(cue)) {
          expect(soundsPerformative(line), isFalse, reason: line);
        }
      }
    }
    for (final c in CoachId.values) {
      for (final cue in CoachCue.values) {
        for (final line in c.lines(cue)) {
          expect(soundsPerformative(line), isFalse, reason: line);
        }
      }
      expect(c.title, isNot(matches(RegExp('Auntie|Uncle|Grandpa|Sis'))));
    }
  });

  test('everyone has their own voice, and never gives a hint', () {
    const signature = [
      CoachCue.start,
      CoachCue.blunder,
      CoachCue.theirBlunder,
      CoachCue.great,
      CoachCue.idle,
      CoachCue.win,
      CoachCue.loss,
    ];
    for (final o in PracticeOpponent.values) {
      for (final cue in signature) {
        expect(opponentLines[o]?[cue], isNotEmpty, reason: '${o.name}/$cue');
      }
      for (final cue in CoachCue.values) {
        if (cue == CoachCue.book ||
            cue == CoachCue.leftBook ||
            cue == CoachCue.objective) {
          continue;
        }
        expect(o.lines(cue), isNotEmpty, reason: '${o.name}/$cue');
        for (final line in o.lines(cue)) {
          expect(squaresIn(line), isEmpty, reason: line);
        }
      }
    }
  });

  test('the opponent talks at a coach\'s pace, never repeating', () {
    final d = OpponentDirector(random: math.Random(3))
      ..begin(PracticeOpponent.tony);
    expect(d.current?.cue, CoachCue.start);
    final insights = <int, MoveInsight>{};
    const loud = [MoveGrade.blunder, MoveGrade.great, MoveGrade.brilliant];
    for (var ply = 0; ply < 120; ply++) {
      insights[ply] = MoveInsight(
        uci: 'e2e4',
        byWhite: ply.isEven,
        grade: loud[ply % loud.length],
      );
      d.observe(
        CoachSnapshot(
          plies: ply + 1,
          playerWhite: true,
          insights: insights,
          grade: ply.isEven ? PositionGrade.aPlus : PositionGrade.f,
        ),
      );
    }
    expect(d.history.length, lessThanOrEqualTo(OpponentDirector.budget - 1));
    final texts = d.history.map((l) => l.text).toList();
    expect(texts.toSet().length, texts.length);
    d.observe(
      CoachSnapshot(
        plies: 121,
        playerWhite: true,
        insights: insights,
        result: 'You won by checkmate',
      ),
    );
    expect(d.current?.cue, CoachCue.win);
    expect(opponentLines[PracticeOpponent.tony]![CoachCue.win], [
      d.current!.text,
    ]);
  });

  test('waiting lines are rare, rotate, and leave when they move', () {
    for (final o in PracticeOpponent.values) {
      final lines = o.lines(CoachCue.thinking);
      expect(lines.length, inInclusiveRange(5, 10), reason: o.name);
      expect(lines.toSet().length, lines.length, reason: o.name);
      for (final l in lines) {
        expect(l, isNot(contains('...')), reason: l);
        expect(l, isNot(contains('…')), reason: l);
      }
    }

    const who = PracticeOpponent.tony;
    final pool = OpponentDirector.waitingLines(who);
    final heard = <String>[];
    var thinks = 0;
    for (var game = 0; game < 8; game++) {
      final d = OpponentDirector(random: math.Random(game))..begin(who);
      final opening = d.current;
      // They think long on every one of their moves in a 60-ply game.
      for (var ply = 1; ply < 60; ply += 2) {
        thinks++;
        d.thinking(ply);
        final line = d.waiting;
        if (line != null) {
          heard.add(line.text);
          expect(d.current, same(line));
        }
        d.doneThinking();
        expect(d.waiting, isNull);
        if (line != null) expect(d.current, isNull);
      }
      expect(d.history.where((l) => l.cue == CoachCue.thinking), isEmpty);
      expect(d.history.first, same(opening));
    }
    expect(heard.length, lessThan(thinks / 6), reason: 'rare');
    expect(heard.length, greaterThanOrEqualTo(8), reason: 'not silent');
    // In order through the shuffled pool, never twice in a row, every line
    // used before any comes back.
    for (var i = 0; i < heard.length; i++) {
      expect(heard[i], pool[i % pool.length]);
    }
    expect(PracticeProgress.instance.waitsSaid(who), heard.length);
  });

  test('your blunder gets their reaction, in their words', () {
    final d = OpponentDirector(random: math.Random(1))
      ..begin(PracticeOpponent.rooke);
    d.observe(
      CoachSnapshot(
        plies: 7,
        playerWhite: true,
        insights: {
          6: const MoveInsight(
            uci: 'd1h5',
            byWhite: true,
            grade: MoveGrade.blunder,
          ),
        },
      ),
    );
    expect(d.current?.cue, CoachCue.blunder);
    expect(d.current?.text, contains('ERROR DETECTED'));
  });

  test('with a key, a few lines are written, none at the start', () async {
    final writer = _FakeWriter();
    final d = OpponentDirector(random: math.Random(2), dialogue: writer)
      ..begin(PracticeOpponent.kofi);
    expect(d.current?.ai, isFalse);
    d.observe(
      CoachSnapshot(
        plies: 12,
        playerWhite: true,
        insights: {
          11: const MoveInsight(
            uci: 'e2e4',
            byWhite: true,
            grade: MoveGrade.great,
          ),
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(writer.calls.single, contains('strong move against you'));
    expect(d.current?.text, 'Written for GM Kofi.');
    expect(d.current?.ai, isTrue);
  });

  test('the opponent prompt forbids coaching', () {
    final p = opponentSystemPrompt(PracticeOpponent.zeke);
    expect(p, contains('AGAINST'));
    expect(p, contains('never their coach'));
    expect(p, contains('Never mention squares'));
    expect(p, contains(PracticeOpponent.zeke.voice));
  });

  test('a practice game saves the opponent and what they said', () async {
    final h = await SessionHarness.start();
    await h.play(['e4', 'e5']);
    await h.emit(const GameOverEvent(result: 'You won on time'));
    final record = h.session.record!;
    final opp = h.session.practiceOpponent;
    expect(record.opponent, opp.name);
    expect(record.black, opp.title);
    expect(record.event, contains(opp.tier.label));
    expect(PracticeProgress.instance.hasBeaten(opp), isTrue);
    final theirs = record.dialogue.where((l) => l.speaker == Speaker.opponent);
    expect(theirs, isNotEmpty);
    expect(theirs.first.ply, 0);
    await h.dispose();
  });
}
