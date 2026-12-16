import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Languages the app ships. [code] names the folder under `assets/i18n/`.
enum AppLanguage {
  en('en', 'English', Locale('en')),
  zhHans(
    'zh_Hans',
    '简体中文',
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ),
  zhHant(
    'zh_Hant',
    '繁體中文',
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ),
  fr('fr', 'Français', Locale('fr')),
  ru('ru', 'Русский', Locale('ru')),
  es('es', 'Español', Locale('es'));

  const AppLanguage(this.code, this.native, this.locale);

  final String code;

  /// The language's name in itself, as shown in the picker.
  final String native;
  final Locale locale;

  bool get isChinese => this == zhHans || this == zhHant;

  static AppLanguage? byCode(String code) {
    for (final l in values) {
      if (l.code == code) return l;
    }
    return null;
  }

  /// Best match for the device's preferred languages.
  static AppLanguage fromSystem([List<Locale>? preferred]) {
    for (final l in preferred ?? PlatformDispatcher.instance.locales) {
      switch (l.languageCode) {
        case 'zh':
          final hant =
              l.scriptCode == 'Hant' ||
              (l.scriptCode == null &&
                  const {'TW', 'HK', 'MO'}.contains(l.countryCode));
          return hant ? zhHant : zhHans;
        case 'fr':
          return fr;
        case 'ru':
          return ru;
        case 'es':
          return es;
        case 'en':
          return en;
      }
    }
    return en;
  }
}

/// Translations keyed by the English source text. A missing entry falls back
/// to English, so untranslated text still reads.
///
/// Templates use `{name}` placeholders. Plural entries are objects keyed by
/// CLDR category (`one`, `few`, `many`, `other`).
class I18n extends ChangeNotifier {
  I18n._();

  static final I18n instance = I18n._();

  AppLanguage _language = AppLanguage.en;
  Map<String, Object> _table = const {};
  Map<String, Object> _openings = const {};

  AppLanguage get language => _language;

  /// Loads every `assets/i18n/<code>/*.json` file for [language].
  /// `openings.json` stays separate: its name fragments (Classical, Modern)
  /// would otherwise shadow the same words used elsewhere.
  Future<void> use(AppLanguage language) async {
    final table = <String, Object>{};
    final openings = <String, Object>{};
    if (language != AppLanguage.en) {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final prefix = 'assets/i18n/${language.code}/';
      for (final path in manifest.listAssets()) {
        if (!path.startsWith(prefix) || !path.endsWith('.json')) continue;
        final m = jsonDecode(await rootBundle.loadString(path)) as Map;
        final into = path.endsWith('/openings.json') ? openings : table;
        for (final e in m.entries) {
          final v = e.value;
          if (v is String && v.isNotEmpty) {
            into['${e.key}'] = v;
          } else if (v is Map) {
            into['${e.key}'] = v.map((k, v) => MapEntry('$k', '$v'));
          }
        }
      }
    }
    debugLoad(language, table, openings: openings);
  }

  @visibleForTesting
  void debugLoad(
    AppLanguage language,
    Map<String, Object> table, {
    Map<String, Object> openings = const {},
  }) {
    _language = language;
    _table = table;
    _openings = openings;
    notifyListeners();
  }

  /// One part of an opening name (family, variation, trap).
  String openingPart(String en) {
    final hit = _openings[en] ?? _table[en];
    return hit is String ? hit : en;
  }

  String tr(String en, [Map<String, Object?>? args]) {
    final hit = _table[en];
    final text = hit is String ? hit : en;
    return args == null ? text : fill(text, args);
  }

  /// [one] and [other] are the English forms; [other] is the lookup key.
  /// `{n}` is filled with [n] along with [args].
  String plural(int n, String one, String other, [Map<String, Object?>? args]) {
    final all = {'n': n, ...?args};
    final hit = _table[other];
    if (hit is Map<String, String>) {
      final form = hit[pluralCategory(_language, n)] ?? hit['other'];
      if (form != null) return fill(form, all);
    } else if (hit is String) {
      return fill(hit, all);
    }
    return fill(n == 1 ? one : other, all);
  }

  static String fill(String text, Map<String, Object?> args) {
    if (!text.contains('{')) return text;
    return text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
      final key = m[1]!;
      return args.containsKey(key) ? '${args[key]}' : m[0]!;
    });
  }

  /// CLDR plural category for whole numbers.
  static String pluralCategory(AppLanguage language, int n) {
    final a = n.abs();
    switch (language) {
      case AppLanguage.en:
      case AppLanguage.es:
        return a == 1 ? 'one' : 'other';
      case AppLanguage.fr:
        return a <= 1 ? 'one' : 'other';
      case AppLanguage.ru:
        final d = a % 10, h = a % 100;
        if (d == 1 && h != 11) return 'one';
        if (d >= 2 && d <= 4 && (h < 12 || h > 14)) return 'few';
        return 'many';
      case AppLanguage.zhHans:
      case AppLanguage.zhHant:
        return 'other';
    }
  }
}

/// Translates [en] into the current language, filling `{name}` from [args].
String tr(String en, [Map<String, Object?>? args]) =>
    I18n.instance.tr(en, args);

/// Plural form of [n]; see [I18n.plural].
String trn(int n, String one, String other, [Map<String, Object?>? args]) =>
    I18n.instance.plural(n, one, other, args);
