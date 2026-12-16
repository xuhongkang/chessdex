import 'package:chess/chess.dart' as ch;

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/lists.dart';
import 'package:chessdex/objectives/board_reads.dart';

/// Named middlegame pawn structures, read from the pawns alone. Each one
/// has a standard plan for the side that owns it and for the side facing
/// it.
enum PawnStructureKind {
  iqp,
  hanging,
  carlsbad,
  maroczy,
  chain;

  String get label => switch (this) {
    iqp => tr('Isolated queen\'s pawn'),
    hanging => tr('Hanging pawns'),
    carlsbad => tr('Carlsbad'),
    maroczy => tr('Maroczy bind'),
    chain => tr('Locked pawn chain'),
  };
}

/// A structure on the board. [mine]: the player owns it (the isolated or
/// hanging pawns, the minority attack, the bind); a locked chain belongs to
/// both sides.
class StructureRead {
  const StructureRead(
    this.kind, {
    required this.mine,
    required this.squares,
    required this.facts,
  });

  final PawnStructureKind kind;
  final bool mine;
  final Set<String> squares;
  final String facts;

  /// The pawn structure branch it arms.
  String get branch => switch (kind) {
    PawnStructureKind.iqp => mine ? 'iqp' : 'vsIqp',
    PawnStructureKind.hanging => mine ? 'hanging' : 'vsHanging',
    PawnStructureKind.carlsbad => mine ? 'minority' : 'vsMinority',
    PawnStructureKind.maroczy => mine ? 'maroczy' : 'vsMaroczy',
    PawnStructureKind.chain => 'chain',
  };
}

/// Branches of the pawn structure objective that need their structure on
/// the board.
const structureBranches = {
  'iqp',
  'vsIqp',
  'hanging',
  'vsHanging',
  'minority',
  'vsMinority',
  'maroczy',
  'vsMaroczy',
  'chain',
};

/// The named structure on the board, if any (most specific first).
StructureRead? readStructure(BoardReads r) {
  // Pawns as file + rank counted from their own side ("d4" is a pawn two
  // steps up the d-file for either color).
  Set<String> rel(bool mine) => {
    for (final p in r.piecesOf(ch.Chess.PAWN, mine: mine))
      '${p[0]}${r.relRank(p, mine: mine)}',
  };
  String abs(String relSq, bool mine) {
    final rank = int.parse(relSq[1]);
    return '${relSq[0]}${(mine ? r.white : !r.white) ? rank : 9 - rank}';
  }

  final mine = rel(true), theirs = rel(false);
  for (final kind in const [
    PawnStructureKind.chain,
    PawnStructureKind.carlsbad,
    PawnStructureKind.maroczy,
    PawnStructureKind.hanging,
    PawnStructureKind.iqp,
  ]) {
    for (final owner in const [true, false]) {
      final a = owner ? mine : theirs;
      final b = owner ? theirs : mine;
      final hit = _match(kind, a, b);
      if (hit == null) continue;
      final squares = {
        for (final s in hit.$1) abs(s, owner),
        for (final s in hit.$2) abs(s, !owner),
      };
      final args = {'structure': kind.label, 'squares': listJoin(squares)};
      return StructureRead(
        kind,
        mine: kind == PawnStructureKind.chain || owner,
        squares: squares,
        facts: kind == PawnStructureKind.chain
            ? tr('{structure}: {squares}', args)
            : owner
            ? tr('{structure} (Yours): {squares}', args)
            : tr('{structure} (Theirs): {squares}', args),
      );
    }
  }
  return null;
}

/// The owner's ([a]) and the other side's ([b]) pawns that make up [kind],
/// in their own coordinates; null when it isn't on the board.
(List<String>, List<String>)? _match(
  PawnStructureKind kind,
  Set<String> a,
  Set<String> b,
) {
  bool on(Set<String> side, String file) => side.any((p) => p[0] == file);
  String? at(Set<String> side, String file) =>
      side.where((p) => p[0] == file).firstOrNull;
  switch (kind) {
    case PawnStructureKind.iqp:
      final d = at(a, 'd');
      if (d == null || on(a, 'c') || on(a, 'e') || on(b, 'd')) return null;
      final rank = int.parse(d[1]);
      if (rank < 3 || rank > 5) return null;
      return ([d], const []);
    case PawnStructureKind.hanging:
      if (!a.contains('c4') || !a.contains('d4')) return null;
      if (on(a, 'b') || on(a, 'e') || on(b, 'c') || on(b, 'd')) return null;
      return (['c4', 'd4'], const []);
    case PawnStructureKind.carlsbad:
      // The owner plays the minority attack: d4 and an e-pawn against d5
      // and a c-pawn, with the c-file half open for the owner.
      if (!a.contains('d4') || on(a, 'c') || !on(a, 'e') || !on(a, 'b')) {
        return null;
      }
      final c = at(b, 'c');
      if (!b.contains('d4') || c == null || on(b, 'e')) return null;
      return (['d4', at(a, 'b')!], ['d4', c]);
    case PawnStructureKind.maroczy:
      if (!a.contains('c4') || !a.contains('e4') || on(a, 'd')) return null;
      final d = at(b, 'd');
      if (on(b, 'c') || d == null || int.parse(d[1]) > 3) return null;
      return (['c4', 'e4'], [d]);
    case PawnStructureKind.chain:
      // French-style (d4-e5 against d5-e6) or King's Indian-style (d5-e4
      // against d6-e5).
      if (a.contains('d4') &&
          a.contains('e5') &&
          b.contains('d4') &&
          b.contains('e3')) {
        return (['d4', 'e5'], ['d4', 'e3']);
      }
      if (a.contains('d5') &&
          a.contains('e4') &&
          b.contains('d3') &&
          b.contains('e4')) {
        return (['d5', 'e4'], ['d3', 'e4']);
      }
      return null;
  }
}
