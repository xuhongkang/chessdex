import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';

void main() {
  test('ChessPlatform ids are stable', () {
    expect(ChessPlatform.lichess.id, 'lichess');
    expect(ChessPlatform.chesscom.id, 'chesscom');
    expect(ChessPlatform.practice.id, 'practice');
    expect(ChessPlatform.lichess.displayName, 'Lichess');
    expect(ChessPlatform.practice.displayName, 'Practice');
    expect(ChessPlatform.practice.isPractice, isTrue);
  });
}
