import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/services.dart';

import 'package:chessdex/i18n/i18n.dart';

/// One Lichess puzzle (CC0, https://database.lichess.org/#puzzles).
/// [fen] is the position before the opponent's move [moves].first; the
/// solver answers with every other move after it.
class Puzzle {
  const Puzzle({
    required this.id,
    required this.fen,
    required this.moves,
    required this.rating,
    required this.themes,
  });

  final String id;
  final String fen;
  final List<String> moves;
  final int rating;
  final Set<String> themes;

  /// Solver's moves to find.
  int get length => moves.length ~/ 2;

  /// Whether the solver plays White.
  bool get solverWhite => fen.split(' ')[1] == 'b';

  String get url => 'https://lichess.org/training/$id';
}

/// A theme the app offers, with how it's named.
typedef PuzzleTheme = ({String id, String label, String blurb});

/// The Database section that explains [theme], where there is one.
String? databaseSectionFor(String theme) => switch (theme) {
  'fork' || 'pin' || 'skewer' || 'discoveredAttack' => 'grades',
  'endgame' || 'opening' || 'zugzwang' => 'keywords',
  _ => null,
};

List<PuzzleTheme> puzzleThemes() => [
  (id: 'mateIn1', label: tr('Mate in 1'), blurb: tr('Deliver checkmate now.')),
  (id: 'mateIn2', label: tr('Mate in 2'), blurb: tr('Checkmate in two moves.')),
  (
    id: 'mateIn3',
    label: tr('Mate in 3'),
    blurb: tr('Checkmate in three moves.'),
  ),
  (
    id: 'backRankMate',
    label: tr('Back rank mate'),
    blurb: tr('The king is trapped behind its own pawns.'),
  ),
  (id: 'fork', label: tr('Fork'), blurb: tr('One piece attacks two at once.')),
  (
    id: 'pin',
    label: tr('Pin'),
    blurb: tr('A pinned piece cannot get out of the way.'),
  ),
  (
    id: 'skewer',
    label: tr('Skewer'),
    blurb: tr('Attack a big piece; take the one behind it.'),
  ),
  (
    id: 'discoveredAttack',
    label: tr('Discovered attack'),
    blurb: tr('Move one piece to unmask another.'),
  ),
  (
    id: 'hangingPiece',
    label: tr('Hanging piece'),
    blurb: tr('Something is undefended. Take it.'),
  ),
  (
    id: 'trappedPiece',
    label: tr('Trapped piece'),
    blurb: tr('A piece with nowhere to go.'),
  ),
  (
    id: 'sacrifice',
    label: tr('Sacrifice'),
    blurb: tr('Give material to get more back.'),
  ),
  (
    id: 'deflection',
    label: tr('Deflection'),
    blurb: tr('Pull a defender away from its job.'),
  ),
  (
    id: 'attraction',
    label: tr('Attraction'),
    blurb: tr('Lure a piece onto a bad square.'),
  ),
  (
    id: 'promotion',
    label: tr('Promotion'),
    blurb: tr('Get a pawn to the last rank.'),
  ),
  (
    id: 'defensiveMove',
    label: tr('Defense'),
    blurb: tr('Find the move that holds.'),
  ),
  (
    id: 'quietMove',
    label: tr('Quiet move'),
    blurb: tr('No check, no capture, still winning.'),
  ),
  (
    id: 'endgame',
    label: tr('Endgame'),
    blurb: tr('Few pieces left; every move counts.'),
  ),
  (
    id: 'rookEndgame',
    label: tr('Rook endgame'),
    blurb: tr('The most common endgame there is.'),
  ),
  (
    id: 'pawnEndgame',
    label: tr('Pawn endgame'),
    blurb: tr('Kings and pawns: count carefully.'),
  ),
  (id: 'opening', label: tr('Opening'), blurb: tr('Punish early mistakes.')),
];

/// The bundled puzzles, sorted by rating.
class PuzzleBank {
  PuzzleBank(List<Puzzle> puzzles)
    : puzzles = List.unmodifiable(
        [...puzzles]..sort((a, b) => a.rating - b.rating),
      );

  static const asset = 'assets/puzzles/puzzles.csv';
  static Future<PuzzleBank>? _loaded;

  /// Loads the bundled set once.
  static Future<PuzzleBank> load() => _loaded ??= rootBundle
      .loadString(asset)
      .then((text) => PuzzleBank(parse(text)));

  /// Rows of `id,fen,moves,rating,themes` after a header.
  static List<Puzzle> parse(String csv) => [
    for (final line in csv.split('\n').skip(1))
      if (line.trim().isNotEmpty) ?_row(line),
  ];

