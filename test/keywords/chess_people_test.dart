import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/keywords/chess_people.dart';
import 'package:chessdex/keywords/keyword_registry.dart';

void main() {
  test('every person links to real keywords, and keywords link back', () {
    final ids = {for (final k in KeywordRegistry.all) k.id};
    for (final p in ChessPerson.values) {
      expect(p.keywords, isNotEmpty, reason: p.name);
      for (final k in p.keywords) {
        expect(ids, contains(k), reason: '${p.name} -> $k');
        expect(ChessPerson.behind(k), contains(p));
      }
    }
  });

  test('each card says who they were and what they introduced', () {
    for (final p in ChessPerson.values) {
      expect(p.about, isNotEmpty, reason: p.name);
      expect(
        p.ideas,
        matches(RegExp(r'^(He|His) ')),
        reason: '${p.name}: ideas open with the person, not the concept',
      );
      expect(p.ideas, isNot(contains('...')), reason: p.name);
    }
  });

  test('every person is credited by name in the teaching texts', () {
    final texts = [
      for (final path in [
        'lib/objectives/objective_defs.dart',
        'lib/objectives/check_prompts.dart',
        'lib/objectives/objective_engine.dart',
        'lib/keywords/keyword_registry.dart',
        'lib/keywords/keyword_examples.dart',
        'lib/ui/screens/database_screen.dart',
      ])
        File(path).readAsStringSync(),
    ].join('\n');
    for (final p in ChessPerson.values) {
      expect(texts, contains(p.name), reason: p.name);
    }
  });
}
