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

  test('each coach trains two or three objectives, a set no one else has', () {
    final sets = {for (final c in CoachId.values) c: c.objectives.toSet()};
    for (final a in CoachId.values) {
      expect(a.objectives.length, inInclusiveRange(2, 3), reason: a.name);
      expect(sets[a]!.length, a.objectives.length, reason: '${a.name} dupes');
      for (final b in CoachId.values) {
        if (a.index >= b.index) continue;
        expect(
          sets[a]!.containsAll(sets[b]!) && sets[b]!.containsAll(sets[a]!),
          isFalse,
          reason: '${a.name} and ${b.name} train the same objectives',
        );
      }
    }
    for (final c in Objective.values) {
      final users = CoachId.values.where((x) => x.objectives.contains(c));
      expect(users.length, inInclusiveRange(2, 4), reason: c.name);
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
