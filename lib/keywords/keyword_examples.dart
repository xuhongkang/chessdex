// i18n: content

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/keywords/keyword_definition.dart';

/// A textbook position for every keyword, picked to show that idea (not
/// one stock opening for all of them). Shown in the database, and on the
/// game board when the live position has nothing to point at.
const keywordExamples = <String, KeywordBoardEffect>{
  'attack': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rnbq1rk1/pppnbppp/4p3/3pP3/3P3P/2NB1N2/PPP2PP1/R1BQK2R b KQ - 0 7',
    demoCaption: 'Greek gift (Greco, 1619): with h4 backing up Ng5, Bxh7+, Ng5+ and Qh5 throw three pieces at the king.',
    highlightSquares: {'h7', 'g8'},
    arrows: [
      BoardArrow(from: 'd3', to: 'h7', color: ArrowTone.threat),
      BoardArrow(from: 'f3', to: 'g5', color: ArrowTone.route),
      BoardArrow(from: 'd1', to: 'h5', color: ArrowTone.route),
    ],
  ),
  'defend': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '4k3/1R6/r7/4PK2/8/8/8/8 b - - 0 1',
    demoCaption: 'Philidor defense: Black\'s rook holds the 6th rank so White\'s king can\'t come forward. If the pawn reaches e6, the rook checks from behind.',
    highlightSquares: {'a6', 'b6', 'c6', 'd6', 'e6', 'f6', 'g6', 'h6'},
    arrows: [
      BoardArrow(from: 'a6', to: 'f6', color: ArrowTone.plan),
      BoardArrow(from: 'f5', to: 'f6', color: ArrowTone.threat),
    ],
  ),
  'strategic': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r1bqrnk1/pp2bppp/2p2n2/3p2B1/3P4/2NBPN2/PPQ2PPP/1R3RK1 b - - 9 11',
    demoCaption: 'Minority attack: b4–b5 trades into a weak c6 pawn that Black must guard for the rest of the game.',
    highlightSquares: {'c6'},
    arrows: [
      BoardArrow(from: 'b2', to: 'b4', color: ArrowTone.route),
      BoardArrow(from: 'b4', to: 'b5', color: ArrowTone.route),
      BoardArrow(from: 'b5', to: 'c6', color: ArrowTone.threat),
    ],
  ),
  'open': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rn1q1rk1/ppp2ppp/3b1n2/3p2B1/3P2b1/3B1N2/PPP2PPP/RN1Q1RK1 w - - 8 8',
    demoCaption: 'Exchange French: the e-file is open and the diagonals are clear. Rooks and bishops love it.',
    highlightSquares: {'e1', 'e2', 'e3', 'e4', 'e5', 'e6', 'e7', 'e8'},
    arrows: [
      BoardArrow(from: 'f1', to: 'e1', color: ArrowTone.route),
      BoardArrow(from: 'd3', to: 'h7', color: ArrowTone.threat),
      BoardArrow(from: 'd6', to: 'h2', color: ArrowTone.threat),
    ],
  ),
  'closed': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R b KQkq - 2 5',
    demoCaption: 'French Advance: the center is locked. Black hits the chain at its base with c5 and f6.',
    highlightSquares: {'d4', 'e5', 'd5', 'e6'},
    arrows: [
      BoardArrow(from: 'c5', to: 'd4', color: ArrowTone.threat),
      BoardArrow(from: 'f7', to: 'f6', color: ArrowTone.plan),
      BoardArrow(from: 'f6', to: 'e5', color: ArrowTone.threat),
    ],
  ),
  'semi-open': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqkb1r/1p2pppp/p2p1n2/8/3NP3/2N5/PPP2PPP/R1BQKB1R w KQkq - 0 6',
    demoCaption: 'Najdorf Sicilian: Black owns the half-open c-file, White the half-open d-file.',
    highlightSquares: {
      'c1',
      'c2',
      'c3',
      'c4',
      'c5',
      'c6',
      'c7',
      'c8',
      'd1',
      'd2',
      'd3',
      'd4',
      'd5',
      'd6',
      'd7',
      'd8',
    },
    arrows: [
      BoardArrow(from: 'd8', to: 'c7', color: ArrowTone.route),
      BoardArrow(from: 'c7', to: 'c3', color: ArrowTone.threat),
      BoardArrow(from: 'd1', to: 'd3', color: ArrowTone.route),
    ],
  ),
  'bishop': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbq1rk1/ppp1bppp/4pn2/8/2pP4/5NP1/PP2PPBP/RNBQ1RK1 w - - 0 7',
    demoCaption: 'Catalan: once the f3 knight jumps away, the g2 bishop rakes the long diagonal all the way to a8.',
    highlightSquares: {'g2', 'b7', 'a8'},
    arrows: [
      BoardArrow(from: 'f3', to: 'e5', color: ArrowTone.route),
      BoardArrow(from: 'g2', to: 'b7', color: ArrowTone.threat),
    ],
  ),
  'knight': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r3k3/ppp2ppp/8/3N4/8/8/PPP2PPP/4K3 w - - 0 1',
    demoCaption: 'Knights jump: Nc7+ checks the king and hits the a8 rook at once. A fork.',
    highlightSquares: {'c7'},
    arrows: [
      BoardArrow(from: 'd5', to: 'c7', color: ArrowTone.route),
      BoardArrow(from: 'c7', to: 'e8', color: ArrowTone.threat),
      BoardArrow(from: 'c7', to: 'a8', color: ArrowTone.threat),
    ],
  ),
  'rook': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r7/6k1/8/P7/8/8/6K1/R7 w - - 0 1',
    demoCaption: 'Tarrasch: rooks belong behind passed pawns. White\'s rook pushes the a-pawn; Black\'s rook in front is stuck.',
    highlightSquares: {'a1', 'a8'},
    arrows: [
      BoardArrow(from: 'a1', to: 'a4', color: ArrowTone.plan),
      BoardArrow(from: 'a5', to: 'a7', color: ArrowTone.route),
    ],
  ),
  'queen': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r1bq1rk1/pp3ppp/2nbpn2/2pp4/3P4/2PBPN2/PPQN1PPP/R1B2RK1 b - - 6 8',
    demoCaption: 'Queen behind bishop: the c2–h7 battery aims at h7. Only the f6 knight guards it; kick that knight and h7 falls.',
    highlightSquares: {'c2', 'd3', 'h7'},
    arrows: [BoardArrow(from: 'c2', to: 'h7', color: ArrowTone.threat)],
  ),
  'heavy': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '2r3k1/ppq2ppp/8/8/8/4Q3/PP1R1PPP/3R2K1 w - - 0 1',
    demoCaption: 'Doubled rooks and a queen: the heavy pieces team up on the open d-file to break into the 7th rank.',
    highlightSquares: {'d1', 'd2', 'e3'},
    arrows: [
      BoardArrow(from: 'd2', to: 'd7', color: ArrowTone.threat),
      BoardArrow(from: 'e3', to: 'a7', color: ArrowTone.threat),
    ],
  ),
  'minor': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqk2r/pppp1ppp/4pn2/8/2PP4/P1P5/4PPPP/R1BQKBNR b KQkq - 0 5',
    demoCaption: 'Nimzo-Indian: White has the bishop pair; Black\'s knights aim at the doubled c-pawns.',
    highlightSquares: {'c1', 'f1', 'b8', 'f6'},
    arrows: [
      BoardArrow(from: 'b8', to: 'c6', color: ArrowTone.route),
      BoardArrow(from: 'c6', to: 'a5', color: ArrowTone.route),
      BoardArrow(from: 'a5', to: 'c4', color: ArrowTone.threat),
    ],
  ),
  'piece': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    demoCaption: 'Each side starts with 16 units: 8 pawns, 2 knights, 2 bishops, 2 rooks, a queen and a king.',
    highlightSquares: {'b1', 'c1', 'd1', 'f1', 'g1', 'a1', 'h1'},
    arrows: [
      BoardArrow(from: 'g1', to: 'f3', color: ArrowTone.route),
      BoardArrow(from: 'b1', to: 'c3', color: ArrowTone.route),
    ],
  ),
  'pawn': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/1P6/8/8/8/8/5k2/K7 w - - 0 1',
    demoCaption: 'Pawns only go forward, but reach the last rank and they become a queen.',
    highlightSquares: {'b8'},
    arrows: [BoardArrow(from: 'b7', to: 'b8', color: ArrowTone.route)],
  ),
  'king': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/8/4k3/8/4K3/4P3/8/8 b - - 0 1',
    demoCaption: 'Opposition: the kings face off and Black has to give way. White\'s king then walks in ahead of its pawn.',
    highlightSquares: {'e4', 'e6'},
    arrows: [
      BoardArrow(from: 'e4', to: 'd5', color: ArrowTone.route),
      BoardArrow(from: 'e4', to: 'f5', color: ArrowTone.route),
    ],
  ),
  'castle': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r2qkb1r/pp1n1pp1/2p1pn1p/7P/3P4/3Q1NN1/PPPB1PP1/R3K2R w KQkq - 2 12',
    demoCaption: 'Castling long: one move puts the king on c1 and the rook on d1, already in the center.',
    highlightSquares: {'e1', 'c1', 'a1', 'd1'},
    arrows: [
      BoardArrow(from: 'e1', to: 'c1', color: ArrowTone.route),
      BoardArrow(from: 'a1', to: 'd1', color: ArrowTone.route),
    ],
  ),
  'safety': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '3r2k1/5ppp/8/8/8/8/5PPP/6K1 w - - 0 1',
    demoCaption: 'Back rank: White\'s king has no escape square, so Rd1 by Black would be mate. h3 (luft) fixes it.',
    highlightSquares: {'g1', 'd1'},
    arrows: [
      BoardArrow(from: 'd8', to: 'd1', color: ArrowTone.threat),
      BoardArrow(from: 'h2', to: 'h3', color: ArrowTone.plan),
    ],
  ),
  'center': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqk2r/ppp1ppbp/6p1/8/3PP3/2P5/P4PPP/R1BQKBNR w KQkq - 1 7',
    demoCaption: 'Grünfeld: White builds a big center; Black hits d4 with the g7 bishop and c5.',
    highlightSquares: {'d4', 'e4', 'd5', 'e5'},
    arrows: [
      BoardArrow(from: 'g7', to: 'd4', color: ArrowTone.threat),
      BoardArrow(from: 'c7', to: 'c5', color: ArrowTone.plan),
      BoardArrow(from: 'c5', to: 'd4', color: ArrowTone.threat),
    ],
  ),
  'outpost': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r1bqkb1r/5p1p/p1np1p2/1p2p3/4P3/N1N5/PPP2PPP/R2QKB1R w KQkq - 0 10',
    demoCaption: 'Sveshnikov: no black pawn can ever attack d5. White parks a knight there and brings the other one round.',
    highlightSquares: {'d5'},
    arrows: [
      BoardArrow(from: 'c3', to: 'd5', color: ArrowTone.route),
      BoardArrow(from: 'a3', to: 'c2', color: ArrowTone.route),
      BoardArrow(from: 'c2', to: 'e3', color: ArrowTone.route),
    ],
  ),
  'file': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '2r2rk1/pp3ppp/4p3/8/3P4/8/PP3PPP/2R2RK1 w - - 0 1',
    demoCaption: 'The c-file is the only open file. Whoever owns it gets a rook to the 7th.',
    highlightSquares: {'c1', 'c2', 'c3', 'c4', 'c5', 'c6', 'c7', 'c8'},
    arrows: [
      BoardArrow(from: 'c1', to: 'c7', color: ArrowTone.threat),
      BoardArrow(from: 'c8', to: 'c2', color: ArrowTone.threat),
    ],
  ),
  'rank': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '6k1/pR3ppp/8/8/8/8/5PPP/6K1 w - - 0 1',
    demoCaption: 'Rook on the 7th (Nimzowitsch): it eats pawns from the side and keeps the king stuck on the back rank.',
    highlightSquares: {'a7', 'b7', 'c7', 'd7', 'e7', 'f7', 'g7', 'h7'},
    arrows: [
      BoardArrow(from: 'b7', to: 'a7', color: ArrowTone.threat),
      BoardArrow(from: 'b7', to: 'f7', color: ArrowTone.threat),
    ],
  ),
  'develop': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rnbqkb1r/ppp2ppp/4pn2/3p2B1/2PP4/2N5/PP2PPPP/R2QKBNR b KQkq - 3 4',
    demoCaption: 'QGD: White has three pieces out. Black answers with Be7, O-O and Nbd7. Every piece gets a job first.',
    highlightSquares: {'f8', 'b8', 'e8'},
    arrows: [
      BoardArrow(from: 'f8', to: 'e7', color: ArrowTone.route),
      BoardArrow(from: 'b8', to: 'd7', color: ArrowTone.route),
      BoardArrow(from: 'e8', to: 'g8', color: ArrowTone.route),
    ],
  ),
  'trade': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rn1qkbnr/pp2pppp/2p5/3pPb2/3P4/3B4/PPP2PPP/RNBQK1NR b KQkq - 2 4',
    demoCaption: 'Caro-Kann Advance: Black\'s bishop got out before e6. When White offers Bd3, Black trades it gladly.',
    highlightSquares: {'f5', 'd3'},
    arrows: [
      BoardArrow(from: 'f5', to: 'd3', color: ArrowTone.threat),
      BoardArrow(from: 'e7', to: 'e6', color: ArrowTone.plan),
    ],
  ),
  'liquidate': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '3r2k1/5ppp/8/8/8/8/5PPP/3RR1K1 w - - 0 1',
    demoCaption: 'Up a rook: Rxd8+ swaps the last rook off, and the rook that is left wins easily.',
    highlightSquares: {'d1', 'd8'},
    arrows: [BoardArrow(from: 'd1', to: 'd8', color: ArrowTone.plan)],
  ),
  'material': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '6k1/5ppp/8/8/8/2b5/5PPP/3R2K1 w - - 0 1',
    demoCaption: 'Count it: rook (5) against bishop (3). White is up the exchange, two points.',
    highlightSquares: {'d1', 'c3'},
    arrows: [BoardArrow(from: 'd1', to: 'd8', color: ArrowTone.plan)],
  ),
  'gambit': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqkbnr/pppp1ppp/8/4p3/4PP2/8/PPPP2PP/RNBQKBNR b KQkq - 0 2',
    demoCaption: 'King\'s Gambit: White offers the f-pawn to open the f-file and speed up development.',
    highlightSquares: {'f4'},
    arrows: [
      BoardArrow(from: 'e5', to: 'f4', color: ArrowTone.threat),
      BoardArrow(from: 'f1', to: 'c4', color: ArrowTone.plan),
      BoardArrow(from: 'g1', to: 'f3', color: ArrowTone.plan),
    ],
  ),
  'trap': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rn1qkbnr/ppp2p1p/3p2p1/4N3/2B1P1b1/2N5/PPPP1PPP/R1BQK2R b KQkq - 0 5',
    demoCaption: 'Légal\'s trap: the queen is bait. If Black takes with Bxd1?, Bxf7+ Ke7 Nd5 is mate.',
    highlightSquares: {'d1', 'f7', 'd5'},
    arrows: [
      BoardArrow(from: 'g4', to: 'd1', color: ArrowTone.threat),
      BoardArrow(from: 'c4', to: 'f7', color: ArrowTone.threat),
      BoardArrow(from: 'c3', to: 'd5', color: ArrowTone.route),
    ],
  ),
  'storm': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r1bq1rk1/pp2ppbp/2np1np1/8/3NP3/2N1BP2/PPPQ2PP/2KR1B1R b - - 4 9',
    demoCaption: 'Opposite castling in the Dragon: White storms g4–h5 at g8, Black races b5–a5 at c1. Fastest wins.',
    highlightSquares: {'g8', 'c1'},
    arrows: [
      BoardArrow(from: 'h2', to: 'h5', color: ArrowTone.route),
      BoardArrow(from: 'g2', to: 'g4', color: ArrowTone.route),
      BoardArrow(from: 'b7', to: 'b5', color: ArrowTone.route),
      BoardArrow(from: 'a7', to: 'a5', color: ArrowTone.route),
    ],
  ),
  'maneuver': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'r1bq1rk1/ppp1npbp/3p1np1/3Pp3/2P1P3/2N5/PP2BPPP/R1BQNRK1 b - - 2 9',
    demoCaption: 'King\'s Indian: with the center locked, White reroutes Ne1–d3 toward c5; Black\'s knight heads for f4 via g6.',
    highlightSquares: {'e1', 'd3'},
    arrows: [
      BoardArrow(from: 'e1', to: 'd3', color: ArrowTone.route),
      BoardArrow(from: 'd3', to: 'c5', color: ArrowTone.route),
      BoardArrow(from: 'e7', to: 'g6', color: ArrowTone.route),
    ],
  ),
  'advantage': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/5kpp/8/8/P7/8/5KPP/8 w - - 0 1',
    demoCaption: 'A lasting edge: the outside a-pawn drags Black\'s king away, then White\'s king eats the kingside.',
    highlightSquares: {'a4'},
    arrows: [
      BoardArrow(from: 'a4', to: 'a8', color: ArrowTone.route),
      BoardArrow(from: 'f2', to: 'f3', color: ArrowTone.plan),
    ],
  ),
  'weak': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r1bq1rk1/pp2bppp/2n1p3/3n4/3P4/2NB1N2/PP3PPP/R1BQ1RK1 w - - 3 10',
    demoCaption: 'Isolated queen pawn: no pawn can ever defend d4. Black blockades it on d5 (Nimzowitsch) and piles on.',
    highlightSquares: {'d4'},
    arrows: [
      BoardArrow(from: 'c6', to: 'd4', color: ArrowTone.threat),
      BoardArrow(from: 'e7', to: 'f6', color: ArrowTone.route),
      BoardArrow(from: 'f6', to: 'd4', color: ArrowTone.threat),
    ],
  ),
  'opening': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
    demoCaption: '1.e4 c5: Black fights for d4 from the side. Both sides now race to develop and castle.',
    highlightSquares: {'d4', 'e4', 'c5'},
    arrows: [
      BoardArrow(from: 'c5', to: 'd4', color: ArrowTone.threat),
      BoardArrow(from: 'g1', to: 'f3', color: ArrowTone.plan),
      BoardArrow(from: 'd2', to: 'd4', color: ArrowTone.plan),
    ],
  ),
  'middlegame': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rn1q1rk1/pbppbppp/1p2p3/8/2PPn3/2N2NP1/PP2PPBP/R1BQ1RK1 w - - 7 8',
    demoCaption: 'Queen\'s Indian middlegame: both plans meet on e4. Count the attackers and defenders before you trade.',
    highlightSquares: {'e4'},
    arrows: [
      BoardArrow(from: 'b7', to: 'e4', color: ArrowTone.plan),
      BoardArrow(from: 'c3', to: 'e4', color: ArrowTone.threat),
      BoardArrow(from: 'd1', to: 'c2', color: ArrowTone.route),
    ],
  ),
  'endgame': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '3K4/3P1k2/8/8/8/8/2r5/4R3 w - - 0 1',
    demoCaption: 'Lucena: Rf1+ pushes the king away, then Rf4 builds a bridge to block the checks. The pawn queens.',
    highlightSquares: {'d8', 'd7'},
    arrows: [
      BoardArrow(from: 'e1', to: 'f1', color: ArrowTone.threat),
      BoardArrow(from: 'f1', to: 'f4', color: ArrowTone.plan),
    ],
  ),
  'tempo': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'rnb1kbnr/ppp1pppp/8/3q4/8/2N5/PPPP1PPP/R1BQKBNR b KQkq - 1 3',
    demoCaption: 'Tempo: Nc3 develops and hits the queen, so Black spends another move on her.',
    highlightSquares: {'d5'},
    arrows: [BoardArrow(from: 'c3', to: 'd5', color: ArrowTone.threat)],
  ),
  'initiative': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r1bq1b1r/ppp3pp/2n1k3/3np3/2B5/2N2Q2/PPPP1PPP/R1B1K2R b KQ - 3 8',
    demoCaption: 'Fried Liver: every White move is a threat on the pinned d5 knight. Black can only react. That\'s the initiative.',
    highlightSquares: {'e6', 'd5'},
    arrows: [
      BoardArrow(from: 'c3', to: 'd5', color: ArrowTone.threat),
      BoardArrow(from: 'f3', to: 'd5', color: ArrowTone.threat),
      BoardArrow(from: 'c4', to: 'd5', color: ArrowTone.threat),
    ],
  ),
  'space': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen:
        'rnbq1rk1/ppp1ppbp/3p1np1/8/3PPP2/2N2N2/PPP3PP/R1BQKB1R w KQ - 3 6',
    demoCaption: 'Austrian Attack: pawns on d4, e4 and f4 grab space. e5 next kicks Black\'s knight and cramps the whole kingside.',
    highlightSquares: {'c5', 'd5', 'e5', 'f5', 'g5'},
    arrows: [
      BoardArrow(from: 'e4', to: 'e5', color: ArrowTone.plan),
      BoardArrow(from: 'e5', to: 'f6', color: ArrowTone.threat),
    ],
  ),
  'structure': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: 'r1bq1rk1/pp2ppbp/2np1np1/8/2PNP3/2N1B3/PP2BPPP/R2Q1RK1 b - - 1 9',
    demoCaption: 'Maróczy Bind: pawns on c4 and e4 clamp d5. The structure sets the plans: White squeezes, Black looks for b5 or f5.',
    highlightSquares: {'c4', 'e4', 'd5'},
    arrows: [
      BoardArrow(from: 'b7', to: 'b5', color: ArrowTone.plan),
      BoardArrow(from: 'f6', to: 'd7', color: ArrowTone.route),
      BoardArrow(from: 'f7', to: 'f5', color: ArrowTone.plan),
    ],
  ),
  'connected': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '3r1rk1/pp3ppp/8/8/8/8/PP3PPP/3RR1K1 w - - 0 1',
    demoCaption: 'Connected rooks: nothing stands between them, so each one guards the other.',
    highlightSquares: {'d1', 'e1', 'd8', 'f8'},
  ),
  'passed': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/6k1/1PP5/8/8/8/r7/6K1 w - - 0 1',
    demoCaption: 'Connected passed pawns protect each other. On the 6th rank they can beat a rook.',
    highlightSquares: {'b6', 'c6'},
    arrows: [
      BoardArrow(from: 'b6', to: 'b8', color: ArrowTone.route),
      BoardArrow(from: 'c6', to: 'c8', color: ArrowTone.route),
    ],
  ),
  'counterplay': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '6k1/5ppp/8/8/1P6/8/r4PPP/1R4K1 w - - 0 30',
    demoCaption: 'Counterplay: White has the passed b-pawn, but Black\'s rook on the 2nd rank hits f2 and must be answered first.',
    highlightSquares: {'f2', 'b4'},
    arrows: [BoardArrow(from: 'a2', to: 'f2', color: ArrowTone.threat)],
  ),
  'island': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '4k3/pp3ppp/4p3/8/3P4/8/PP3PPP/4K3 w - - 0 30',
    demoCaption: 'Pawn islands: White has three (a-b, d, f-h), Black two. The lone d-pawn needs a piece to guard it.',
    highlightSquares: {'d4'},
  ),
  'zugzwang': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/8/8/3k4/2pP4/2K5/8/8 w - - 0 50',
    demoCaption: 'Mutual zugzwang: whichever king must move steps away from its pawn, and the other king takes it.',
    highlightSquares: {'c4', 'd4'},
  ),
  'opposition': KeywordBoardEffect(
    mode: KeywordBoardMode.demo,
    demoFen: '8/8/8/4k3/8/4K3/4P3/8 w - - 0 50',
    demoCaption: 'Opposition: the kings face each other with one square between. White is to move, so Black holds it and White\'s king must give way.',
    highlightSquares: {'e3', 'e5'},
  ),
};
