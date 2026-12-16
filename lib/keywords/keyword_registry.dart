// i18n: content

import 'package:chess/chess.dart' as ch;

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/board_lines.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/objectives/position_heuristics.dart';

/// Canonical keyword catalog (Hearthstone-style inline terms).
///
/// ## Problem
/// Chess jargon is dense. Handholding tutorials break flow; plain text
/// teaches nothing in context.
///
/// ## Solution
/// Any UI string can embed registry terms. Hover → gloss card + optional
/// board effect. Leave → clear. Definitions live here so tasks, phase
/// blurbs, and objectives share one vocabulary.
///
/// See `lib/keywords/README.md`.
abstract final class KeywordRegistry {
  /// Whose plans the arrows show. Null: the side to move.
  static ch.Color? perspective;

  static final List<KeywordDefinition> all = [
    KeywordDefinition(
      id: 'attack',
      gloss: 'Push toward the enemy king or a weak sector.',
      aliases: ['offensive', 'aggression'],
      board: (c) => _highlightPieces(c, {
        ch.Chess.QUEEN,
        ch.Chess.ROOK,
      }, arrows: aimedAtKing(c, _me(c), color: ArrowTone.plan)),
    ),
    KeywordDefinition(
      id: 'defend',
      gloss: 'Cover weaknesses and blunt the opponent’s threats.',
      aliases: ['defensive', 'defense'],
      board: (c) => _highlightPieces(c, {
        ch.Chess.KING,
      }, arrows: aimedAtKing(c, _them(c))),
    ),
    KeywordDefinition(
      id: 'strategic',
      gloss: 'Improve pieces and structure for a lasting edge.',
      aliases: ['strategy', 'positional'],
    ),
    KeywordDefinition(
      id: 'open',
      gloss: 'Few locked pawns — bishops and rooks thrive.',
      aliases: ['open-game'],
      board: (c) => _highlightOpenFiles(c),
    ),
    KeywordDefinition(
      id: 'closed',
      gloss: 'Locked center — knights often outshine bishops.',
      board: (c) => _highlightPieces(c, {ch.Chess.KNIGHT}),
    ),
    KeywordDefinition(
      id: 'semi-open',
      gloss: 'One side has an open file — half-open structures.',
      aliases: ['semiopen'],
      board: (c) => _highlightOpenFiles(c),
    ),
    KeywordDefinition(
      id: 'bishop',
      gloss: 'Long-range piece; “good” if not hemmed by your pawns.',
      aliases: ['bishops'],
      board: (c) => _highlightPieces(c, {ch.Chess.BISHOP}),
    ),
    KeywordDefinition(
      id: 'knight',
      gloss: 'Short-range jumper; loves outposts in closed games.',
      aliases: ['knights'],
      board: (c) => _highlightPieces(c, {ch.Chess.KNIGHT}),
    ),
    KeywordDefinition(
      id: 'rook',
      gloss: 'Heavy piece — wants open files and a clear back rank.',
      aliases: ['rooks'],
      board: (c) => _highlightPieces(c, {ch.Chess.ROOK}),
    ),
    KeywordDefinition(
      id: 'queen',
      gloss: 'Most mobile heavy piece — combine with open lines.',
      aliases: ['queens'],
      board: (c) => _highlightPieces(c, {ch.Chess.QUEEN}),
    ),
    KeywordDefinition(
      id: 'heavy',
      gloss: 'Queens and rooks — the long-range artillery.',
      aliases: ['heavies'],
      board: (c) => _highlightPieces(c, {ch.Chess.QUEEN, ch.Chess.ROOK}),
    ),
    KeywordDefinition(
      id: 'minor',
      gloss: 'Knights and bishops — the short-range supporting cast.',
      aliases: ['minors'],
      board: (c) => _highlightPieces(c, {ch.Chess.KNIGHT, ch.Chess.BISHOP}),
    ),
    KeywordDefinition(
      id: 'piece',
      gloss: 'Any unit except the king. Pawns count too.',
      aliases: ['pieces'],
      board: (c) => _highlightPieces(c, {
        ch.Chess.PAWN,
        ch.Chess.KNIGHT,
        ch.Chess.BISHOP,
        ch.Chess.ROOK,
        ch.Chess.QUEEN,
      }),
    ),
    KeywordDefinition(
      id: 'pawn',
      gloss: 'Structure shapes every plan — breaks, chains, storms.',
      aliases: ['pawns'],
      board: (c) => _highlightPieces(c, {ch.Chess.PAWN}),
    ),
    KeywordDefinition(
      id: 'king',
      gloss: 'Keep safe until the endgame, then activate.',
      aliases: ['kings'],
      board: (c) => _highlightPieces(c, {ch.Chess.KING}),
    ),
    KeywordDefinition(
      id: 'castle',
      gloss: 'Tuck the king and connect a rook in one move.',
      aliases: ['castling', 'castled'],
    ),
    KeywordDefinition(
      id: 'safety',
      gloss: 'How exposed your king is to checks and mating nets.',
      aliases: ['king-safety'],
      board: (c) => _highlightPieces(c, {
        ch.Chess.KING,
      }, arrows: aimedAtKing(c, _them(c))),
    ),
    KeywordDefinition(
      id: 'center',
      gloss: 'The d4/d5/e4/e5 complex — usually worth contesting.',
      aliases: ['central'],
      board: (c) => KeywordBoardEffect(
        mode: KeywordBoardMode.highlight,
        highlightSquares: const {'d4', 'd5', 'e4', 'e5'},
        arrows: routesTo(
          c,
          const ['d4', 'd5', 'e4', 'e5'],
          _me(c),
          types: {ch.Chess.KNIGHT, ch.Chess.BISHOP, ch.Chess.PAWN},
          color: ArrowTone.plan,
        ),
      ),
    ),
    KeywordDefinition(
      id: 'outpost',
      gloss: 'A square enemy pawns can’t kick, guarded by yours (Nimzowitsch).',
      aliases: ['outposts'],
      board: (c) {
        final h = analyzePosition(c);
        final me = _me(c);
        final mine = h.outpostsFor(me == ch.Color.WHITE);
        return KeywordBoardEffect(
          mode: KeywordBoardMode.highlight,
          highlightSquares: {...h.whiteOutposts, ...h.blackOutposts},
          arrows: routesTo(c, mine, me, types: {ch.Chess.KNIGHT}),
        );
      },
    ),
    KeywordDefinition(
      id: 'file',
      gloss: 'A vertical (a–h). Open files are rook highways.',
      aliases: ['files'],
      board: (c) => _highlightOpenFiles(c),
    ),
    KeywordDefinition(
      id: 'rank',
      gloss: 'A horizontal (1–8). Nimzowitsch: the 7th rank is often decisive.',
      aliases: ['ranks'],
      board: (_) => const KeywordBoardEffect(
        mode: KeywordBoardMode.highlight,
        highlightSquares: {'a7', 'b7', 'c7', 'd7', 'e7', 'f7', 'g7', 'h7'},
      ),
    ),
    KeywordDefinition(
      id: 'develop',
      gloss: 'Get pieces off the back rank into useful squares.',
      aliases: ['development', 'developing'],
      // Distinct from "minor": lights up the N/B/R still at home.
      board: (c) => KeywordBoardEffect(
        mode: KeywordBoardMode.highlight,
        highlightSquares: _undevelopedHomePieces(c),
      ),
    ),
    KeywordDefinition(
      id: 'trade',
      gloss: 'Exchange pieces — often good when clearly ahead.',
      aliases: ['trades', 'trading', 'exchange', 'exchanges'],
    ),
    KeywordDefinition(
      id: 'liquidate',
      gloss:
          'When ahead, trade pieces (not pawns) into a simple ending your '
          'extra material wins.',
      aliases: ['liquidating', 'liquidation', 'simplify', 'simplifying'],
    ),
    KeywordDefinition(
      id: 'material',
      gloss: 'Raw piece value (pawn 1, knight 3, bishop 3, rook 5, queen 9).',
      aliases: ['points'],
    ),
    KeywordDefinition(
      id: 'gambit',
      gloss: 'Offer material for time, attack, or structure.',
      aliases: ['gambits'],
    ),
    KeywordDefinition(
      id: 'trap',
      gloss: 'A known line that punishes the unwary.',
      aliases: ['traps', 'trappy'],
    ),
    KeywordDefinition(
      id: 'storm',
      gloss: 'Advance pawns toward a castled king.',
      aliases: ['pawn-storm'],
      board: (c) => _highlightPieces(c, {ch.Chess.PAWN}),
    ),
    KeywordDefinition(
      id: 'maneuver',
      gloss: 'Reposition pieces toward the wing you chose to fight on.',
      aliases: ['maneuvering'],
    ),
    KeywordDefinition(
      id: 'advantage',
      gloss: 'A lasting edge in material or position.',
      aliases: ['ahead'],
    ),
    KeywordDefinition(
      id: 'weak',
      gloss: 'A soft spot: weak pawn, weak square (Steinitz), or loose piece.',
      aliases: ['weakness', 'weaknesses'],
      board: (c) {
        final h = analyzePosition(c);
        return KeywordBoardEffect(
          mode: KeywordBoardMode.highlight,
          highlightSquares: h.weakPawnSquares.toSet(),
          arrows: [
            ...attackArrows(c, h.weakPawnSquares, ch.Color.WHITE, limit: 2),
            ...attackArrows(c, h.weakPawnSquares, ch.Color.BLACK, limit: 2),
          ],
        );
      },
    ),
    KeywordDefinition(
      id: 'opening',
      gloss: 'Develop, fight for the center, get the king safe.',
    ),
    KeywordDefinition(
      id: 'middlegame',
      gloss: 'Plans, tactics, and imbalances after development.',
    ),
    KeywordDefinition(
      id: 'endgame',
      gloss: 'Few pieces left — king activity and passers matter.',
      board: (c) => _highlightPieces(c, {ch.Chess.KING, ch.Chess.PAWN}),
    ),
    KeywordDefinition(
      id: 'tempo',
      gloss: 'A turn of time — forcing moves can gain tempi.',
      aliases: ['tempi'],
    ),
    KeywordDefinition(
      id: 'counterplay',
      gloss: 'Active chances for the side that stands worse.',
    ),
    KeywordDefinition(
      id: 'island',
      gloss: 'Capablanca: a group of your pawns with none of yours beside it.',
      aliases: ['islands', 'pawn-island', 'pawn-islands'],
      board: (c) => _highlightPieces(c, {ch.Chess.PAWN}),
    ),
    KeywordDefinition(
      id: 'zugzwang',
      gloss: 'Any move worsens the position, yet a move must be made.',
    ),
    KeywordDefinition(
      id: 'opposition',
      gloss:
          'Kings facing with one square between: the side not to move '
          'holds it.',
      board: (c) => _highlightPieces(c, {ch.Chess.KING}),
    ),
    KeywordDefinition(
      id: 'initiative',
      gloss: 'The side making threats that the other must answer.',
    ),
    KeywordDefinition(
      id: 'space',
      gloss: 'How much room your pieces have to maneuver.',
    ),
    KeywordDefinition(
      id: 'structure',
      gloss:
          'The pawn skeleton that dictates plans. Philidor: the soul of chess.',
      aliases: ['pawn-structure'],
      board: (c) => _highlightPieces(c, {ch.Chess.PAWN}),
    ),
    KeywordDefinition(
      id: 'connected',
      gloss: 'Rooks that protect each other on a clear rank/file.',
      aliases: ['connect', 'connecting'],
      board: (c) => _highlightPieces(c, {ch.Chess.ROOK}),
    ),
    KeywordDefinition(
      id: 'passed',
      gloss: 'No enemy pawn blocks or flanks its path. Nimzowitsch: push it.',
      aliases: ['passer', 'passers'],
      board: (c) {
        final h = analyzePosition(c);
        final passers = {...h.whitePassedPawns, ...h.blackPassedPawns};
        return KeywordBoardEffect(
          mode: KeywordBoardMode.highlight,
          highlightSquares: passers,
          arrows: passerRuns(c, passers),
        );
      },
    ),
  ];

