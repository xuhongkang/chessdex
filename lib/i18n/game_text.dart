import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/practice/practice_opponents.dart';

/// Results and player names that are stored and parsed in English (history,
/// PGN, result classification) but shown in the reader's language.
abstract final class GameText {
  static String result(String raw) => switch (raw) {
    'White wins on time' => tr('White wins on time'),
    'Black wins on time' => tr('Black wins on time'),
    'White wins by checkmate' => tr('White wins by checkmate'),
    'Black wins by checkmate' => tr('Black wins by checkmate'),
    'Draw by stalemate' => tr('Draw by stalemate'),
    'Draw by agreement' => tr('Draw by agreement'),
    'Draw' => tr('Draw'),
    'You resigned' => tr('You resigned'),
    'Game over' => tr('Game over'),
    _ => raw,
  };

  /// Practice events are stored as `Practice · Novice` or
  /// `Practice · Rook tier`; other events (site names) stay as stored.
  static String event(String raw) {
    const practice = 'Practice · ';
    if (!raw.startsWith(practice)) return raw;
    final rest = raw.substring(practice.length);
    final tier = rest.endsWith(' tier')
        ? rest.substring(0, rest.length - ' tier'.length)
        : null;
    return tr('Practice · {what}', {
      'what': tier == null ? tr(rest) : tr('{tier} tier', {'tier': tr(tier)}),
    });
  }

  static String name(String raw) => switch (raw) {
    'You' => tr('You'),
    'Opponent' => tr('Opponent'),
    'White' => tr('White'),
    'Black' => tr('Black'),
    _ =>
      PracticeOpponent.values
              .where((o) => o.title == raw)
              .firstOrNull
              ?.shownName ??
          raw,
  };
}
