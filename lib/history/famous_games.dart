// i18n: content

import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';

/// Broad eras for browsing [famousGames].
enum FamousEra {
  romantic('Romantic', 'Before 1900'),
  classical('Classical', '1900–1969'),
  modern('Modern', '1970–2009'),
  today('Today', '2010 on');

  const FamousEra(this._label, this._span);
  final String _label;
  final String _span;
  String get label => tr(_label);
  String get span => tr(_span);

  static FamousEra of(int year) => year < 1900
      ? romantic
      : year < 1970
      ? classical
      : year < 2010
      ? modern
      : today;
}

/// A classic shipped with the app, with why it matters.
class FamousGame {
  const FamousGame({
    required this.id,
    required this._title,
    required this.white,
    required this.black,
    required this.year,
    required this.event,
    required this.result,
    required this._summary,
    required this._why,
    required this.moves,
  });

  final String id;
  final String _title;
  String get title => Notation.line(tr(_title));
  final String white;
  final String black;
  final int year;
  final String event;
  final String result;

  /// One line on what happens.
  final String _summary;
  String get summary => Notation.line(tr(_summary));

  /// Why people still show it to each other.
  final String _why;
  String get why => Notation.line(tr(_why));

  /// PGN movetext.
  final String moves;

  FamousEra get era => FamousEra.of(year);

  /// Parsed once, then cached: PGN parsing is the slow part.
  GameRecord get record => _records[id] ??= GameRecord.fromPgn(
    '[White "$white"]\n[Black "$black"]\n[Event "$event"]\n'
    '[Result "$result"]\n\n$moves $result',
    source: GameSource.famous,
    id: 'famous-$id',
    playedAt: DateTime(year),
  )!;

  /// The final position (cached).
  String get finalFen => _finals[id] ??= record.positions().last;
}

final _records = <String, GameRecord>{};
final _finals = <String, String>{};
Future<void>? _warming;

/// Every famous game is parsed and cached.
bool get famousGamesReady => _finals.length >= famousGames.length;

/// Parses the famous games a few at a time so a loader can animate.
Future<void> warmFamousGames() => _warming ??= () async {
  for (final (i, f) in famousGames.indexed) {
    f.finalFen;
    if (i % 3 == 2) await Future<void>.delayed(Duration.zero);
  }
}();

