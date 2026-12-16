import 'package:chess/chess.dart' as ch;

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/objectives/board_reads.dart';

/// What a move allows the other side, read before it is played: their
/// checks, their captures, and the pieces it leaves to be won. It names
/// what to look at, never which move to play.
class SafetyCheck {
  const SafetyCheck({
    required this.san,
    required this.checks,
    required this.captures,
    required this.loose,
  });

  /// The move being checked.
  final String san;

  /// Their checking replies, in SAN.
  final List<String> checks;

  /// Their capturing replies, in SAN.
  final List<String> captures;

  /// Pieces of the mover's they would win by exchange ("knight on e5").
  final List<String> loose;

  bool get clear => checks.isEmpty && captures.isEmpty && loose.isEmpty;

  /// Reads [move] from the position [fen]. Null when it isn't legal there.
  static SafetyCheck? read(
    String fen,
    String from,
    String to, {
    String? promo,
  }) {
    final board = ch.Chess();
    if (!board.load(fen)) return null;
    final white = board.turn == ch.Color.WHITE;
    ch.Move? picked;
    for (final m in board.generate_moves()) {
      if (m.fromAlgebraic == from &&
          m.toAlgebraic == to &&
          (m.promotion == null || m.promotion!.name == (promo ?? 'q'))) {
        picked = m;
        break;
      }
    }
    if (picked == null) return null;
    final san = board.move_to_san(picked);
    board.move(picked);

    final checks = <String>[];
    final captures = <String>[];
    for (final m in board.generate_moves()) {
      final reply = board.move_to_san(m);
      if (reply.contains('+') || reply.contains('#')) {
        checks.add(reply);
      } else if (m.captured != null) {
        captures.add(reply);
      }
    }
    final reads = BoardReads(board, white: white);
    return SafetyCheck(
      san: san,
      checks: checks,
      captures: captures,
      loose: [
        for (final sq in reads.hanging(mine: true))
          tr('{piece} on {square}', {'piece': reads.nameAt(sq), 'square': sq}),
      ],
    );
  }
}

/// The player's answer to a [SafetyCheck].
enum SafetyAnswer {
  /// Play the move.
  play,

  /// Play it, and stop asking for the rest of the game.
  playAndStop,

  /// Don't play it; pick another move.
  back,
}
