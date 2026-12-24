import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/scouting/scouted_game.dart';

/// What each club regular plays as Black, so they open the same way every
/// game the way real people do. Beginners and the robot have none: they
/// make it up as they go.
const practiceRepertoires = <PracticeOpponent, List<String>>{
  PracticeOpponent.bea: ['e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6', 'd4 d5 c4 e6 Nc3 Nf6'],
  PracticeOpponent.okafor: [
    'e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6',
    'd4 d5 c4 e6 Nc3 Nf6 Bg5 Be7',
  ],
  PracticeOpponent.nadia: [
    'e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 g6',
    'd4 Nf6 c4 g6 Nc3 Bg7 e4 d6',
  ],
  PracticeOpponent.marcus: [
    'e4 e6 d4 d5 Nc3 Nf6',
    'd4 d5 c4 e6 Nc3 Nf6 Bg5 Be7',
  ],
  PracticeOpponent.zeke: ['e4 d5 exd5 Qxd5 Nc3 Qa5', 'd4 d5 c4 c6 Nf3 Nf6'],
  PracticeOpponent.tony: ['e4 e5 Nf3 d6 d4 exd4', 'd4 d5 c4 dxc4 e3 Nf6'],
  PracticeOpponent.hoffmann: [
    'e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5',
    'd4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4',
  ],
  PracticeOpponent.benny: [
    'e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 e5',
    'd4 g6 c4 Bg7 Nc3 d6',
  ],
  PracticeOpponent.ingrid: [
    'e4 e5 Nf3 Nc6 Bb5 Nf6 O-O Nxe4',
    'd4 Nf6 c4 e6 Nc3 Bb4',
  ],
  PracticeOpponent.professor: [
    'e4 e6 d4 d5 Nc3 Bb4 e5 c5',
    'd4 f5 c4 Nf6 g3 e6',
  ],
  PracticeOpponent.lupe: [
    'e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7',
    'd4 d5 c4 e6 Nf3 Nf6',
  ],
  PracticeOpponent.rahul: [
    'e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6',
    'd4 Nf6 c4 e6 Nf3 b6',
  ],
  PracticeOpponent.tomasz: [
    'e4 c5 Nf3 e6 d4 cxd4 Nxd4 Nc6',
    'd4 Nf6 c4 g6 Nc3 d5',
  ],
  PracticeOpponent.meilin: [
    'e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6',
    'd4 Nf6 c4 e6 Nc3 Bb4',
  ],
  PracticeOpponent.lucas: [
    'e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 Nf6 Nc3 e5',
    'd4 Nf6 c4 c5 d5 b5',
  ],
  PracticeOpponent.sofia: [
    'e4 e5 Nf3 Nc6 Bb5 Nf6 O-O Nxe4',
    'd4 Nf6 c4 e6 Nc3 Bb4 e3 O-O',
  ],
  PracticeOpponent.kofi: [
    'e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6',
    'e4 c6 d4 d5',
    'd4 Nf6 c4 e6 Nf3 d5',
  ],
};

final _trees = <PracticeOpponent, OpeningTree?>{};

/// [o]'s Black repertoire; null for opponents without one.
OpeningTree? repertoireOf(PracticeOpponent o) => _trees.putIfAbsent(o, () {
  final lines = practiceRepertoires[o];
  if (lines == null) return null;
  return OpeningTree.fromLines([
    for (final l in lines) uciFromSan(l.split(' '), limit: 99),
  ], white: false);
});
