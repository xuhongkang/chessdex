import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rare = {CoachCue.brilliant, CoachCue.win, CoachCue.loss, CoachCue.draw};

  test('every coach has several lines for every moment', () {
    for (final c in CoachId.values) {
      for (final cue in CoachCue.values) {
        if (cue == CoachCue.thinking) continue; // practice opponents only
        final lines = c.lines(cue);
        expect(
          lines.length,
          greaterThanOrEqualTo(rare.contains(cue) ? 2 : 3),
          reason: '${c.name}.${cue.name}',
        );
        expect(lines.toSet().length, lines.length, reason: '${c.name} dupes');
      }
    }
  });

  test('the cast fills the eight slots; only Fundamentals is shared', () {
    final slots = <String, List<CoachId>>{};
    for (final c in CoachId.values) {
      expect(c.objectives, isNotEmpty, reason: c.name);
      expect(c.objectives.toSet().length, c.objectives.length);
      if (c.objectives.length > 1) {
        expect(c.objectives, isNot(contains(Objective.fundamentals)));
      }
      final key = ([for (final o in c.objectives) o.index]..sort()).join();
      (slots[key] ??= []).add(c);
    }
    expect(slots.length, 8, reason: '$slots');
    for (final e in slots.entries) {
      if (e.key == '${Objective.fundamentals.index}') continue;
      expect(e.value.length, 1, reason: '${e.value} share a slot');
    }
    for (final o in Objective.values) {
      expect(
        CoachId.values.where((c) => c.objectives.contains(o)),
        isNotEmpty,
        reason: o.name,
      );
    }
    for (final c in CoachId.values) {
      expect(
        c.style,
        isNot(c.objectives.map((o) => o.label).join(' and ')),
        reason: '${c.name} has no written style',
      );
    }
  });

  test('coaches show their objectives as tags, with no move-count goals', () {
    for (final c in CoachId.values) {
      for (final o in c.objectives) {
        expect(o.chip, isNot(contains('TASK')), reason: o.chip);
        expect(o.chip, isNot(matches(RegExp(r'\d'))), reason: o.chip);
      }
      final colors = {for (final o in c.objectives) objectiveAccent(o)};
      expect(colors.length, c.objectives.length, reason: '${c.name} colors');
    }
  });
}
