import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/i18n/opening_names.dart';
import 'package:chessdex/keywords/keyword_registry.dart';

void main() {
  tearDown(() => I18n.instance.debugLoad(AppLanguage.en, const {}));

  test('keywords match inflected forms in French and Russian', () {
    List<String> found(String text) => [
      for (final m in KeywordRegistry.find(text))
        '${m.def.id}:${text.substring(m.start, m.end)}',
    ];
    I18n.instance.debugLoad(AppLanguage.ru, {
      'passed': 'проходная пешка',
      'outpost': 'форпост',
    });
    expect(found('Две проходные пешки и форпосты.'), [
      'passed:проходные пешки',
      'outpost:форпосты',
    ]);
    I18n.instance.debugLoad(AppLanguage.fr, {'passed': 'pion passé'});
    expect(found('Deux pions passés liés.'), ['passed:pions passés']);
    expect(found('Un pionnier passe.'), isEmpty);
    I18n.instance.debugLoad(AppLanguage.zhHans, {'outpost': '前哨'});
    expect(found('马跳到前哨站'), ['outpost:前哨']);
    I18n.instance.debugLoad(AppLanguage.es, {
      'passed': 'peón pasado',
      'outpost': 'puesto avanzado',
    });
    expect(found('Dos peones pasados y puestos avanzados.'), [
      'passed:peones pasados',
      'outpost:puestos avanzados',
    ]);
  });

  test('English falls through and fills placeholders', () {
    expect(tr('{who} is thinking', {'who': 'Tommy'}), 'Tommy is thinking');
    expect(trn(1, '{n} move', '{n} moves'), '1 move');
    expect(trn(3, '{n} move', '{n} moves'), '3 moves');
  });

  test('translations and Russian plural forms', () {
    I18n.instance.debugLoad(AppLanguage.ru, {
      '{who} is thinking': '{who} думает',
      '{n} moves': {'one': '{n} ход', 'few': '{n} хода', 'many': '{n} ходов'},
    });
    expect(tr('{who} is thinking', {'who': 'Томми'}), 'Томми думает');
    expect(tr('Untranslated'), 'Untranslated');
    String moves(int n) => trn(n, '{n} move', '{n} moves');
    expect(moves(1), '1 ход');
    expect(moves(3), '3 хода');
    expect(moves(5), '5 ходов');
    expect(moves(11), '11 ходов');
    expect(moves(21), '21 ход');
    expect(moves(22), '22 хода');
  });

  test('system language picks the right Chinese script', () {
    AppLanguage pick(Locale l) => AppLanguage.fromSystem([l]);
    expect(pick(const Locale('zh', 'CN')), AppLanguage.zhHans);
    expect(pick(const Locale('zh', 'TW')), AppLanguage.zhHant);
    expect(
      pick(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')),
      AppLanguage.zhHant,
    );
    expect(pick(const Locale('fr', 'CA')), AppLanguage.fr);
    expect(pick(const Locale('es', 'MX')), AppLanguage.es);
    expect(pick(const Locale('de')), AppLanguage.en);
    expect(I18n.pluralCategory(AppLanguage.es, 0), 'other');
    expect(I18n.pluralCategory(AppLanguage.es, 1), 'one');
    expect(I18n.pluralCategory(AppLanguage.es, 2), 'other');
  });

  test('moves show local piece letters', () {
    I18n.instance.debugLoad(AppLanguage.fr, const {});
    expect(Notation.san('Nf3'), 'Cf3');
    expect(Notation.san('exd8=Q+'), 'exd8=D+');
    expect(Notation.san('O-O'), 'O-O');
    expect(Notation.line('1.e4 e5 2.Nf3 Nc6 3.Bb5'), '1.e4 e5 2.Cf3 Cc6 3.Fb5');
    I18n.instance.debugLoad(AppLanguage.ru, const {});
    expect(Notation.san('Kxe2'), 'Крxe2');
    Notation.local = false;
    expect(Notation.san('Kxe2'), 'Kxe2');
    Notation.local = true;
    I18n.instance.debugLoad(AppLanguage.zhHans, const {});
    expect(Notation.san('Nf3'), 'Nf3');
    I18n.instance.debugLoad(AppLanguage.es, const {});
    expect(Notation.san('Nf3'), 'Cf3');
    expect(Notation.san('Bb5'), 'Ab5');
    expect(Notation.san('exd8=Q+'), 'exd8=D+');
    expect(Notation.line('1.e4 e5 2.Nf3 Nc6 3.Bb5'), '1.e4 e5 2.Cf3 Cc6 3.Ab5');
  });

  test('opening names translate family and known variations', () {
    I18n.instance.debugLoad(AppLanguage.fr, {
      'Sicilian Defense': 'Défense sicilienne',
      'Najdorf Variation': 'Variante Najdorf',
    });
    expect(
      OpeningNames.display('Sicilian Defense: Najdorf Variation, Zagreb'),
      'Défense sicilienne\u00A0: Variante Najdorf, Zagreb',
    );
    I18n.instance.debugLoad(AppLanguage.en, const {});
    expect(OpeningNames.display('Sicilian Defense'), 'Sicilian Defense');
  });

  test('shipped translations keep placeholders and avoid ellipses', () {
    final dir = Directory('assets/i18n');
    final problems = <String>[];
    Set<String> holes(String s) =>
        RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m[1]!).toSet();
    for (final lang in AppLanguage.values) {
      final folder = Directory('${dir.path}/${lang.code}');
      if (!folder.existsSync()) continue;
      for (final f in folder.listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final table = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        for (final e in table.entries) {
          final forms = e.value is Map
              ? (e.value as Map).values.map((v) => '$v')
              : ['${e.value}'];
          final want = holes(e.key);
          for (final form in forms) {
            final got = holes(form);
            final ok = e.value is Map
                ? got.difference({...want, 'n'}).isEmpty
                : got.length == want.length && got.containsAll(want);
            if (!ok) problems.add('${lang.code}: ${e.key} -> $form');
            if (form.contains('\u2026') || form.contains('...')) {
              problems.add('${lang.code}: ellipsis in ${e.key}');
            }
          }
        }
      }
    }
    expect(problems, isEmpty);
  });
}
