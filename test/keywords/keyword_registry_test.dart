import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/keywords/keyword_registry.dart';

void main() {
  test('resolves aliases and stems', () {
    expect(KeywordRegistry.resolve('castling')?.id, 'castle');
    expect(KeywordRegistry.resolve('heavies')?.id, 'heavy');
    expect(KeywordRegistry.resolve('development')?.id, 'develop');
  });

  test('develop and minor light up different squares', () {
    final chess = ch.Chess();
    final develop = KeywordRegistry.resolve('develop')!;
    final minor = KeywordRegistry.resolve('minor')!;
    expect(minor.board(chess).mode, KeywordBoardMode.highlight);

    final developNoDemo = develop.boardForContext(chess, allowDemo: false);
    expect(developNoDemo.mode, KeywordBoardMode.highlight);
    // Undeveloped home pieces — not the same set as "all minors".
    final minorSquares = minor.board(chess).highlightSquares;
    expect(developNoDemo.highlightSquares, isNot(equals(minorSquares)));
    expect(
      developNoDemo.highlightSquares,
      containsAll(['a1', 'h1', 'a8', 'h8']),
    );
  });

  test('objective text unions highlights without demos wiping', () {
    final chess = ch.Chess();
    final effect = KeywordRegistry.highlightOnlyFromText(
      'Develop your minor pieces',
      chess,
    );
    expect(effect.mode, KeywordBoardMode.highlight);
    // "pieces" lights everything non-empty; must not be a demo wipe.
    expect(effect.demoFen, isNull);
  });

  test('castling shows its example when demos are allowed', () {
    final def = KeywordRegistry.resolve('castle')!;
    final effect = def.boardForContext(ch.Chess(), allowDemo: true);
    expect(effect.mode, KeywordBoardMode.demo);
    expect(effect.demoFen, def.example!.demoFen);
    expect(def.boardForContext(ch.Chess(), allowDemo: false).demoFen, isNull);
  });

  test('every keyword has its own legal example with marks on it', () {
    final fens = <String, String>{};
    for (final def in KeywordRegistry.all) {
      final ex = def.example;
      expect(ex, isNotNull, reason: def.id);
      expect(ex!.mode, KeywordBoardMode.demo, reason: def.id);
      final board = ch.Chess();
      expect(board.load(ex.demoFen!), isTrue, reason: def.id);
      expect(ex.demoCaption, isNotEmpty, reason: def.id);
      expect(
        ex.highlightSquares.isNotEmpty || ex.arrows.isNotEmpty,
        isTrue,
        reason: def.id,
      );
      final placement = ex.demoFen!.split(' ').first;
      expect(
        fens[placement],
        isNull,
        reason: '${def.id} reuses the ${fens[placement]} position',
      );
      fens[placement] = def.id;
    }
  });

  test('no keyword falls back to the Italian Game', () {
    for (final def in KeywordRegistry.all) {
      final fen = def.example!.demoFen!;
      // Bishop on c4 facing a knight on c6 with e4/e5 locked: the Italian.
      final b = ch.Chess()..load(fen);
      final italian =
          b.get('c4')?.type == ch.Chess.BISHOP &&
          b.get('c6')?.type == ch.Chess.KNIGHT &&
          b.get('e4')?.type == ch.Chess.PAWN &&
          b.get('e5')?.type == ch.Chess.PAWN;
      expect(italian, isFalse, reason: def.id);
    }
  });

  test('heavy highlights queens and rooks on start position', () {
    final def = KeywordRegistry.resolve('heavy')!;
    final effect = def.board(ch.Chess());
    expect(effect.mode, KeywordBoardMode.highlight);
    expect(
      effect.highlightSquares,
      containsAll(['a1', 'd1', 'h1', 'a8', 'd8', 'h8']),
    );
  });
}