  static Puzzle? _row(String line) {
    final f = line.split(',');
    if (f.length < 5) return null;
    final rating = int.tryParse(f[3]);
    if (rating == null) return null;
    return Puzzle(
      id: f[0],
      fen: f[1],
      moves: f[2].split(' '),
      rating: rating,
      themes: f[4].split(' ').where((t) => t.isNotEmpty).toSet(),
    );
  }

  final List<Puzzle> puzzles;

  int count(String theme) =>
      puzzles.where((p) => p.themes.contains(theme)).length;

  /// A puzzle near [rating], unseen if possible, of [theme] when given.
  /// The window widens until something fits.
  Puzzle? next({
    required int rating,
    String? theme,
    Set<String> seen = const {},
    math.Random? rng,
  }) {
    final r = rng ?? math.Random();
    final pool = theme == null
        ? puzzles
        : puzzles.where((p) => p.themes.contains(theme)).toList();
    if (pool.isEmpty) return null;
    for (final window in const [75, 150, 300, 600]) {
      final near = [
        for (final p in pool)
          if ((p.rating - rating).abs() <= window && !seen.contains(p.id)) p,
      ];
      if (near.length >= 3 || (window == 600 && near.isNotEmpty)) {
        return near[r.nextInt(near.length)];
      }
    }
    final fresh = pool.where((p) => !seen.contains(p.id)).toList();
    final from = fresh.isEmpty ? pool : fresh;
    from.sort((a, b) => (a.rating - rating).abs() - (b.rating - rating).abs());
    return from[r.nextInt(math.min(10, from.length))];
  }
}

/// What a move did to the puzzle.
enum PuzzleStep { correct, solved, wrong, illegal }

/// Solving one puzzle: the position, what's been played, what's next.
class PuzzleRun {
  PuzzleRun(this.puzzle) : _board = ch.Chess.fromFEN(puzzle.fen);

  final Puzzle puzzle;
  final ch.Chess _board;

  /// Moves played so far, setup move included once [setUp] has run.
  final List<String> played = [];

  bool failed = false;
  bool _mated = false;

  String get fen => _board.fen;
  bool get started => played.isNotEmpty;
  bool get done => _mated || played.length >= puzzle.moves.length;

  /// The solver's turn (after the setup move or a reply).
  bool get solverToMove => started && !done && played.length.isOdd;

  String? get expected => done ? null : puzzle.moves[played.length];
  String? get lastMove => played.isEmpty ? null : played.last;
  bool get inCheck => _board.in_check;

  /// Plays the opponent's move that sets the puzzle.
  void setUp() {
    if (!started) _apply(puzzle.moves.first);
  }

  /// The opponent's reply after a correct move.
  String? reply() {
    if (done || played.length.isOdd) return null;
    final m = puzzle.moves[played.length];
    _apply(m);
    return m;
  }

  /// Legal destinations from [square] for the side to move.
  Set<String> targets(String square) => {
    for (final m in _board.generate_moves({'square': square})) m.toAlgebraic,
  };

  bool ownPiece(String square) {
    final p = _board.get(square);
    return p != null && p.color == _board.turn;
  }

  /// Whether a pawn from [from] to [to] promotes.
  bool promotes(String from, String to) {
    final p = _board.get(from);
    return p != null &&
        p.type == ch.PieceType.PAWN &&
        (to[1] == '8' || to[1] == '1');
  }

  /// The solver tries [uci]. Any mate counts, as on Lichess; a wrong move
  /// is taken back and marks the puzzle failed.
  PuzzleStep play(String uci) {
    if (!solverToMove) return PuzzleStep.illegal;
    final want = expected!;
    if (!_legal(uci)) return PuzzleStep.illegal;
    if (uci == want || _mates(uci)) {
      _apply(uci);
      _mated = _board.in_checkmate;
      return done ? PuzzleStep.solved : PuzzleStep.correct;
    }
    failed = true;
    return PuzzleStep.wrong;
  }

  /// Plays the expected move for the solver (hint or solution).
  String? playExpected() {
    if (!solverToMove) return null;
    final m = expected!;
    _apply(m);
    return m;
  }

  bool _legal(String uci) => _board.generate_moves().any((m) => _uci(m) == uci);

  bool _mates(String uci) {
    final probe = ch.Chess.fromFEN(_board.fen);
    final move = probe.generate_moves().where((m) => _uci(m) == uci).first;
    probe.make_move(move);
    return probe.in_checkmate;
  }

  void _apply(String uci) {
    final move = _board.generate_moves().firstWhere((m) => _uci(m) == uci);
    _board.make_move(move);
    played.add(uci);
  }

  static String _uci(ch.Move m) =>
      '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}';
}