const famousGames = <FamousGame>[
  FamousGame(
    id: 'legal',
    title: "Légal's Mate",
    white: 'Kermur de Legal',
    black: 'Saint Brie',
    year: 1750,
    event: 'Paris',
    result: '1-0',
    summary: 'White gives up the queen on move five and mates two moves later.',
    why:
        'The oldest trap still played in parks today: the pin on the knight '
        'is fake, and greed for the queen is punished at once.',
    moves:
        '1. e4 e5 2. Nf3 d6 3. Bc4 Bg4 4. Nc3 g6 5. Nxe5 Bxd1 6. Bxf7+ Ke7 '
        '7. Nd5#',
  ),
  FamousGame(
    id: 'immortal',
    title: 'The Immortal Game',
    white: 'Adolf Anderssen',
    black: 'Lionel Kieseritzky',
    year: 1851,
    event: 'London',
    result: '1-0',
    summary:
        'White gives away a bishop, both rooks and the queen, then mates with '
        'the three minor pieces left.',
    why:
        'The showpiece of the Romantic era, when attack was everything. It '
        'shows how fast development and open lines beat material.',
    moves:
        '1. e4 e5 2. f4 exf4 3. Bc4 Qh4+ 4. Kf1 b5 5. Bxb5 Nf6 6. Nf3 Qh6 '
        '7. d3 Nh5 8. Nh4 Qg5 9. Nf5 c6 10. g4 Nf6 11. Rg1 cxb5 12. h4 Qg6 '
        '13. h5 Qg5 14. Qf3 Ng8 15. Bxf4 Qf6 16. Nc3 Bc5 17. Nd5 Qxb2 '
        '18. Bd6 Bxg1 19. e5 Qxa1+ 20. Ke2 Na6 21. Nxg7+ Kd8 22. Qf6+ Nxf6 '
        '23. Be7#',
  ),
  FamousGame(
    id: 'evergreen',
    title: 'The Evergreen Game',
    white: 'Adolf Anderssen',
    black: 'Jean Dufresne',
    year: 1852,
    event: 'Berlin',
    result: '1-0',
    summary:
        'An Evans Gambit that ends in a queen sacrifice and a bishop mate in '
        'the middle of the board.',
    why:
        'Named "evergreen" for a combination that never gets old. A lesson '
        'in opening lines toward a king stuck in the center.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. b4 Bxb4 5. c3 Ba5 6. d4 exd4 '
        '7. O-O d3 8. Qb3 Qf6 9. e5 Qg6 10. Re1 Nge7 11. Ba3 b5 12. Qxb5 Rb8 '
        '13. Qa4 Bb6 14. Nbd2 Bb7 15. Ne4 Qf5 16. Bxd3 Qh5 17. Nf6+ gxf6 '
        '18. exf6 Rg8 19. Rad1 Qxf3 20. Rxe7+ Nxe7 21. Qxd7+ Kxd7 22. Bf5+ '
        'Ke8 23. Bd7+ Kf8 24. Bxe7#',
  ),
  FamousGame(
    id: 'paulsen-morphy',
    title: 'Paulsen vs Morphy',
    white: 'Louis Paulsen',
    black: 'Paul Morphy',
    year: 1857,
    event: 'New York',
    result: '0-1',
    summary:
        'Morphy gives up his queen for a knight on f3, and his rooks and '
        'bishops pour in on the open king.',
    why:
        'Twenty-year-old Morphy at the first American Congress, showing '
        'that open lines can be worth more than a queen.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Nc3 Nf6 4. Bb5 Bc5 5. O-O O-O 6. Nxe5 Re8 '
        '7. Nxc6 dxc6 8. Bc4 b5 9. Be2 Nxe4 10. Nxe4 Rxe4 11. Bf3 Re6 12. '
        'c3 Qd3 13. b4 Bb6 14. a4 bxa4 15. Qxa4 Bd7 16. Ra2 Rae8 17. Qa6 '
        'Qxf3 18. gxf3 Rg6+ 19. Kh1 Bh3 20. Rd1 Bg2+ 21. Kg1 Bxf3+ 22. Kf1 '
        'Bg2+ 23. Kg1 Bh3+ 24. Kh1 Bxf2 25. Qf1 Bxf1 26. Rxf1 Re2 27. Ra1 '
        'Rh6 28. d4 Be3',
  ),
  FamousGame(
    id: 'opera',
    title: 'The Opera Game',
    white: 'Paul Morphy',
    black: 'Duke Karl & Count Isouard',
    year: 1858,
    event: 'Paris Opera',
    result: '1-0',
    summary:
        'Played in a box at the opera. Morphy develops every piece, opens '
        'the lines and mates with his last rook.',
    why:
        'The most taught game in chess: rapid development, pins, and a king '
        'left in the center, all in 17 moves.',
    moves:
        '1. e4 e5 2. Nf3 d6 3. d4 Bg4 4. dxe5 Bxf3 5. Qxf3 dxe5 6. Bc4 Nf6 '
        '7. Qb3 Qe7 8. Nc3 c6 9. Bg5 b5 10. Nxb5 cxb5 11. Bxb5+ Nbd7 '
        '12. O-O-O Rd8 13. Rxd7 Rxd7 14. Rd1 Qe6 15. Bxd7+ Nxd7 16. Qb8+ '
        'Nxb8 17. Rd8#',
  ),
  FamousGame(
    id: 'zukertort-blackburne',
    title: 'Zukertort\'s Immortal',
    white: 'Johannes Zukertort',
    black: 'Joseph Blackburne',
    year: 1883,
    event: 'London',
    result: '1-0',
    summary:
        'Zukertort offers his queen with Qb4, and the attack it unleashes '
        'breaks through to Black\'s king.',
    why:
        'A long combination that starts with a quiet queen move nobody can '
        'take. One of the great Victorian brilliancies.',
    moves:
        '1. c4 e6 2. e3 Nf6 3. Nf3 b6 4. Be2 Bb7 5. O-O d5 6. d4 Bd6 7. Nc3 '
        'O-O 8. b3 Nbd7 9. Bb2 Qe7 10. Nb5 Ne4 11. Nxd6 cxd6 12. Nd2 Ndf6 '
        '13. f3 Nxd2 14. Qxd2 dxc4 15. Bxc4 d5 16. Bd3 Rfc8 17. Rae1 Rc7 '
        '18. e4 Rac8 19. e5 Ne8 20. f4 g6 21. Re3 f5 22. exf6 Nxf6 23. f5 '
        'Ne4 24. Bxe4 dxe4 25. fxg6 Rc2 26. gxh7+ Kh8 27. d5+ e5 28. Qb4 '
        'R8c5 29. Rf8+ Kxh7 30. Qxe4+ Kg7 31. Bxe5+ Kxf8 32. Bg7+ Kg8 33. '
        'Qxe7',
  ),
  FamousGame(
    id: 'lasker-bauer',
    title: 'Lasker\'s Double Bishop Sacrifice',
    white: 'Emanuel Lasker',
    black: 'Johann Bauer',
    year: 1889,
    event: 'Amsterdam',
    result: '1-0',
    summary:
        'Lasker gives up both bishops on h7 and g7 to strip the black king, '
        'then picks up material with checks.',
    why:
        'The original double bishop sacrifice. The pattern still carries '
        'Lasker\'s name.',
    moves:
        '1. f4 d5 2. e3 Nf6 3. b3 e6 4. Bb2 Be7 5. Bd3 b6 6. Nf3 Bb7 7. Nc3 '
        'Nbd7 8. O-O O-O 9. Ne2 c5 10. Ng3 Qc7 11. Ne5 Nxe5 12. Bxe5 Qc6 '
        '13. Qe2 a6 14. Nh5 Nxh5 15. Bxh7+ Kxh7 16. Qxh5+ Kg8 17. Bxg7 Kxg7 '
        '18. Qg4+ Kh7 19. Rf3 e5 20. Rh3+ Qh6 21. Rxh6+ Kxh6 22. Qd7 Bf6 '
        '23. Qxb7 Kg7 24. Rf1 Rab8 25. Qd7 Rfd8 26. Qg4+ Kf8 27. fxe5 Bg7 '
        '28. e6 Rb7 29. Qg6 f6 30. Rxf6+ Bxf6 31. Qxf6+ Ke8 32. Qh8+ Ke7 '
        '33. Qg7+ Kxe6 34. Qxb7 Rd6 35. Qxa6 d4 36. exd4 cxd4 37. h4 d3 38. '
        'Qxd3',
  ),
  FamousGame(
    id: 'steinitz-bardeleben',
    title: 'Steinitz vs von Bardeleben',
    white: 'Wilhelm Steinitz',
    black: 'Curt von Bardeleben',
    year: 1895,
    event: 'Hastings',
    result: '1-0',
    summary:
        'Steinitz leaves a rook hanging and chases the king with checks. '
        'Von Bardeleben left the hall instead of resigning.',
    why:
        'The first world champion\'s most famous attack: a mating net that '
        'runs ten moves deep.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 Nf6 5. d4 exd4 6. cxd4 Bb4+ '
        '7. Nc3 d5 8. exd5 Nxd5 9. O-O Be6 10. Bg5 Be7 11. Bxd5 Bxd5 12. '
        'Nxd5 Qxd5 13. Bxe7 Nxe7 14. Re1 f6 15. Qe2 Qd7 16. Rac1 c6 17. d5 '
        'cxd5 18. Nd4 Kf7 19. Ne6 Rhc8 20. Qg4 g6 21. Ng5+ Ke8 22. Rxe7+ '
        'Kf8 23. Rf7+ Kg8 24. Rg7+ Kh8 25. Rxh7+',
  ),
  FamousGame(
    id: 'rotlewi-rubinstein',
    title: 'Rubinstein\'s Immortal',
    white: 'Georg Rotlewi',
    black: 'Akiba Rubinstein',
    year: 1907,
    event: 'Lodz',
    result: '0-1',
    summary:
        'Rubinstein\'s bishops rake both long diagonals, and a rook '
        'sacrifice on c3 sets off a chain of sacrifices.',
    why:
        'Two bishops aimed at one king, and every white piece in the wrong '
        'place to stop them.',
    moves:
        '1. d4 d5 2. Nf3 e6 3. e3 c5 4. c4 Nc6 5. Nc3 Nf6 6. dxc5 Bxc5 7. '
        'a3 a6 8. b4 Bd6 9. Bb2 O-O 10. Qd2 Qe7 11. Bd3 dxc4 12. Bxc4 b5 '
        '13. Bd3 Rd8 14. Qe2 Bb7 15. O-O Ne5 16. Nxe5 Bxe5 17. f4 Bc7 18. '
        'e4 Rac8 19. e5 Bb6+ 20. Kh1 Ng4 21. Be4 Qh4 22. g3 Rxc3 23. gxh4 '
        'Rd2 24. Qxd2 Bxe4+ 25. Qg2 Rh3',
  ),
  FamousGame(
    id: 'reti-tartakower',
    title: 'Réti vs Tartakower',
    white: 'Richard Réti',
    black: 'Savielly Tartakower',
    year: 1910,
    event: 'Vienna',
    result: '1-0',
    summary:
        'A queen sacrifice on d8 drags the king out, then a double check '
        'and mate on move eleven.',
    why:
        'One of the shortest games between masters that ends in mate, and '
        'the classic example of castling long into a double check.',
    moves:
        '1. e4 c6 2. d4 d5 3. Nc3 dxe4 4. Nxe4 Nf6 5. Qd3 e5 6. dxe5 Qa5+ '
        '7. Bd2 Qxe5 8. O-O-O Nxe4 9. Qd8+ Kxd8 10. Bg5+ Kc7 11. Bd8#',
  ),
  FamousGame(
    id: 'lasker-thomas',
    title: 'Lasker\'s King Hunt',
    white: 'Edward Lasker',
    black: 'George Thomas',
    year: 1912,
    event: 'London',
    result: '1-0',
    summary:
        'A queen sacrifice on h7 drags Black\'s king from g8 all the way to '
        'g1, where a king move delivers mate.',
    why:
        'The most famous king hunt ever: the black king walks the whole '
        'board and dies on White\'s first rank.',
    moves:
        '1. d4 e6 2. Nf3 f5 3. Nc3 Nf6 4. Bg5 Be7 5. Bxf6 Bxf6 6. e4 fxe4 '
        '7. Nxe4 b6 8. Ne5 O-O 9. Bd3 Bb7 10. Qh5 Qe7 11. Qxh7+ Kxh7 12. '
        'Nxf6+ Kh6 13. Neg4+ Kg5 14. h4+ Kf4 15. g3+ Kf3 16. Be2+ Kg2 17. '
        'Rh2+ Kg1 18. Kd2#',
  ),
  FamousGame(
    id: 'levitsky-marshall',
    title: 'The Gold Coins Game',
    white: 'Stepan Levitsky',
    black: 'Frank Marshall',
    year: 1912,
    event: 'Breslau',
    result: '0-1',
    summary:
        'Marshall puts his queen on g3, where three white pieces can take '
        'it, and every capture loses.',
    why:
        'Legend says the spectators showered the board with gold coins '
        'after the move.',
    moves:
        '1. e4 e6 2. d4 d5 3. Nc3 c5 4. Nf3 Nc6 5. exd5 exd5 6. Be2 Nf6 7. '
        'O-O Be7 8. Bg5 O-O 9. dxc5 Be6 10. Nd4 Bxc5 11. Nxe6 fxe6 12. Bg4 '
        'Qd6 13. Bh3 Rae8 14. Qd2 Bb4 15. Bxf6 Rxf6 16. Rad1 Qc5 17. Qe2 '
        'Bxc3 18. bxc3 Qxc3 19. Rxd5 Nd4 20. Qh5 Ref8 21. Re5 Rh6 22. Qg5 '
        'Rxh3 23. Rc5 Qg3',
  ),
  FamousGame(
    id: 'capablanca-marshall',
    title: 'The Marshall Attack',
    white: 'José Raúl Capablanca',
    black: 'Frank Marshall',
    year: 1918,
    event: 'New York',
    result: '1-0',
    summary:
        'Marshall springs a gambit he had saved for years. Capablanca takes '
        'the pawn, defends coolly and wins.',
    why:
        'The debut of the Marshall Attack, still a main line of the Ruy '
        'Lopez at the top level.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. '
        'Bb3 O-O 8. c3 d5 9. exd5 Nxd5 10. Nxe5 Nxe5 11. Rxe5 Nf6 12. Re1 '
        'Bd6 13. h3 Ng4 14. Qf3 Qh4 15. d4 Nxf2 16. Re2 Bg4 17. hxg4 Bh2+ '
        '18. Kf1 Bg3 19. Rxf2 Qh1+ 20. Ke2 Bxf2 21. Bd2 Bh4 22. Qh3 Rae8+ '
        '23. Kd3 Qf1+ 24. Kc2 Bf2 25. Qf3 Qg1 26. Bd5 c5 27. dxc5 Bxc5 28. '
        'b4 Bd6 29. a4 a5 30. axb5 axb4 31. Ra6 bxc3 32. Nxc3 Bb4 33. b6 '
        'Bxc3 34. Bxc3 h6 35. b7 Re3 36. Bxf7+',
  ),
  FamousGame(
    id: 'bogoljubow-alekhine',
    title: 'Alekhine\'s Pawn Run',
    white: 'Efim Bogoljubow',
    black: 'Alexander Alekhine',
    year: 1922,
    event: 'Hastings',
    result: '0-1',
    summary:
        'Alekhine gives up his queen to run a pawn to c1, promotes, and '
        'later queens again to finish the job.',
    why:
        'One of Alekhine\'s deepest combinations: he calculated a whole '
        'queenside avalanche in advance.',
    moves:
        '1. d4 f5 2. c4 Nf6 3. g3 e6 4. Bg2 Bb4+ 5. Bd2 Bxd2+ 6. Nxd2 Nc6 '
        '7. Ngf3 O-O 8. O-O d6 9. Qb3 Kh8 10. Qc3 e5 11. e3 a5 12. b3 Qe8 '
        '13. a3 Qh5 14. h4 Ng4 15. Ng5 Bd7 16. f3 Nf6 17. f4 e4 18. Rfd1 h6 '
        '19. Nh3 d5 20. Nf1 Ne7 21. a4 Nc6 22. Rd2 Nb4 23. Bh1 Qe8 24. Rg2 '
        'dxc4 25. bxc4 Bxa4 26. Nf2 Bd7 27. Nd2 b5 28. Nd1 Nd3 29. Rxa5 b4 '
        '30. Rxa8 bxc3 31. Rxe8 c2 32. Rxf8+ Kh7 33. Nf2 c1=Q+ 34. Nf1 Ne1 '
        '35. Rh2 Qxc4 36. Rb8 Bb5 37. Rxb5 Qxb5 38. g4 Nf3+ 39. Bxf3 exf3 '
        '40. gxf5 Qe2 41. d5 Kg8 42. h5 Kh7 43. e4 Nxe4 44. Nxe4 Qxe4 45. '
        'd6 cxd6 46. f6 gxf6 47. Rd2 Qe2 48. Rxe2 fxe2 49. Kf2 exf1=Q+ 50. '
        'Kxf1 Kg7 51. Kf2 Kf7 52. Ke3 Ke6 53. Ke4 d5+',
  ),
  FamousGame(
    id: 'saemisch-nimzowitsch',
    title: 'The Immortal Zugzwang',
    white: 'Friedrich Sämisch',
    black: 'Aron Nimzowitsch',
    year: 1923,
    event: 'Copenhagen',
    result: '0-1',
    summary:
        'With pieces still on the board, every White move loses something, '
        'so White resigns.',
    why:
        'The textbook case of zugzwang in the middlegame: a total squeeze '
        'instead of an attack.',
    moves:
        '1. d4 Nf6 2. c4 e6 3. Nf3 b6 4. g3 Bb7 5. Bg2 Be7 6. Nc3 O-O 7. '
        'O-O d5 8. Ne5 c6 9. cxd5 cxd5 10. Bf4 a6 11. Rc1 b5 12. Qb3 Nc6 '
        '13. Nxc6 Bxc6 14. h3 Qd7 15. Kh2 Nh5 16. Bd2 f5 17. Qd1 b4 18. Nb1 '
        'Bb5 19. Rg1 Bd6 20. e4 fxe4 21. Qxh5 Rxf2 22. Qg5 Raf8 23. Kh1 '
        'R8f5 24. Qe3 Bd3 25. Rce1 h6',
  ),
  FamousGame(
    id: 'capablanca-tartakower',
    title: 'Capablanca\'s Rook Ending',
    white: 'José Raúl Capablanca',
    black: 'Savielly Tartakower',
    year: 1924,
    event: 'New York',
    result: '1-0',
    summary:
        'Capablanca gives up pawns to march his king up the board, and the '
        'rook ending turns in his favor.',
    why:
        'The most quoted rook endgame ever: an active king and rook beat '
        'extra pawns.',
    moves:
        '1. d4 e6 2. Nf3 f5 3. c4 Nf6 4. Bg5 Be7 5. Nc3 O-O 6. e3 b6 7. Bd3 '
        'Bb7 8. O-O Qe8 9. Qe2 Ne4 10. Bxe7 Nxc3 11. bxc3 Qxe7 12. a4 Bxf3 '
        '13. Qxf3 Nc6 14. Rfb1 Rae8 15. Qh3 Rf6 16. f4 Na5 17. Qf3 d6 18. '
        'Re1 Qd7 19. e4 fxe4 20. Qxe4 g6 21. g3 Kf8 22. Kg2 Rf7 23. h4 d5 '
        '24. cxd5 exd5 25. Qxe8+ Qxe8 26. Rxe8+ Kxe8 27. h5 Rf6 28. hxg6 '
        'hxg6 29. Rh1 Kf8 30. Rh7 Rc6 31. g4 Nc4 32. g5 Ne3+ 33. Kf3 Nf5 '
        '34. Bxf5 gxf5 35. Kg3 Rxc3+ 36. Kh4 Rf3 37. g6 Rxf4+ 38. Kg5 Re4 '
        '39. Kf6 Kg8 40. Rg7+ Kh8 41. Rxc7 Re8 42. Kxf5 Re4 43. Kf6 Rf4+ '
        '44. Ke5 Rg4 45. g7+ Kg8 46. Rxa7 Rg1 47. Kxd5 Rc1 48. Kd6 Rc2 49. '
        'd5 Rc1 50. Rc7 Ra1 51. Kc6 Rxa4 52. d6',
  ),
  FamousGame(
    id: 'botvinnik-capablanca',
    title: 'Botvinnik vs Capablanca',
    white: 'Mikhail Botvinnik',
    black: 'José Raúl Capablanca',
    year: 1938,
    event: 'AVRO, Netherlands',
    result: '1-0',
    summary:
        'A bishop sacrifice on a3 deflects Black\'s queen, and the passed '
        'pawn on the e-file decides the game.',
    why:
        'A future world champion beats a former one with a combination that '
        'was broadcast on Dutch radio.',
    moves:
        '1. d4 Nf6 2. c4 e6 3. Nc3 Bb4 4. e3 d5 5. a3 Bxc3+ 6. bxc3 c5 7. '
        'cxd5 exd5 8. Bd3 O-O 9. Ne2 b6 10. O-O Ba6 11. Bxa6 Nxa6 12. Bb2 '
        'Qd7 13. a4 Rfe8 14. Qd3 c4 15. Qc2 Nb8 16. Rae1 Nc6 17. Ng3 Na5 '
        '18. f3 Nb3 19. e4 Qxa4 20. e5 Nd7 21. Qf2 g6 22. f4 f5 23. exf6 '
        'Nxf6 24. f5 Rxe1 25. Rxe1 Re8 26. Re6 Rxe6 27. fxe6 Kg7 28. Qf4 '
        'Qe8 29. Qe5 Qe7 30. Ba3 Qxa3 31. Nh5+ gxh5 32. Qg5+ Kf8 33. Qxf6+ '
        'Kg8 34. e7 Qc1+ 35. Kf2 Qc2+ 36. Kg3 Qd3+ 37. Kh4 Qe4+ 38. Kxh5 '
        'Qe2+ 39. Kh4 Qe4+ 40. g4 Qe1+ 41. Kh5',
  ),
  FamousGame(
    id: 'century',
    title: 'The Game of the Century',
    white: 'Donald Byrne',
    black: 'Bobby Fischer',
    year: 1956,
    event: 'New York',
    result: '0-1',
    summary:
        'Thirteen-year-old Fischer gives up his queen on move 17 and hunts '
        'the white king with rooks, bishops and a knight.',
    why:
        'Announced the arrival of a future world champion. The queen '
        'sacrifice is still one of the deepest ever played by a child.',
    moves:
        '1. Nf3 Nf6 2. c4 g6 3. Nc3 Bg7 4. d4 O-O 5. Bf4 d5 6. Qb3 dxc4 '
        '7. Qxc4 c6 8. e4 Nbd7 9. Rd1 Nb6 10. Qc5 Bg4 11. Bg5 Na4 12. Qa3 '
        'Nxc3 13. bxc3 Nxe4 14. Bxe7 Qb6 15. Bc4 Nxc3 16. Bc5 Rfe8+ 17. Kf1 '
        'Be6 18. Bxb6 Bxc4+ 19. Kg1 Ne2+ 20. Kf1 Nxd4+ 21. Kg1 Ne2+ 22. Kf1 '
        'Nc3+ 23. Kg1 axb6 24. Qb4 Ra4 25. Qxb6 Nxd1 26. h3 Rxa2 27. Kh2 '
        'Nxf2 28. Re1 Rxe1 29. Qd8+ Bf8 30. Nxe1 Bd5 31. Nf3 Ne4 32. Qb8 b5 '
        '33. h4 h5 34. Ne5 Kg7 35. Kg1 Bc5+ 36. Kf1 Ng3+ 37. Ke1 Bb4+ '
        '38. Kd1 Bb3+ 39. Kc1 Ne2+ 40. Kb1 Nc3+ 41. Kc1 Rc2#',
  ),
  FamousGame(
    id: 'polugaevsky-nezhmetdinov',
    title: 'Nezhmetdinov\'s Masterpiece',
    white: 'Lev Polugaevsky',
    black: 'Rashid Nezhmetdinov',
    year: 1958,
    event: 'Sochi',
    result: '0-1',
    summary:
        'Nezhmetdinov gives up material for the initiative, and his pieces '
        'hunt the white king out to a5.',
    why:
        'Tal called Nezhmetdinov the greatest attacking player. This is the '
        'game people show to prove it.',
    moves:
        '1. d4 Nf6 2. c4 d6 3. Nc3 e5 4. e4 exd4 5. Qxd4 Nc6 6. Qd2 g6 7. '
        'b3 Bg7 8. Bb2 O-O 9. Bd3 Ng4 10. Nge2 Qh4 11. Ng3 Nge5 12. O-O f5 '
        '13. f3 Bh6 14. Qd1 f4 15. Nge2 g5 16. Nd5 g4 17. g3 fxg3 18. hxg3 '
        'Qh3 19. f4 Be6 20. Bc2 Rf7 21. Kf2 Qh2+ 22. Ke3 Bxd5 23. cxd5 Nb4 '
        '24. Rh1 Rxf4 25. Rxh2 Rf3+ 26. Kd4 Bg7 27. a4 c5+ 28. dxc6 bxc6 '
        '29. Bd3 Nexd3+ 30. Kc4 d5+ 31. exd5 cxd5+ 32. Kb5 Rb8+ 33. Ka5 '
        'Nc6+',
  ),
  FamousGame(
    id: 'tal-smyslov',
    title: 'Tal vs Smyslov',
    white: 'Mikhail Tal',
    black: 'Vassily Smyslov',
    year: 1959,
    event: 'Candidates, Bled',
    result: '1-0',
    summary:
        'Tal castles long, parks a knight on d6 and goes for the king while '
        'Smyslov grabs pawns.',
    why:
        'Tal at his most daring, against a former world champion, on his '
        'way to the title.',
    moves:
        '1. e4 c6 2. d3 d5 3. Nd2 e5 4. Ngf3 Nd7 5. d4 dxe4 6. Nxe4 exd4 7. '
        'Qxd4 Ngf6 8. Bg5 Be7 9. O-O-O O-O 10. Nd6 Qa5 11. Bc4 b5 12. Bd2 '
        'Qa6 13. Nf5 Bd8 14. Qh4 bxc4 15. Qg5 Nh5 16. Nh6+ Kh8 17. Qxh5 '
        'Qxa2 18. Bc3 Nf6 19. Qxf7 Qa1+ 20. Kd2 Rxf7 21. Nxf7+ Kg8 22. Rxa1 '
        'Kxf7 23. Ne5+ Ke6 24. Nxc6 Ne4+ 25. Ke3 Bb6+ 26. Bd4',
  ),
  FamousGame(
    id: 'spassky-bronstein',
    title: 'Spassky vs Bronstein',
    white: 'Boris Spassky',
    black: 'David Bronstein',
    year: 1960,
    event: 'Leningrad',
    result: '1-0',
    summary:
        'Spassky offers pawns and pieces in a King\'s Gambit, and the attack '
        'on f7 comes before Black can untangle.',
    why:
        'This exact position appears in the James Bond film From Russia '
        'with Love.',
    moves:
        '1. e4 e5 2. f4 exf4 3. Nf3 d5 4. exd5 Bd6 5. Nc3 Ne7 6. d4 O-O 7. '
        'Bd3 Nd7 8. O-O h6 9. Ne4 Nxd5 10. c4 Ne3 11. Bxe3 fxe3 12. c5 Be7 '
        '13. Bc2 Re8 14. Qd3 e2 15. Nd6 Nf8 16. Nxf7 exf1=Q+ 17. Rxf1 Bf5 '
        '18. Qxf5 Qd7 19. Qf4 Bf6 20. N3e5 Qe7 21. Bb3 Bxe5 22. Nxe5+ Kh7 '
        '23. Qe4+',
  ),
  FamousGame(
    id: 'botvinnik-tal',
    title: 'Tal\'s Knight Sacrifice',
    white: 'Mikhail Botvinnik',
    black: 'Mikhail Tal',
    year: 1960,
    event: 'World Championship, Moscow',
    result: '0-1',
    summary:
        'Tal drops a knight on f4 that cannot be safely taken, and the '
        'complications swallow the champion.',
    why:
        'Game 6 of the 1960 title match. Tal\'s sacrifice was unsound, but '
        'Botvinnik never found the way through.',
    moves:
        '1. c4 Nf6 2. Nf3 g6 3. g3 Bg7 4. Bg2 O-O 5. d4 d6 6. Nc3 Nbd7 7. '
        'O-O e5 8. e4 c6 9. h3 Qb6 10. d5 cxd5 11. cxd5 Nc5 12. Ne1 Bd7 13. '
        'Nd3 Nxd3 14. Qxd3 Rfc8 15. Rb1 Nh5 16. Be3 Qb4 17. Qe2 Rc4 18. '
        'Rfc1 Rac8 19. Kh2 f5 20. exf5 Bxf5 21. Ra1 Nf4 22. gxf4 exf4 23. '
        'Bd2 Qxb2 24. Rab1 f3 25. Rxb2 fxe2 26. Rb3 Rd4 27. Be1 Be5+ 28. '
        'Kg1 Bf4 29. Nxe2 Rxc1 30. Nxd4 Rxe1+ 31. Bf1 Be4 32. Ne2 Be5 33. '
        'f4 Bf6 34. Rxb7 Bxd5 35. Rc7 Bxa2 36. Rxa7 Bc4 37. Ra8+ Kf7 38. '
        'Ra7+ Ke6 39. Ra3 d5 40. Kf2 Bh4+ 41. Kg2 Kd6 42. Ng3 Bxg3 43. Bxc4 '
        'dxc4 44. Kxg3 Kd5 45. Ra7 c3 46. Rc7 Kd4',
  ),
  FamousGame(
    id: 'byrne-fischer',
    title: 'Fischer\'s 21-Move Win',
    white: 'Robert Byrne',
    black: 'Bobby Fischer',
    year: 1963,
    event: 'US Championship',
    result: '0-1',
    summary:
        'Fischer sacrifices a knight on f2 and opens Byrne\'s king. Byrne '
        'resigned while commentators thought he was fine.',
    why:
        'Fischer\'s most celebrated attack, from the year he won the US '
        'title with 11 straight wins.',
    moves:
        '1. d4 Nf6 2. c4 g6 3. g3 c6 4. Bg2 d5 5. cxd5 cxd5 6. Nc3 Bg7 7. '
        'e3 O-O 8. Nge2 Nc6 9. O-O b6 10. b3 Ba6 11. Ba3 Re8 12. Qd2 e5 13. '
        'dxe5 Nxe5 14. Rfd1 Nd3 15. Qc2 Nxf2 16. Kxf2 Ng4+ 17. Kg1 Nxe3 18. '
        'Qd2 Nxg2 19. Kxg2 d4 20. Nxd4 Bb7+ 21. Kf1 Qd7',
  ),
  FamousGame(
    id: 'tal-larsen',
    title: 'Tal\'s Knight on d5',
    white: 'Mikhail Tal',
    black: 'Bent Larsen',
    year: 1965,
    event: 'Candidates, Bled',
    result: '1-0',
    summary:
        'Tal throws a knight into d5 and keeps the attack going until '
        'Larsen\'s king collapses.',
    why:
        'The sacrifice has been analysed for decades. Its soundness was '
        'never the point: it won the match.',
    moves:
        '1. e4 c5 2. Nf3 Nc6 3. d4 cxd4 4. Nxd4 e6 5. Nc3 d6 6. Be3 Nf6 7. '
        'f4 Be7 8. Qf3 O-O 9. O-O-O Qc7 10. Ndb5 Qb8 11. g4 a6 12. Nd4 Nxd4 '
        '13. Bxd4 b5 14. g5 Nd7 15. Bd3 b4 16. Nd5 exd5 17. exd5 f5 18. '
        'Rde1 Rf7 19. h4 Bb7 20. Bxf5 Rxf5 21. Rxe7 Ne5 22. Qe4 Qf8 23. '
        'fxe5 Rf4 24. Qe3 Rf3 25. Qe2 Qxe7 26. Qxf3 dxe5 27. Re1 Rd8 28. '
        'Rxe5 Qd6 29. Qf4 Rf8 30. Qe4 b3 31. axb3 Rf1+ 32. Kd2 Qb4+ 33. c3 '
        'Qd6 34. Bc5 Qxc5 35. Re8+ Rf8 36. Qe6+ Kh8 37. Qf7',
  ),
  FamousGame(
    id: 'petrosian-spassky',
    title: 'Petrosian\'s Queen Sacrifice',
    white: 'Tigran Petrosian',
    black: 'Boris Spassky',
    year: 1966,
    event: 'World Championship, Moscow',
    result: '1-0',
    summary:
        'Petrosian, known for defence, sacrifices the exchange twice and '
        'finishes with a queen offer on h8.',
    why:
        'Proof that the most careful player of his era could attack like '
        'anyone when it mattered.',
    moves:
        '1. Nf3 Nf6 2. g3 g6 3. c4 Bg7 4. Bg2 O-O 5. O-O Nc6 6. Nc3 d6 7. '
        'd4 a6 8. d5 Na5 9. Nd2 c5 10. Qc2 e5 11. b3 Ng4 12. e4 f5 13. exf5 '
        'gxf5 14. Nd1 b5 15. f3 e4 16. Bb2 exf3 17. Bxf3 Bxb2 18. Qxb2 Ne5 '
        '19. Be2 f4 20. gxf4 Bh3 21. Ne3 Bxf1 22. Rxf1 Ng6 23. Bg4 Nxf4 24. '
        'Rxf4 Rxf4 25. Be6+ Rf7 26. Ne4 Qh4 27. Nxd6 Qg5+ 28. Kh1 Ra7 29. '
        'Bxf7+ Rxf7 30. Qh8+',
  ),
  FamousGame(
    id: 'larsen-spassky',
    title: 'Spassky Destroys Larsen',
    white: 'Bent Larsen',
    black: 'Boris Spassky',
    year: 1970,
    event: 'USSR vs Rest of the World',
    result: '0-1',
    summary:
        'Spassky offers a rook on h1, and his g-pawn promotes with check on '
        'move seventeen.',
    why:
        'A crushing miniature between two of the top players in the world, '
        'on board one of a historic match.',
    moves:
        '1. b3 e5 2. Bb2 Nc6 3. c4 Nf6 4. Nf3 e4 5. Nd4 Bc5 6. Nxc6 dxc6 7. '
        'e3 Bf5 8. Qc2 Qe7 9. Be2 O-O-O 10. f4 Ng4 11. g3 h5 12. h3 h4 13. '
        'hxg4 hxg3 14. Rg1 Rh1 15. Rxh1 g2 16. Rf1 Qh4+ 17. Kd1 gxf1=Q+',
  ),
  FamousGame(
    id: 'fischer-spassky-6',
    title: 'Fischer–Spassky, Game 6',
    white: 'Bobby Fischer',
    black: 'Boris Spassky',
    year: 1972,
    event: 'World Championship, Reykjavík',
    result: '1-0',
    summary:
        'Fischer, a lifelong 1.e4 player, opens with 1.c4 and wins a smooth '
        'Queen\'s Gambit.',
    why:
        'Spassky himself applauded at the end. It put Fischer ahead for '
        'good in the Match of the Century.',
    moves:
        '1. c4 e6 2. Nf3 d5 3. d4 Nf6 4. Nc3 Be7 5. Bg5 O-O 6. e3 h6 7. Bh4 '
        'b6 8. cxd5 Nxd5 9. Bxe7 Qxe7 10. Nxd5 exd5 11. Rc1 Be6 12. Qa4 c5 '
        '13. Qa3 Rc8 14. Bb5 a6 15. dxc5 bxc5 16. O-O Ra7 17. Be2 Nd7 18. '
        'Nd4 Qf8 19. Nxe6 fxe6 20. e4 d4 21. f4 Qe7 22. e5 Rb8 23. Bc4 Kh8 '
        '24. Qh3 Nf8 25. b3 a5 26. f5 exf5 27. Rxf5 Nh7 28. Rcf1 Qd8 29. '
        'Qg3 Re7 30. h4 Rbb7 31. e6 Rbc7 32. Qe5 Qe8 33. a4 Qd8 34. R1f2 '
        'Qe8 35. R2f3 Qd8 36. Bd3 Qe8 37. Qe4 Nf6 38. Rxf6 gxf6 39. Rxf6 '
        'Kg8 40. Bc4 Kh8 41. Qf4',
  ),
  FamousGame(
    id: 'spassky-fischer-13',
    title: 'Fischer–Spassky, Game 13',
    white: 'Boris Spassky',
    black: 'Bobby Fischer',
    year: 1972,
    event: 'World Championship, Reykjavík',
    result: '0-1',
    summary:
        'A wild endgame where Fischer\'s bishop and passed pawns beat '
        'Spassky\'s extra rook.',
    why:
        'One of the strangest endings in title match history, after '
        'Fischer\'s first Alekhine Defence of the match.',
    moves:
        '1. e4 Nf6 2. e5 Nd5 3. d4 d6 4. Nf3 g6 5. Bc4 Nb6 6. Bb3 Bg7 7. '
        'Nbd2 O-O 8. h3 a5 9. a4 dxe5 10. dxe5 Na6 11. O-O Nc5 12. Qe2 Qe8 '
        '13. Ne4 Nbxa4 14. Bxa4 Nxa4 15. Re1 Nb6 16. Bd2 a4 17. Bg5 h6 18. '
        'Bh4 Bf5 19. g4 Be6 20. Nd4 Bc4 21. Qd2 Qd7 22. Rad1 Rfe8 23. f4 '
        'Bd5 24. Nc5 Qc8 25. Qc3 e6 26. Kh2 Nd7 27. Nd3 c5 28. Nb5 Qc6 29. '
        'Nd6 Qxd6 30. exd6 Bxc3 31. bxc3 f6 32. g5 hxg5 33. fxg5 f5 34. Bg3 '
        'Kf7 35. Ne5+ Nxe5 36. Bxe5 b5 37. Rf1 Rh8 38. Bf6 a3 39. Rf4 a2 '
        '40. c4 Bxc4 41. d7 Bd5 42. Kg3 Ra3+ 43. c3 Rha8 44. Rh4 e5 45. '
        'Rh7+ Ke6 46. Re7+ Kd6 47. Rxe5 Rxc3+ 48. Kf2 Rc2+ 49. Ke1 Kxd7 50. '
        'Rexd5+ Kc6 51. Rd6+ Kb7 52. Rd7+ Ka6 53. R7d2 Rxd2 54. Kxd2 b4 55. '
        'h4 Kb5 56. h5 c4 57. Ra1 gxh5 58. g6 h4 59. g7 h3 60. Be7 Rg8 61. '
        'Bf8 h2 62. Kc2 Kc6 63. Rd1 b3+ 64. Kc3 h1=Q 65. Rxh1 Kd5 66. Kb2 '
        'f4 67. Rd1+ Ke4 68. Rc1 Kd3 69. Rd1+ Ke2 70. Rc1 f3 71. Bc5 Rxg7 '
        '72. Rxc4 Rd7 73. Re4+ Kf1 74. Bd4 f2',
  ),
  FamousGame(
    id: 'karpov-kasparov-16',
    title: 'The Octopus Knight',
    white: 'Anatoly Karpov',
    black: 'Garry Kasparov',
    year: 1985,
    event: 'World Championship, Moscow',
    result: '0-1',
    summary:
        'Kasparov plants a knight on d3 in the heart of Karpov\'s camp and '
        'White never shakes it loose.',
    why:
        'The most famous outpost in chess. Game 16 of 24: Kasparov took the '
        'lead here and won the title at the end of the match, aged 22.',
    moves:
        '1. e4 c5 2. Nf3 e6 3. d4 cxd4 4. Nxd4 Nc6 5. Nb5 d6 6. c4 Nf6 7. '
        'N1c3 a6 8. Na3 d5 9. cxd5 exd5 10. exd5 Nb4 11. Be2 Bc5 12. O-O '
        'O-O 13. Bf3 Bf5 14. Bg5 Re8 15. Qd2 b5 16. Rad1 Nd3 17. Nab1 h6 '
        '18. Bh4 b4 19. Na4 Bd6 20. Bg3 Rc8 21. b3 g5 22. Bxd6 Qxd6 23. g3 '
        'Nd7 24. Bg2 Qf6 25. a3 a5 26. axb4 axb4 27. Qa2 Bg6 28. d6 g4 29. '
        'Qd2 Kg7 30. f3 Qxd6 31. fxg4 Qd4+ 32. Kh1 Nf6 33. Rf4 Ne4 34. Qxd3 '
        'Nf2+ 35. Rxf2 Bxd3 36. Rfd2 Qe3 37. Rxd3 Rc1 38. Nb2 Qf2 39. Nd2 '
        'Rxd1+ 40. Nxd1 Re1+',
  ),
  FamousGame(
    id: 'short-timman',
    title: 'Short\'s King Walk',
    white: 'Nigel Short',
    black: 'Jan Timman',
    year: 1991,
    event: 'Tilburg',
    result: '1-0',
    summary:
        'With queens on the board, Short marches his own king up to g5 to '
        'help mate Black\'s king.',
    why:
        'A king walking into the enemy camp with queens still on is unheard '
        'of. Here it works.',
    moves:
        '1. e4 Nf6 2. e5 Nd5 3. d4 d6 4. Nf3 g6 5. Bc4 Nb6 6. Bb3 Bg7 7. '
        'Qe2 Nc6 8. O-O O-O 9. h3 a5 10. a4 dxe5 11. dxe5 Nd4 12. Nxd4 Qxd4 '
        '13. Re1 e6 14. Nd2 Nd5 15. Nf3 Qc5 16. Qe4 Qb4 17. Bc4 Nb6 18. b3 '
        'Nxc4 19. bxc4 Re8 20. Rd1 Qc5 21. Qh4 b6 22. Be3 Qc6 23. Bh6 Bh8 '
        '24. Rd8 Bb7 25. Rad1 Bg7 26. R8d7 Rf8 27. Bxg7 Kxg7 28. R1d4 Rae8 '
        '29. Qf6+ Kg8 30. h4 h5 31. Kh2 Rc8 32. Kg3 Rce8 33. Kf4 Bc8 34. '
        'Kg5',
  ),
  FamousGame(
    id: 'deep-blue',
    title: 'Deep Blue vs Kasparov, Game 6',
    white: 'Deep Blue',
    black: 'Garry Kasparov',
    year: 1997,
    event: 'New York (match)',
    result: '1-0',
    summary:
        'The machine sacrifices a knight on e6, Kasparov\'s king never gets '
        'out, and he resigns after 19 moves.',
    why:
        'The first time a computer beat the world champion in a match. '
        'Kasparov walked into a known knight sacrifice in the Caro-Kann.',
    moves:
        '1. e4 c6 2. d4 d5 3. Nc3 dxe4 4. Nxe4 Nd7 5. Ng5 Ngf6 6. Bd3 e6 '
        '7. N1f3 h6 8. Nxe6 Qe7 9. O-O fxe6 10. Bg6+ Kd8 11. Bf4 b5 12. a4 '
        'Bb7 13. Re1 Nd5 14. Bg3 Kc8 15. axb5 cxb5 16. Qd3 Bc6 17. Bf5 exf5 '
        '18. Rxe7 Bxe7 19. c4',
  ),
  FamousGame(
    id: 'topalov-shirov',
    title: 'Shirov\'s Bh3',
    white: 'Veselin Topalov',
    black: 'Alexei Shirov',
    year: 1998,
    event: 'Linares',
    result: '0-1',
    summary:
        'In a bishop endgame, Shirov gives his bishop away on h3 so his '
        'king can reach the white pawns.',
    why:
        'Called the greatest move ever played: a bishop sacrifice that wins '
        'a pure endgame.',
    moves:
        '1. d4 Nf6 2. c4 g6 3. Nc3 d5 4. cxd5 Nxd5 5. e4 Nxc3 6. bxc3 Bg7 '
        '7. Bb5+ c6 8. Ba4 O-O 9. Ne2 Nd7 10. O-O e5 11. f3 Qe7 12. Be3 Rd8 '
        '13. Qc2 Nb6 14. Bb3 Be6 15. Rad1 Nc4 16. Bc1 b5 17. f4 exd4 18. '
        'Nxd4 Bg4 19. Rde1 Qc5 20. Kh1 a5 21. h3 Bd7 22. a4 bxa4 23. Ba2 '
        'Be8 24. e5 Nb6 25. f5 Nd5 26. Bd2 Nb4 27. Qxa4 Nxa2 28. Qxa2 Bxe5 '
        '29. fxg6 hxg6 30. Bg5 Rd5 31. Re3 Qd6 32. Qe2 Bd7 33. c4 Bxd4 34. '
        'cxd5 Bxe3 35. Qxe3 Re8 36. Qc3 Qxd5 37. Bh6 Re5 38. Rf3 Qc5 39. '
        'Qa1 Bf5 40. Re3 f6 41. Rxe5 Qxe5 42. Qa2+ Qd5 43. Qxd5+ cxd5 44. '
        'Bd2 a4 45. Bc3 Kf7 46. h4 Ke6 47. Kg1 Bh3 48. gxh3 Kf5 49. Kf2 Ke4 '
        '50. Bxf6 d4 51. Be7 Kd3 52. Bc5 Kc4 53. Be7 Kb3',
  ),
  FamousGame(
    id: 'kasparov-topalov',
    title: "Kasparov's Immortal",
    white: 'Garry Kasparov',
    black: 'Veselin Topalov',
    year: 1999,
    event: 'Wijk aan Zee',
    result: '1-0',
    summary:
        'A rook sacrifice on d4 starts a king hunt that drives Black\'s king '
        'all the way to the first rank.',
    why:
        'Often called the greatest attacking game of the modern era: the '
        'combination runs more than fifteen moves deep.',
    moves:
        '1. e4 d6 2. d4 Nf6 3. Nc3 g6 4. Be3 Bg7 5. Qd2 c6 6. f3 b5 7. Nge2 '
        'Nbd7 8. Bh6 Bxh6 9. Qxh6 Bb7 10. a3 e5 11. O-O-O Qe7 12. Kb1 a6 '
        '13. Nc1 O-O-O 14. Nb3 exd4 15. Rxd4 c5 16. Rd1 Nb6 17. g3 Kb8 '
        '18. Na5 Ba8 19. Bh3 d5 20. Qf4+ Ka7 21. Rhe1 d4 22. Nd5 Nbxd5 '
        '23. exd5 Qd6 24. Rxd4 cxd4 25. Re7+ Kb6 26. Qxd4+ Kxa5 27. b4+ Ka4 '
        '28. Qc3 Qxd5 29. Ra7 Bb7 30. Rxb7 Qc4 31. Qxf6 Kxa3 32. Qxa6+ Kxb4 '
        '33. c3+ Kxc3 34. Qa1+ Kd2 35. Qb2+ Kd1 36. Bf1 Rd2 37. Rd7 Rxd7 '
        '38. Bxc4 bxc4 39. Qxh8 Rd3 40. Qa8 c3 41. Qa4+ Ke1 42. f4 f5 '
        '43. Kc1 Rd2 44. Qa7',
  ),
  FamousGame(
    id: 'polgar-kasparov',
    title: 'Polgar Beats Kasparov',
    white: 'Judit Polgar',
    black: 'Garry Kasparov',
    year: 2002,
    event: 'Russia vs Rest of the World',
    result: '1-0',
    summary:
        'Judit Polgar outplays Kasparov in the Berlin endgame and her rooks '
        'take over the seventh rank.',
    why: 'Her first win over Kasparov, then the world number one.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Bb5 Nf6 4. O-O Nxe4 5. d4 Nd6 6. Bxc6 dxc6 '
        '7. dxe5 Nf5 8. Qxd8+ Kxd8 9. Nc3 h6 10. Rd1+ Ke8 11. h3 Be7 12. '
        'Ne2 Nh4 13. Nxh4 Bxh4 14. Be3 Bf5 15. Nd4 Bh7 16. g4 Be7 17. Kg2 '
        'h5 18. Nf5 Bf8 19. Kf3 Bg6 20. Rd2 hxg4+ 21. hxg4 Rh3+ 22. Kg2 Rh7 '
        '23. Kg3 f6 24. Bf4 Bxf5 25. gxf5 fxe5 26. Re1 Bd6 27. Bxe5 Kd7 28. '
        'c4 c5 29. Bxd6 cxd6 30. Re6 Rah8 31. Rexd6+ Kc8 32. R2d5 Rh3+ 33. '
        'Kg2 Rh2+ 34. Kf3 R2h3+ 35. Ke4 b6 36. Rc6+ Kb8 37. Rd7 Rh2 38. Ke3 '
        'Rf8 39. Rcc7 Rxf5 40. Rb7+ Kc8 41. Rdc7+ Kd8 42. Rxg7 Kc8',
  ),
  FamousGame(
    id: 'carlsen-ernst',
    title: 'Carlsen at Thirteen',
    white: 'Magnus Carlsen',
    black: 'Sipke Ernst',
    year: 2004,
    event: 'Wijk aan Zee',
    result: '1-0',
    summary:
        'Thirteen-year-old Carlsen sacrifices a knight, a bishop and a '
        'rook, then mates on d7.',
    why: 'The game that got the world talking about a future champion.',
    moves:
        '1. e4 c6 2. d4 d5 3. Nc3 dxe4 4. Nxe4 Bf5 5. Ng3 Bg6 6. h4 h6 7. '
        'Nf3 Nd7 8. h5 Bh7 9. Bd3 Bxd3 10. Qxd3 e6 11. Bf4 Ngf6 12. O-O-O '
        'Be7 13. Ne4 Qa5 14. Kb1 O-O 15. Nxf6+ Nxf6 16. Ne5 Rad8 17. Qe2 c5 '
        '18. Ng6 fxg6 19. Qxe6+ Kh8 20. hxg6 Ng8 21. Bxh6 gxh6 22. Rxh6+ '
        'Nxh6 23. Qxe7 Nf7 24. gxf7 Kg7 25. Rd3 Rd6 26. Rg3+ Rg6 27. Qe5+ '
        'Kxf7 28. Qf5+ Rf6 29. Qd7#',
  ),
  FamousGame(
    id: 'topalov-anand-12',
    title: 'Anand Keeps the Title',
    white: 'Veselin Topalov',
    black: 'Viswanathan Anand',
    year: 2010,
    event: 'World Championship, Sofia',
    result: '0-1',
    summary:
        'In the final game Topalov presses for a win, loosens his king, and '
        'Anand\'s pieces punish it.',
    why:
        'Anand won with Black in the final game in Topalov\'s home city to '
        'keep his crown.',
    moves:
        '1. d4 d5 2. c4 e6 3. Nf3 Nf6 4. Nc3 Be7 5. Bg5 h6 6. Bh4 O-O 7. e3 '
        'Ne4 8. Bxe7 Qxe7 9. Rc1 c6 10. Be2 Nxc3 11. Rxc3 dxc4 12. Bxc4 Nd7 '
        '13. O-O b6 14. Bd3 c5 15. Be4 Rb8 16. Qc2 Nf6 17. dxc5 Nxe4 18. '
        'Qxe4 bxc5 19. Qc2 Bb7 20. Nd2 Rfd8 21. f3 Ba6 22. Rf2 Rd7 23. g3 '
        'Rbd8 24. Kg2 Bd3 25. Qc1 Ba6 26. Ra3 Bb7 27. Nb3 Rc7 28. Na5 Ba8 '
        '29. Nc4 e5 30. e4 f5 31. exf5 e4 32. fxe4 Qxe4+ 33. Kh3 Rd4 34. '
        'Ne3 Qe8 35. g4 h5 36. Kh4 g5+ 37. fxg6 Qxg6 38. Qf1 Rxg4+ 39. Kh3 '
        'Re7 40. Rf8+ Kg7 41. Nf5+ Kh7 42. Rg3 Rxg3+ 43. hxg3 Qg4+ 44. Kh2 '
        'Re2+ 45. Kg1 Rg2+ 46. Qxg2 Bxg2 47. Kxg2 Qe2+ 48. Kh3 c4 49. a4 a5 '
        '50. Rf6 Kg8 51. Nh6+ Kg7 52. Rb6 Qe4 53. Kh2 Kh7 54. Rd6 Qe5 55. '
        'Nf7 Qxb2+ 56. Kh3 Qg7',
  ),
  FamousGame(
    id: 'aronian-anand',
    title: 'Anand\'s Wijk aan Zee Brilliancy',
    white: 'Levon Aronian',
    black: 'Viswanathan Anand',
    year: 2013,
    event: 'Wijk aan Zee',
    result: '0-1',
    summary:
        'Anand sacrifices piece after piece with Black, and Aronian resigns '
        'after 23 moves.',
    why:
        'Called Anand\'s best game: home preparation that ran deep into the '
        'middlegame.',
    moves:
        '1. d4 d5 2. c4 c6 3. Nf3 Nf6 4. Nc3 e6 5. e3 Nbd7 6. Bd3 dxc4 7. '
        'Bxc4 b5 8. Bd3 Bd6 9. O-O O-O 10. Qc2 Bb7 11. a3 Rc8 12. Ng5 c5 '
        '13. Nxh7 Ng4 14. f4 cxd4 15. exd4 Bc5 16. Be2 Nde5 17. Bxg4 Bxd4+ '
        '18. Kh1 Nxg4 19. Nxf8 f5 20. Ng6 Qf6 21. h3 Qxg6 22. Qe2 Qh5 23. '
        'Qd3 Be3',
  ),
  FamousGame(
    id: 'anand-carlsen-9',
    title: 'Carlsen Closes In',
    white: 'Viswanathan Anand',
    black: 'Magnus Carlsen',
    year: 2013,
    event: 'World Championship, Chennai',
    result: '0-1',
    summary:
        'Anand throws everything at Carlsen\'s king, misses his chance, and '
        'a new queen on b1 ends it.',
    why:
        'The win that left Carlsen one draw from the title, in Anand\'s '
        'home city. He drew the next game to become champion.',
    moves:
        '1. d4 Nf6 2. c4 e6 3. Nc3 Bb4 4. f3 d5 5. a3 Bxc3+ 6. bxc3 c5 7. '
        'cxd5 exd5 8. e3 c4 9. Ne2 Nc6 10. g4 O-O 11. Bg2 Na5 12. O-O Nb3 '
        '13. Ra2 b5 14. Ng3 a5 15. g5 Ne8 16. e4 Nxc1 17. Qxc1 Ra6 18. e5 '
        'Nc7 19. f4 b4 20. axb4 axb4 21. Rxa6 Nxa6 22. f5 b3 23. Qf4 Nc7 '
        '24. f6 g6 25. Qh4 Ne8 26. Qh6 b2 27. Rf4 b1=Q+ 28. Nf1 Qe1',
  ),
  FamousGame(
    id: 'carlsen-anand-6-2014',
    title: 'The Double Blunder',
    white: 'Magnus Carlsen',
    black: 'Viswanathan Anand',
    year: 2014,
    event: 'World Championship, Sochi',
    result: '1-0',
    summary:
        'Carlsen blunders with Kd2, Anand misses the shot, and Carlsen goes '
        'on to win.',
    why:
        'Both world-class players missed the same tactic. A reminder that '
        'nerves are part of chess.',
    moves:
        '1. e4 c5 2. Nf3 e6 3. d4 cxd4 4. Nxd4 a6 5. c4 Nf6 6. Nc3 Bb4 7. '
        'Qd3 Nc6 8. Nxc6 dxc6 9. Qxd8+ Kxd8 10. e5 Nd7 11. Bf4 Bxc3+ 12. '
        'bxc3 Kc7 13. h4 b6 14. h5 h6 15. O-O-O Bb7 16. Rd3 c5 17. Rg3 Rag8 '
        '18. Bd3 Nf8 19. Be3 g6 20. hxg6 Nxg6 21. Rh5 Bc6 22. Bc2 Kb7 23. '
        'Rg4 a5 24. Bd1 Rd8 25. Bc2 Rdg8 26. Kd2 a4 27. Ke2 a3 28. f3 Rd8 '
        '29. Ke1 Rd7 30. Bc1 Ra8 31. Ke2 Ba4 32. Be4+ Bc6 33. Bxg6 fxg6 34. '
        'Rxg6 Ba4 35. Rxe6 Rd1 36. Bxa3 Ra1 37. Ke3 Bc2 38. Re7+',
  ),
  FamousGame(
    id: 'carlsen-karjakin-tb4',
    title: 'Qh6+!',
    white: 'Magnus Carlsen',
    black: 'Sergey Karjakin',
    year: 2016,
    event: 'World Championship tiebreak, New York',
    result: '1-0',
    summary:
        'Carlsen ends his title defence with a queen sacrifice on h6: mate '
        'is unstoppable.',
    why:
        'He clinched the match with the prettiest possible final move, on '
        'his birthday.',
    moves:
        '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6 5. f3 e5 6. Nb3 Be7 7. '
        'c4 a5 8. Be3 a4 9. Nc1 O-O 10. Nc3 Qa5 11. Qd2 Na6 12. Be2 Nc5 13. '
        'O-O Bd7 14. Rb1 Rfc8 15. b4 axb3 16. axb3 Qd8 17. Nd3 Ne6 18. Nb4 '
        'Bc6 19. Rfd1 h5 20. Bf1 h4 21. Qf2 Nd7 22. g3 Ra3 23. Bh3 Rca8 24. '
        'Nc2 R3a6 25. Nb4 Ra5 26. Nc2 b6 27. Rd2 Qc7 28. Rbd1 Bf8 29. gxh4 '
        'Nf4 30. Bxf4 exf4 31. Bxd7 Qxd7 32. Nb4 Ra3 33. Nxc6 Qxc6 34. Nb5 '
        'Rxb3 35. Nd4 Qxc4 36. Nxb3 Qxb3 37. Qe2 Be7 38. Kg2 Qe6 39. h5 Ra3 '
        '40. Rd3 Ra2 41. R3d2 Ra3 42. Rd3 Ra7 43. Rd5 Rc7 44. Qd2 Qf6 45. '
        'Rf5 Qh4 46. Rc1 Ra7 47. Qxf4 Ra2+ 48. Kh1 Qf2 49. Rc8+ Kh7 50. '
        'Qh6+',
  ),
  FamousGame(
    id: 'carlsen-nepo-6',
    title: 'The Longest Title Game',
    white: 'Magnus Carlsen',
    black: 'Ian Nepomniachtchi',
    year: 2021,
    event: 'World Championship, Dubai',
    result: '1-0',
    summary:
        '136 moves and nearly eight hours. Carlsen keeps pressing in an '
        'endgame most would have drawn.',
    why:
        'The longest game in world championship history. It broke a record '
        'streak of draws and the match with it.',
    moves:
        '1. d4 Nf6 2. Nf3 d5 3. g3 e6 4. Bg2 Be7 5. O-O O-O 6. b3 c5 7. '
        'dxc5 Bxc5 8. c4 dxc4 9. Qc2 Qe7 10. Nbd2 Nc6 11. Nxc4 b5 12. Nce5 '
        'Nb4 13. Qb2 Bb7 14. a3 Nc6 15. Nd3 Bb6 16. Bg5 Rfd8 17. Bxf6 gxf6 '
        '18. Rac1 Nd4 19. Nxd4 Bxd4 20. Qa2 Bxg2 21. Kxg2 Qb7+ 22. Kg1 Qe4 '
        '23. Qc2 a5 24. Rfd1 Kg7 25. Rd2 Rac8 26. Qxc8 Rxc8 27. Rxc8 Qd5 '
        '28. b4 a4 29. e3 Be5 30. h4 h5 31. Kh2 Bb2 32. Rc5 Qd6 33. Rd1 '
        'Bxa3 34. Rxb5 Qd7 35. Rc5 e5 36. Rc2 Qd5 37. Rdd2 Qb3 38. Ra2 e4 '
        '39. Nc5 Qxb4 40. Nxe4 Qb3 41. Rac2 Bf8 42. Nc5 Qb5 43. Nd3 a3 44. '
        'Nf4 Qa5 45. Ra2 Bb4 46. Rd3 Kh6 47. Rd1 Qa4 48. Rda1 Bd6 49. Kg1 '
        'Qb3 50. Ne2 Qd3 51. Nd4 Kh7 52. Kh2 Qe4 53. Rxa3 Qxh4+ 54. Kg1 Qe4 '
        '55. Ra4 Be5 56. Ne2 Qc2 57. R1a2 Qb3 58. Kg2 Qd5+ 59. f3 Qd1 60. '
        'f4 Bc7 61. Kf2 Bb6 62. Ra1 Qb3 63. Re4 Kg7 64. Re8 f5 65. Raa8 Qb4 '
        '66. Rac8 Ba5 67. Rc1 Bb6 68. Re5 Qb3 69. Re8 Qd5 70. Rcc8 Qh1 71. '
        'Rc1 Qd5 72. Rb1 Ba7 73. Re7 Bc5 74. Re5 Qd3 75. Rb7 Qc2 76. Rb5 '
        'Ba7 77. Ra5 Bb6 78. Rab5 Ba7 79. Rxf5 Qd3 80. Rxf7+ Kxf7 81. Rb7+ '
        'Kg6 82. Rxa7 Qd5 83. Ra6+ Kh7 84. Ra1 Kg6 85. Nd4 Qb7 86. Ra2 Qh1 '
        '87. Ra6+ Kf7 88. Nf3 Qb1 89. Rd6 Kg7 90. Rd5 Qa2+ 91. Rd2 Qb1 92. '
        'Re2 Qb6 93. Rc2 Qb1 94. Nd4 Qh1 95. Rc7+ Kf6 96. Rc6+ Kf7 97. Nf3 '
        'Qb1 98. Ng5+ Kg7 99. Ne6+ Kf7 100. Nd4 Qh1 101. Rc7+ Kf6 102. Nf3 '
        'Qb1 103. Rd7 Qb2+ 104. Rd2 Qb1 105. Ng1 Qb4 106. Rd1 Qb3 107. Rd6+ '
        'Kg7 108. Rd4 Qb2+ 109. Ne2 Qb1 110. e4 Qh1 111. Rd7+ Kg8 112. Rd4 '
        'Qh2+ 113. Ke3 h4 114. gxh4 Qh3+ 115. Kd2 Qxh4 116. Rd3 Kf8 117. '
        'Rf3 Qd8+ 118. Ke3 Qa5 119. Kf2 Qa7+ 120. Re3 Qd7 121. Ng3 Qd2+ '
        '122. Kf3 Qd1+ 123. Re2 Qb3+ 124. Kg2 Qb7 125. Rd2 Qb3 126. Rd5 Ke7 '
        '127. Re5+ Kf7 128. Rf5+ Ke8 129. e5 Qa2+ 130. Kh3 Qe6 131. Kh4 '
        'Qh6+ 132. Nh5 Qh7 133. e6 Qg6 134. Rf7 Kd8 135. f5 Qg1 136. Ng7',
  ),
  FamousGame(
    id: 'nepo-carlsen-9',
    title: 'The Trapped Bishop',
    white: 'Ian Nepomniachtchi',
    black: 'Magnus Carlsen',
    year: 2021,
    event: 'World Championship, Dubai',
    result: '0-1',
    summary:
        'Nepomniachtchi plays c5 and his bishop on b7 has no way home. '
        'Carlsen collects it.',
    why:
        'A one-move oversight in a world championship. Checking your '
        'pieces\' escape squares matters at every level.',
    moves:
        '1. c4 e6 2. g3 d5 3. Bg2 d4 4. Nf3 Nc6 5. O-O Bc5 6. d3 Nf6 7. '
        'Nbd2 a5 8. Nb3 Be7 9. e3 dxe3 10. Bxe3 Ng4 11. Bc5 O-O 12. d4 a4 '
        '13. Bxe7 Qxe7 14. Nc5 a3 15. bxa3 Rd8 16. Nb3 Nf6 17. Re1 Qxa3 18. '
        'Qe2 h6 19. h4 Bd7 20. Ne5 Be8 21. Qe3 Qb4 22. Reb1 Nxe5 23. dxe5 '
        'Ng4 24. Qe1 Qxe1+ 25. Rxe1 h5 26. Bxb7 Ra4 27. c5 c6 28. f3 Nh6 '
        '29. Re4 Ra7 30. Rb4 Rb8 31. a4 Raxb7 32. Rb6 Rxb6 33. cxb6 Rxb6 '
        '34. Nc5 Nf5 35. a5 Rb8 36. a6 Nxg3 37. Na4 c5 38. a7 Rd8 39. Nxc5 '
        'Ra8',
  ),
  FamousGame(
    id: 'ding-nepo-6',
    title: 'Ding\'s Attack',
    white: 'Ding Liren',
    black: 'Ian Nepomniachtchi',
    year: 2023,
    event: 'World Championship, Astana',
    result: '1-0',
    summary:
        'Ding pushes his h-pawn, swings a rook and knight to the king, and '
        'finishes with Qf7.',
    why:
        'The game where Ding\'s confidence came back and the match turned '
        'into a real fight.',
    moves:
        '1. d4 Nf6 2. Nf3 d5 3. Bf4 c5 4. e3 Nc6 5. Nbd2 cxd4 6. exd4 Bf5 '
        '7. c3 e6 8. Bb5 Bd6 9. Bxd6 Qxd6 10. O-O O-O 11. Re1 h6 12. Ne5 '
        'Ne7 13. a4 a6 14. Bf1 Nd7 15. Nxd7 Qxd7 16. a5 Qc7 17. Qf3 Rfc8 '
        '18. Ra3 Bg6 19. Nb3 Nc6 20. Qg3 Qe7 21. h4 Re8 22. Nc5 e5 23. Rb3 '
        'Nxa5 24. Rxe5 Qf6 25. Ra3 Nc4 26. Bxc4 dxc4 27. h5 Bc2 28. Nxb7 '
        'Qb6 29. Nd6 Rxe5 30. Qxe5 Qxb2 31. Ra5 Kh7 32. Rc5 Qc1+ 33. Kh2 f6 '
        '34. Qg3 a5 35. Nxc4 a4 36. Ne3 Bb1 37. Rc7 Rg8 38. Nd5 Kh8 39. Ra7 '
        'a3 40. Ne7 Rf8 41. d5 a2 42. Qc7 Kh7 43. Ng6 Rg8 44. Qf7',
  ),
  FamousGame(
    id: 'ding-nepo-12',
    title: 'Nepo Cracks',
    white: 'Ding Liren',
    black: 'Ian Nepomniachtchi',
    year: 2023,
    event: 'World Championship, Astana',
    result: '1-0',
    summary:
        'A tense middlegame. Nepomniachtchi goes wrong, and Ding\'s passed '
        'pawn on d6 wins.',
    why: 'A win that levelled the match with two games left.',
    moves:
        '1. d4 Nf6 2. Nf3 d5 3. e3 c5 4. Nbd2 cxd4 5. exd4 Qc7 6. c3 Bd7 7. '
        'Bd3 Nc6 8. O-O Bg4 9. Re1 e6 10. Nf1 Bd6 11. Bg5 O-O 12. Bxf6 gxf6 '
        '13. Ng3 f5 14. h3 Bxf3 15. Qxf3 Ne7 16. Nh5 Kh8 17. g4 Rg8 18. Kh1 '
        'Ng6 19. Bc2 Nh4 20. Qe3 Rg6 21. Rg1 f4 22. Qd3 Qe7 23. Rae1 Qg5 '
        '24. c4 dxc4 25. Qc3 b5 26. a4 b4 27. Qxc4 Rag8 28. Qc6 Bb8 29. Qb7 '
        'Rh6 30. Be4 Rf8 31. Qxb4 Qd8 32. Qc3 Ng6 33. Bg2 Qh4 34. Re2 f5 '
        '35. Rxe6 Rxh5 36. gxh5 Qxh5 37. d5+ Kg8 38. d6',
  ),
  FamousGame(
    id: 'nepo-ding-tb4',
    title: 'Ding Becomes Champion',
    white: 'Ian Nepomniachtchi',
    black: 'Ding Liren',
    year: 2023,
    event: 'World Championship tiebreak, Astana',
    result: '0-1',
    summary:
        'In the last rapid game Ding\'s queenside pawns roll forward while '
        'Nepomniachtchi\'s clock runs down.',
    why: 'The game that made Ding Liren China\'s first men\'s world champion.',
    moves:
        '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. d3 b5 7. '
        'Bb3 d6 8. a4 Bd7 9. h3 O-O 10. Be3 Na5 11. Ba2 bxa4 12. Nc3 Rb8 '
        '13. Bb1 Qe8 14. b3 c5 15. Nxa4 Nc6 16. Nc3 a5 17. Nd2 Be6 18. Nc4 '
        'd5 19. exd5 Nxd5 20. Bd2 Nxc3 21. Bxc3 Bxc4 22. bxc4 Bd8 23. Bd2 '
        'Bc7 24. c3 f5 25. Re1 Rd8 26. Ra2 Qg6 27. Qe2 Qd6 28. g3 Rde8 29. '
        'Qf3 e4 30. dxe4 Ne5 31. Qg2 Nd3 32. Bxd3 Qxd3 33. exf5 Rxe1+ 34. '
        'Bxe1 Qxc4 35. Ra1 Rxf5 36. Bd2 h6 37. Qc6 Rf7 38. Re1 Kh7 39. Be3 '
        'Be5 40. Qe8 Bxc3 41. Rc1 Rf6 42. Qd7 Qe2 43. Qd5 Bb4 44. Qe4+ Kg8 '
        '45. Qd5+ Kh7 46. Qe4+ Rg6 47. Qf5 c4 48. h4 Qd3 49. Qf3 Rf6 50. '
        'Qg4 c3 51. Rd1 Qg6 52. Qc8 Rc6 53. Qa8 Rd6 54. Rxd6 Qxd6 55. Qe4+ '
        'Qg6 56. Qc4 Qb1+ 57. Kh2 a4 58. Bd4 a3 59. Qc7 Qg6 60. Qc4 c2 61. '
        'Be3 Bd6 62. Kg2 h5 63. Kf1 Be5 64. g4 hxg4 65. h5 Qf5 66. Qd5 g3 '
        '67. f4 a2 68. Qxa2 Bxf4',
  ),
  FamousGame(
    id: 'gukesh-ding-1',
    title: 'Ding Strikes First',
    white: 'Gukesh D',
    black: 'Ding Liren',
    year: 2024,
    event: 'World Championship, Singapore',
    result: '0-1',
    summary:
        'Ding surprises Gukesh in the French Defence and wins with Black in '
        'the first game.',
    why: 'Ding came in out of form, then won game one. Nobody saw it coming.',
    moves:
        '1. e4 e6 2. d4 d5 3. Nc3 Nf6 4. e5 Nfd7 5. f4 c5 6. Nce2 Nc6 7. c3 '
        'a5 8. Nf3 a4 9. Be3 Be7 10. g4 Qa5 11. Bg2 a3 12. b3 cxd4 13. b4 '
        'Qc7 14. Nexd4 Nb6 15. O-O Nc4 16. Bf2 Bd7 17. Qe2 Nxd4 18. Nxd4 '
        'Nb2 19. Qe3 Rc8 20. Rac1 Qc4 21. f5 Qd3 22. Qe1 Bg5 23. Rc2 Rc4 '
        '24. h4 Bf4 25. Qb1 Rxc3 26. Rxc3 Qxc3 27. fxe6 fxe6 28. Ne2 Qxe5 '
        '29. Nxf4 Qxf4 30. Qc2 Qc4 31. Qd2 O-O 32. Bd4 Nd3 33. Qe3 Rxf1+ '
        '34. Bxf1 e5 35. Bxe5 Qxg4+ 36. Bg2 Bf5 37. Bg3 Be4 38. Kh2 h6 39. '
        'Bh3 Qd1 40. Bd6 Qc2+ 41. Kg3 Qxa2 42. Be6+ Kh8',
  ),
  FamousGame(
    id: 'gukesh-ding-3',
    title: 'Gukesh Strikes Back',
    white: 'Gukesh D',
    black: 'Ding Liren',
    year: 2024,
    event: 'World Championship, Singapore',
    result: '1-0',
    summary:
        'Gukesh\'s opening surprise costs Ding most of his clock, and the '
        'queenless middlegame goes White\'s way.',
    why:
        'Gukesh\'s first win in a world championship game, two days after '
        'losing game one.',
    moves:
        '1. d4 Nf6 2. Nf3 d5 3. c4 e6 4. cxd5 exd5 5. Nc3 c6 6. Qc2 g6 7. '
        'h3 Bf5 8. Qb3 Qb6 9. g4 Qxb3 10. axb3 Bc2 11. Bf4 h5 12. Rg1 hxg4 '
        '13. hxg4 Nbd7 14. Nd2 Rg8 15. g5 Nh5 16. Bh2 Rh8 17. f3 Ng7 18. '
        'Bg3 Rh5 19. e4 dxe4 20. fxe4 Ne6 21. Rc1 Nxd4 22. Bf2 Bg7 23. Ne2 '
        'Nxb3 24. Rxc2 Nxd2 25. Kxd2 Ne5 26. Nd4 Rd8 27. Ke2 Rh2 28. Bg2 a6 '
        '29. b3 Rd7 30. Rcc1 Ke7 31. Rcd1 Ke8 32. Bg3 Rh5 33. Nf3 Nxf3 34. '
        'Kxf3 Bd4 35. Rh1 Rxg5 36. Bh3 f5 37. Bf4 Rh5',
  ),
  FamousGame(
    id: 'gukesh-ding-11',
    title: 'Gukesh Takes the Lead',
    white: 'Gukesh D',
    black: 'Ding Liren',
    year: 2024,
    event: 'World Championship, Singapore',
    result: '1-0',
    summary:
        'A long think, a short clock, and Ding\'s queen move drops the '
        'knight on c6.',
    why: 'The first lead of the match, with three games to go.',
    moves:
        '1. Nf3 d5 2. c4 d4 3. b4 c5 4. e3 Nf6 5. a3 Bg4 6. exd4 cxd4 7. h3 '
        'Bxf3 8. Qxf3 Qc7 9. d3 a5 10. b5 Nbd7 11. g3 Nc5 12. Bg2 Nfd7 13. '
        'O-O Ne5 14. Qf4 Rd8 15. Rd1 g6 16. a4 h5 17. b6 Qd6 18. Ba3 Bh6 '
        '19. Bxc5 Qxc5 20. Qe4 Nc6 21. Na3 Rd7 22. Nc2 Qxb6 23. Rab1 Qc7 '
        '24. Rb5 O-O 25. Na1 Rb8 26. Nb3 e6 27. Nc5 Re7 28. Rdb1 Qc8 29. '
        'Qxc6',
  ),
  FamousGame(
    id: 'ding-gukesh-12',
    title: 'Ding Answers',
    white: 'Ding Liren',
    black: 'Gukesh D',
    year: 2024,
    event: 'World Championship, Singapore',
    result: '1-0',
    summary:
        'Ding responds at once with his best game of the match: a clean '
        'squeeze ending in a rook on g7.',
    why:
        'Back level the very next day. The match would go down to the last '
        'game.',
    moves:
        '1. c4 e6 2. g3 d5 3. Bg2 Nf6 4. Nf3 d4 5. O-O Nc6 6. e3 Be7 7. d3 '
        'dxe3 8. Bxe3 e5 9. Nc3 O-O 10. Re1 h6 11. a3 a5 12. h3 Be6 13. Kh2 '
        'Rb8 14. Qc2 Re8 15. Nb5 Bf5 16. Rad1 Nd7 17. Qd2 Bg6 18. d4 e4 19. '
        'Ng1 Nb6 20. Qc3 Bf6 21. Qc2 a4 22. Ne2 Bg5 23. Nf4 Bxf4 24. Bxf4 '
        'Rc8 25. Qc3 Nb8 26. d5 Qd7 27. d6 c5 28. Nc7 Rf8 29. Bxe4 Nc6 30. '
        'Bg2 Rcd8 31. Nd5 Nxd5 32. cxd5 Nb8 33. Qxc5 Rc8 34. Qd4 Na6 35. '
        'Re7 Qb5 36. d7 Rc4 37. Qe3 Rc2 38. Bd6 f6 39. Rxg7+',
  ),
  FamousGame(
    id: 'ding-gukesh-14',
    title: 'Gukesh Becomes Champion',
    white: 'Ding Liren',
    black: 'Gukesh D',
    year: 2024,
    event: 'World Championship, Singapore',
    result: '0-1',
    summary:
        'In a drawish ending Ding plays Rf2, a rook trade that loses. '
        'Gukesh wins the title.',
    why: 'At 18, Gukesh became the youngest world champion in history.',
    moves:
        '1. Nf3 d5 2. g3 c5 3. Bg2 Nc6 4. d4 e6 5. O-O cxd4 6. Nxd4 Nge7 7. '
        'c4 Nxd4 8. Qxd4 Nc6 9. Qd1 d4 10. e3 Bc5 11. exd4 Bxd4 12. Nc3 O-O '
        '13. Nb5 Bb6 14. b3 a6 15. Nc3 Bd4 16. Bb2 e5 17. Qd2 Be6 18. Nd5 '
        'b5 19. cxb5 axb5 20. Nf4 exf4 21. Bxc6 Bxb2 22. Qxb2 Rb8 23. Rfd1 '
        'Qb6 24. Bf3 fxg3 25. hxg3 b4 26. a4 bxa3 27. Rxa3 g6 28. Qd4 Qb5 '
        '29. b4 Qxb4 30. Qxb4 Rxb4 31. Ra8 Rxa8 32. Bxa8 g5 33. Bd5 Bf5 34. '
        'Rc1 Kg7 35. Rc7 Bg6 36. Rc4 Rb1+ 37. Kg2 Re1 38. Rb4 h5 39. Ra4 '
        'Re5 40. Bf3 Kh6 41. Kg1 Re6 42. Rc4 g4 43. Bd5 Rd6 44. Bb7 Kg5 45. '
        'f3 f5 46. fxg4 hxg4 47. Rb4 Bf7 48. Kf2 Rd2+ 49. Kg1 Kf6 50. Rb6+ '
        'Kg5 51. Rb4 Be6 52. Ra4 Rb2 53. Ba8 Kf6 54. Rf4 Ke5 55. Rf2 Rxf2 '
        '56. Kxf2 Bd5 57. Bxd5 Kxd5 58. Ke3 Ke5',
  ),
];

FamousGame? famousById(String id) =>
    famousGames.where((g) => g.id == id || 'famous-${g.id}' == id).firstOrNull;
