// i18n: content

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/keywords/keyword_examples.dart';

/// How a keyword talks to the board while hovered.
enum KeywordBoardMode {
  /// No board change — gloss card only.
  none,

  /// Pulse-highlight squares/pieces on the *current* position.
  highlight,

  /// Temporarily replace the board with a teaching FEN until hover ends.
  demo,
}

class KeywordBoardEffect {
  const KeywordBoardEffect({
    required this.mode,
    this.highlightSquares = const {},
    this.arrows = const [],
    this.demoFen,
    this._demoCaption,
  });

  final KeywordBoardMode mode;
  final Set<String> highlightSquares;

  /// Drawn over the board with the highlights (demo arrows refer to the demo
  /// position and are dropped when the demo falls back to the live board).
  final List<BoardArrow> arrows;
  final String? demoFen;
  final String? _demoCaption;
  String? get demoCaption => switch (_demoCaption) {
    final c? => Notation.line(tr(c)),
    null => null,
  };

  static const none = KeywordBoardEffect(mode: KeywordBoardMode.none);
}

typedef KeywordBoardBuilder = KeywordBoardEffect Function(ch.Chess live);

/// Registry entry — gloss + optional board theatre.
class KeywordDefinition {
  const KeywordDefinition({
    required this.id,
    required this._gloss,
    this.aliases = const [],
    this.board = _noBoard,
  });

  /// The keyword in English: the lookup key, also its display name.
  final String id;

  /// The keyword as shown to the player.
  String get name => tr(id);
  final String _gloss;
  String get gloss => tr(_gloss);
  final List<String> aliases;
  final KeywordBoardBuilder board;

  static KeywordBoardEffect _noBoard(ch.Chess _) => KeywordBoardEffect.none;

  /// A textbook position that shows this idea, from [keywordExamples].
  KeywordBoardEffect? get example => keywordExamples[id];

  /// Objective-row hover: never wipe the live game.
  /// Demo keywords fall back to their [KeywordBoardEffect.highlightSquares]
  /// when present; otherwise they contribute nothing (gloss-only).
  /// When demos are allowed and the live board has nothing to point at, the
  /// [example] position stands in.
  KeywordBoardEffect boardForContext(ch.Chess live, {required bool allowDemo}) {
    final effect = board(live);
    final empty =
        effect.mode == KeywordBoardMode.none ||
        (effect.highlightSquares.isEmpty && effect.arrows.isEmpty);
    if (allowDemo && empty && example != null) return example!;
    if (!allowDemo && effect.mode == KeywordBoardMode.demo) {
      if (effect.highlightSquares.isEmpty) return KeywordBoardEffect.none;
      return KeywordBoardEffect(
        mode: KeywordBoardMode.highlight,
        highlightSquares: effect.highlightSquares,
      );
    }
    return effect;
  }
}
