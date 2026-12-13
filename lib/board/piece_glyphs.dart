import 'package:chess/chess.dart' as ch;
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/piece_tracker.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';

/// Generated 16x16 pixel piece set (see `tool/sprites/pieces.txt`).
abstract final class PieceGlyphs {
  static String assetFor(ch.Piece piece) =>
      'assets/pieces/${pieceKey(piece)}.svg';

  static Widget sprite(ch.Piece piece, {required double size}) =>
      PxSprite(pieceKey(piece), size: size);

  /// Fallback unicode (tests / missing assets).
  static String forPiece(ch.Piece piece) {
    final isWhite = piece.color == ch.Color.WHITE;
    return switch (piece.type.name) {
      'k' => isWhite ? '♔' : '♚',
      'q' => isWhite ? '♕' : '♛',
      'r' => isWhite ? '♖' : '♜',
      'b' => isWhite ? '♗' : '♝',
      'n' => isWhite ? '♘' : '♞',
      'p' => isWhite ? '♙' : '♟',
      _ => '',
    };
  }
}