  static final Map<String, KeywordDefinition> _byToken = () {
    final map = <String, KeywordDefinition>{};
    for (final d in all) {
      map[d.id] = d;
      for (final a in d.aliases) {
        map[a] = d;
      }
    }
    return map;
  }();

  static KeywordDefinition? resolve(String raw) {
    final key = raw.toLowerCase().replaceAll(RegExp(r'[^a-z\-]'), '');
    if (key.isEmpty) return null;
    final exact = _byToken[key];
    if (exact != null) return exact;
    // Soft stem: prefer the *longest* token ("development" → develop, not "de").
    KeywordDefinition? best;
    var bestLen = -1;
    for (final e in _byToken.entries) {
      if (key.startsWith(e.key) &&
          key.length <= e.key.length + 3 &&
          e.key.length > bestLen) {
        bestLen = e.key.length;
        best = e.value;
      }
    }
    return best;
  }

  /// Keywords in [text], in order, without overlaps. English matches whole
  /// words (with soft stems); other languages match each keyword's
  /// translated name anywhere, since Chinese has no spaces.
  static List<KeywordMatch> find(String text) {
    final out = <KeywordMatch>[];
    if (I18n.instance.language == AppLanguage.en) {
      for (final m in RegExp(r'[A-Za-z][A-Za-z\-]*').allMatches(text)) {
        final def = resolve(m.group(0)!);
        if (def != null) out.add(KeywordMatch(m.start, m.end, def));
      }
      return out;
    }
    final inflected = !I18n.instance.language.isChinese;
    final names = [for (final d in all) (d.name.toLowerCase(), d)]
      ..sort((a, b) => b.$1.length.compareTo(a.$1.length));
    final taken = List<bool>.filled(text.length, false);
    for (final (name, def) in names) {
      if (name.length < 2) continue;
      for (final m in _namePattern(name, inflected).allMatches(text)) {
        if (taken.sublist(m.start, m.end).contains(true)) continue;
        taken.fillRange(m.start, m.end, true);
        out.add(KeywordMatch(m.start, m.end, def));
      }
    }
    return out..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Matches a translated keyword name in running text. French, Spanish and
  /// Russian inflect (вилка, вилку; pion passé, pions passés; peón pasado,
  /// peones pasados), so each word drops its ending and may take a short one
  /// back, starting on a word boundary.
  static RegExp _namePattern(String name, bool inflected) =>
      _patterns['${I18n.instance.language.code} $name'] ??= _buildPattern(
        name,
        inflected,
      );

  static final _patterns = <String, RegExp>{};

  static RegExp _buildPattern(String name, bool inflected) {
    if (!inflected) return RegExp(RegExp.escape(name), caseSensitive: false);
    final language = I18n.instance.language;
    final ending = RegExp(switch (language) {
      AppLanguage.ru => r'[аеёиоуыэюяйь]{1,2}$',
      AppLanguage.es => r'(as|os|es|a|o)$',
      _ => r'(ée|és|es|e|é|s|x)$',
    });
    final words = name.split(RegExp(r'\s+')).map((w) {
      // peón → peones: the accented ending is not a trailing letter pile.
      if (language == AppLanguage.es && w.endsWith('ón') && w.length > 3) {
        return '${RegExp.escape(w.substring(0, w.length - 2))}(?:ón|ones)';
      }
      final stem = w.length > 4 ? w.replaceFirst(ending, '') : w;
      return '${RegExp.escape(stem)}\\p{L}{0,3}';
    });
    return RegExp(
      '(?<!\\p{L})${words.join(r'\s+')}(?!\\p{L})',
      caseSensitive: false,
      unicode: true,
    );
  }

  /// Highlight-only union of every keyword in [text] (no demos / wipes).
  static KeywordBoardEffect highlightOnlyFromText(String text, ch.Chess live) {
    final squares = <String>{};
    final arrows = <BoardArrow>{};
    for (final m in find(text)) {
      final def = m.def;
      final effect = def.boardForContext(live, allowDemo: false);
      if (effect.mode == KeywordBoardMode.highlight) {
        squares.addAll(effect.highlightSquares);
        arrows.addAll(effect.arrows);
      }
    }
    if (squares.isEmpty && arrows.isEmpty) return KeywordBoardEffect.none;
    return KeywordBoardEffect(
      mode: KeywordBoardMode.highlight,
      highlightSquares: squares,
      arrows: arrows.take(6).toList(),
    );
  }
}

ch.Color _me(ch.Chess c) => KeywordRegistry.perspective ?? c.turn;

ch.Color _them(ch.Chess c) =>
    _me(c) == ch.Color.WHITE ? ch.Color.BLACK : ch.Color.WHITE;

KeywordBoardEffect _highlightPieces(
  ch.Chess chess,
  Set types, {
  List<BoardArrow> arrows = const [],
}) {
  final squares = <String>{};
  for (final f in 'abcdefgh'.split('')) {
    for (var r = 1; r <= 8; r++) {
      final sq = '$f$r';
      final p = chess.get(sq);
      if (p != null && types.contains(p.type)) squares.add(sq);
    }
  }
  return KeywordBoardEffect(
    mode: KeywordBoardMode.highlight,
    highlightSquares: squares,
    arrows: arrows,
  );
}

/// Knights / bishops / rooks still sitting on their side's back rank.
Set<String> _undevelopedHomePieces(ch.Chess chess) {
  final types = {ch.Chess.KNIGHT, ch.Chess.BISHOP, ch.Chess.ROOK};
  final squares = <String>{};
  for (final f in 'abcdefgh'.split('')) {
    for (final r in [1, 8]) {
      final sq = '$f$r';
      final p = chess.get(sq);
      if (p == null || !types.contains(p.type)) continue;
      final homeRank = p.color == ch.Color.WHITE ? 1 : 8;
      if (r == homeRank) squares.add(sq);
    }
  }
  return squares;
}

KeywordBoardEffect _highlightOpenFiles(ch.Chess chess) {
  final h = analyzePosition(chess);
  final squares = <String>{};
  for (final file in h.openFiles) {
    for (var r = 1; r <= 8; r++) {
      squares.add('$file$r');
    }
  }
  return KeywordBoardEffect(
    mode: KeywordBoardMode.highlight,
    highlightSquares: squares,
    arrows: fileRuns(chess, h.openFiles),
  );
}

/// One keyword found in running text: `text.substring(start, end)`.
class KeywordMatch {
  const KeywordMatch(this.start, this.end, this.def);
  final int start;
  final int end;
  final KeywordDefinition def;
}
