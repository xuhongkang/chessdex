import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/objectives/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tags_overlay encodes King\'s Gambit switch points', () async {
    final raw = await rootBundle.loadString(
      'assets/openings/tags_overlay.json',
    );
    final map = jsonDecode(raw) as Map<String, dynamic>;

    final kg = map['e2e4 e7e5 f2f4'] as Map<String, dynamic>;
    final tags = (kg['tags'] as List).map((e) => e.toString()).toList();
    expect(tags, contains('gambit'));
    expect(tags, contains('aggressive'));

    final counter = map['e2e4 e7e5 f2f4 d7d5'] as Map<String, dynamic>;
    final cTags = (counter['tags'] as List).map((e) => e.toString()).toList();
    expect(cTags, contains('counter_gambit'));
    expect(cTags, contains('king_safety_critical'));

    final trapLine =
        map['e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5'] as Map<String, dynamic>;
    expect(trapLine['trap'], isNotNull);

    // Prefix inherit simulation: longest match wins.
    List<OpeningTag> resolve(List<String> uci) {
      OpeningTag? parse(String s) => OpeningTag.tryParse(s);
      var bestLen = -1;
      var best = <OpeningTag>[];
      for (final e in map.entries) {
        final parts = e.key.trim().isEmpty
            ? <String>[]
            : e.key.trim().split(' ');
        if (parts.length > uci.length) continue;
        var ok = true;
        for (var i = 0; i < parts.length; i++) {
          if (parts[i] != uci[i]) {
            ok = false;
            break;
          }
        }
        if (!ok) continue;
        if (parts.length >= bestLen) {
          bestLen = parts.length;
          best = [
            for (final t in (e.value as Map)['tags'] as List)
              if (parse(t.toString()) != null) parse(t.toString())!,
          ];
        }
      }
      return best;
    }

    final accepted = resolve(['e2e4', 'e7e5', 'f2f4', 'e5f4']);
    expect(accepted, contains(OpeningTag.gambit));

    final falkbeer = resolve(['e2e4', 'e7e5', 'f2f4', 'd7d5']);
    expect(falkbeer, contains(OpeningTag.counterGambit));
    expect(falkbeer, isNot(contains(OpeningTag.gambit)));
  });
}
