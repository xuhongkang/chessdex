import 'package:chessdex/i18n/i18n.dart';

/// Piece letters for showing moves. PGN, typed moves and engine I/O stay in
/// English letters; only what the player reads changes.
abstract final class Notation {
  /// False shows English letters (K Q R B N) in every language.
  static bool local = true;

  static const _letters = {
    AppLanguage.fr: {'K': 'R', 'Q': 'D', 'R': 'T', 'B': 'F', 'N': 'C'},
    AppLanguage.es: {'K': 'R', 'Q': 'D', 'R': 'T', 'B': 'A', 'N': 'C'},
    AppLanguage.ru: {'K': 'Кр', 'Q': 'Ф', 'R': 'Л', 'B': 'С', 'N': 'К'},
  };

  static Map<String, String>? get _map =>
      local ? _letters[I18n.instance.language] : null;

  /// One English SAN move in the reader's letters (`Nf3` → `Cf3` in French
  /// and Spanish, `Ab5` for `Bb5` in Spanish).
  static String san(String move) {
    final map = _map;
    if (map == null || move.isEmpty) return move;
    var out = move;
    final first = map[out[0]];
    if (first != null) out = first + out.substring(1);
    final promo = RegExp(r'=([QRBN])').firstMatch(out);
    if (promo != null) {
      out = out.replaceRange(promo.start + 1, promo.end, map[promo[1]!]!);
    }
    return out;
  }

  /// Every SAN move inside running text (`1.e4 e5 2.Nf3`).
  static String line(String text) {
    if (_map == null) return text;
    return text.replaceAllMapped(
      RegExp(r'(?<![A-Za-z])[KQRBN][a-h]?[1-8]?x?[a-h][1-8](=[QRBN])?[+#]?'),
      (m) => san(m[0]!),
    );
  }
}
