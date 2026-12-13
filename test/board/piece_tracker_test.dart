import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/board/piece_tracker.dart';

TrackedPiece _at(PieceTracker t, String sq) =>
    t.pieces.firstWhere((p) => p.square == sq);

void main() {
  test('a quiet move keeps the piece identity and records the slide', () {
    final chess = ch.Chess();
    final tracker = PieceTracker()..sync(boardPlacement(chess));
    final pawnId = _at(tracker, 'e2').id;

    chess.move({'from': 'e2', 'to': 'e4'});
    final diff = tracker.sync(boardPlacement(chess), hintUci: 'e2e4');

    expect(diff.moved, isTrue);
    expect(diff.captured, isEmpty);
    expect(_at(tracker, 'e4').id, pawnId);
    expect(_at(tracker, 'e4').from, 'e2');
    expect(tracker.pieces.where((p) => p.from != null), hasLength(1));
  });

  test('a capture reports the taken piece', () {
    final chess = ch.Chess();
    for (final m in ['e4', 'd5']) {
      chess.move(m);
    }
    final tracker = PieceTracker()..sync(boardPlacement(chess));
    final attacker = _at(tracker, 'e4').id;

    chess.move('exd5');
    final diff = tracker.sync(boardPlacement(chess), hintUci: 'e4d5');

    expect(diff.captured, [(square: 'd5', key: 'bP')]);
    expect(_at(tracker, 'd5').id, attacker);
  });

  test('castling slides both king and rook', () {
    final chess = ch.Chess();
    for (final m in ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']) {
      chess.move(m);
    }
    final tracker = PieceTracker()..sync(boardPlacement(chess));
    final rook = _at(tracker, 'h1').id;

    chess.move('O-O');
    tracker.sync(boardPlacement(chess), hintUci: 'e1g1');

    expect(_at(tracker, 'g1').from, 'e1');
    expect(_at(tracker, 'f1').from, 'h1');
    expect(_at(tracker, 'f1').id, rook);
  });

  test('promotion keeps identity and flags the square', () {
    final chess = ch.Chess()..load('8/4P3/8/8/8/8/k7/4K3 w - - 0 1');
    final tracker = PieceTracker()..sync(boardPlacement(chess));
    final pawn = _at(tracker, 'e7').id;

    chess.move({'from': 'e7', 'to': 'e8', 'promotion': 'q'});
    final diff = tracker.sync(boardPlacement(chess), hintUci: 'e7e8q');

    expect(diff.promotedAt, 'e8');
    expect(_at(tracker, 'e8').id, pawn);
    expect(_at(tracker, 'e8').key, 'wQ');
  });

  test('animate: false resets without slides', () {
    final chess = ch.Chess();
    final tracker = PieceTracker()..sync(boardPlacement(chess));
    chess.move('e4');
    final diff = tracker.sync(boardPlacement(chess), animate: false);
    expect(diff.moved, isFalse);
    expect(tracker.pieces.every((p) => p.from == null), isTrue);
  });
}
