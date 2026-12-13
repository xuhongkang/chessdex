@Tags(['manual'])
library;

import 'dart:io';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/engine/live_analysis.dart';
import 'package:chessdex/game/accuracy_watch.dart';
import 'package:chessdex/tactics/position_grade.dart';

/// Prints the accuracy letter after each of White's moves with a real
/// Stockfish. Run with: flutter test --tags manual test/manual
void main() {
  const bin = '/opt/homebrew/bin/stockfish';

  test('accuracy with Stockfish over a sample game', () async {
    final sans = [
      'e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'c3', 'Nf6', 'd3', 'd6', //
      'O-O', 'O-O', 'Re1', 'a6', 'Bb3', 'Ba7', 'h3', 'h6', 'Nbd2', 'Re8',
      'Nf1', 'Be6', 'Ng3', 'Qd7', 'Nh4', 'Bxb3', 'Qxb3', 'Na5', 'Qc2',
      'Nxe4', 'Nxe4', 'Qc6', 'Nf5', 'Qxe4', 'Rxe4', 'Kh7', 'Qd2', 'Kg8',
      'Qxh6', 'gxh6', 'Nxh6+', 'Kg7', 'Ng4', 'Rh8',
    ];
    final board = ch.Chess();
    final ucis = <String>[];
    for (final san in sans) {
      expect(board.move(san), isTrue, reason: san);
      final m = board.history.last.move;
      ucis.add('${m.fromAlgebraic}${m.toAlgebraic}');
    }

    final live = LiveAnalysis(connect: () => LiveAnalysis.process(bin));
    final watch = AccuracyWatch(live: live);
    live.addListener(watch.refresh);
    for (var n = 1; n <= ucis.length; n++) {
      watch.update(ucis.sublist(0, n), playerWhite: true, bookPlies: 6);
      live.watch(watch.fens.last);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final t = watch.tracker;
      if (n.isOdd && t != null) {
        // ignore: avoid_print
        print(
          '${(n + 1) ~/ 2}. ${sans[n - 1].padRight(6)} '
          '${PositionGrade.fromAccuracy(t.score).letter.padRight(2)} '
          'score ${t.score.toStringAsFixed(1)} '
          'recent ${t.form.toStringAsFixed(1)} game ${t.game.toStringAsFixed(1)}',
        );
      }
    }
    expect(watch.tracker, isNotNull);
    live.dispose();
  }, skip: !File(bin).existsSync());
}
