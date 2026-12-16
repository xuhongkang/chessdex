import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';

/// Pre-written lines for watching each famous game with each coach, shipped
/// in [asset] (see `test/manual/famous_dialogue_gen_test.dart`), with a
/// translation per language in [assetFor] where one exists.
class FamousDialogue extends ChangeNotifier {
  FamousDialogue._();
  static final instance = FamousDialogue._();

  static const asset = 'assets/famous/dialogue.json';

  /// The lines for [language]; [asset] for English.
  static String assetFor(AppLanguage language) => language == AppLanguage.en
      ? asset
      : 'assets/famous/dialogue.${language.code}.json';

  /// game id → coach name → lines.
  Map<String, Map<String, List<SpokenLine>>> _data = const {};
  Future<void>? _loading;
  AppLanguage? _language;
  bool _listening = false;

  bool get loaded => _data.isNotEmpty;

  /// Loads the lines for the current language, and again whenever it
  /// changes.
  Future<void> load() {
    if (!_listening) {
      _listening = true;
      I18n.instance.addListener(_onLanguage);
    }
    return _loading ??= _load(I18n.instance.language);
  }

  void _onLanguage() {
    final language = I18n.instance.language;
    if (_loading == null || language == _language) return;
    _loading = _load(language);
  }

  /// Falls back to English when [language] has no file (or a broken one).
  Future<void> _load(AppLanguage language) async {
    _language = language;
    Map<String, Map<String, List<SpokenLine>>>? data;
    if (language != AppLanguage.en) {
      try {
        data = parse(await rootBundle.loadString(assetFor(language)));
      } catch (_) {
        data = null;
      }
    }
    if (data == null) {
      try {
        data = parse(await rootBundle.loadString(asset));
      } catch (_) {
        data = const {};
      }
    }
    if (language != _language) return;
    _data = data;
    notifyListeners();
  }

  static Map<String, Map<String, List<SpokenLine>>> parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final g in json.entries)
        g.key: {
          for (final c in (g.value as Map<String, dynamic>).entries)
            c.key: [for (final l in c.value as List) ?SpokenLine.fromJson(l)],
        },
    };
  }

  /// Moves named in a line are shown in the reader's piece letters.
  List<SpokenLine> lines(String gameId, CoachId coach) => [
    for (final l in _data[gameId]?[coach.name] ?? const <SpokenLine>[])
      switch (Notation.line(l.text)) {
        final text when text == l.text => l,
        final text => SpokenLine(l.ply, text, speaker: l.speaker),
      },
  ];

  /// Coaches with lines for [gameId], in cast order.
  List<CoachId> coachesFor(String gameId) => [
    for (final c in CoachId.values)
      if (_data[gameId]?[c.name]?.isNotEmpty ?? false) c,
  ];
}
