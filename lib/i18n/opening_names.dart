import 'package:chessdex/i18n/i18n.dart';

/// Shows English opening names (`Sicilian Defense: Najdorf Variation`) in the
/// current language. Families and well-known variations come from
/// `assets/i18n/<code>/openings.json`; lesser-known parts stay in English.
abstract final class OpeningNames {
  static String display(String name) {
    if (I18n.instance.language == AppLanguage.en) return name;
    final language = I18n.instance.language;
    final colon = switch (language) {
      AppLanguage.zhHans || AppLanguage.zhHant => '：',
      AppLanguage.fr => '\u00A0: ',
      _ => ': ',
    };
    final comma = language.isChinese ? '，' : ', ';
    return [
      for (final segment in name.split(':'))
        [
          for (final p in segment.split(','))
            if (p.trim().isNotEmpty) I18n.instance.openingPart(p.trim()),
        ].join(comma),
    ].join(colon);
  }
}
