import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/history/famous_dialogue.dart';
import 'package:chessdex/history/famous_games.dart';

void main() {
  test('every famous game ships lines for every coach', () {
    final data = FamousDialogue.parse(
      File(FamousDialogue.asset).readAsStringSync(),
    );
    for (final g in famousGames) {
      final plies = g.record.san.length;
      final byCoach = data[g.id];
      expect(byCoach, isNotNull, reason: g.id);
      expect(byCoach!.keys, CoachId.values.map((c) => c.name), reason: g.id);
      final texts = <String>{};
      for (final MapEntry(key: coach, value: lines) in byCoach.entries) {
        expect(lines.length, greaterThanOrEqualTo(3), reason: '${g.id} $coach');
        final ps = [for (final l in lines) l.ply];
        expect(ps, [...ps]..sort(), reason: '${g.id} $coach');
        expect(ps.first, greaterThanOrEqualTo(1));
        expect(ps.last, lessThanOrEqualTo(plies), reason: '${g.id} $coach');
        texts.addAll(lines.map((l) => l.text));
      }
      expect(texts.length, greaterThan(CoachId.values.length * 2));
    }
  });
}
