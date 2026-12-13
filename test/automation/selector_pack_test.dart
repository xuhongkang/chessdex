import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/selectors/selector_pack.dart';

void main() {
  test('SelectorPack parses lichess fixture JSON', () {
    const raw = '''
    {
      "version": 1,
      "platform": "lichess",
      "baseUrl": "https://lichess.org",
      "loginUrl": "https://lichess.org/login",
      "lobbyUrl": "https://lichess.org/",
      "selectors": {
        "usernameInput": "input#form3-username",
        "gameBoard": "cg-board"
      },
      "timeControls": [
        {"id": "3+2", "label": "3+2 Blitz", "minutes": 3, "increment": 2, "category": "blitz"}
      ]
    }
    ''';
    final pack = SelectorPack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    expect(pack.platform, 'lichess');
    expect(pack['usernameInput'], contains('form3-username'));
    expect(pack.timeControls.single.id, '3+2');
  });

  test('SelectorPack parses chesscom fixture JSON', () {
    const raw = '''
    {
      "version": 1,
      "platform": "chesscom",
      "baseUrl": "https://www.chess.com",
      "loginUrl": "https://www.chess.com/login",
      "lobbyUrl": "https://www.chess.com/play/online",
      "selectors": {
        "pieceNodes": ".piece",
        "moveList": ".move-list-component"
      },
      "timeControls": []
    }
    ''';
    final pack = SelectorPack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    expect(pack.platform, 'chesscom');
    expect(pack['pieceNodes'], '.piece');
  });
}
