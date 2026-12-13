import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/chess_board.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

import '../support/fake_session.dart';

const double _side = 400;
const double _cell = _side / 8;

/// Global center of [sq] with white at the bottom.
Offset _center(WidgetTester tester, String sq) {
  final origin = tester.getTopLeft(find.byType(ChessBoardView));
  final file = sq.codeUnitAt(0) - 'a'.codeUnitAt(0);
  final rank = int.parse(sq[1]);
  return origin + Offset((file + 0.5) * _cell, (8 - rank + 0.5) * _cell);
}

void main() {
  late List<FeedbackIntent> heard;

  setUp(() {
    heard = [];
    FeedbackSystem.instance.debugSink = heard.add;
  });
  tearDown(() => FeedbackSystem.instance.debugSink = null);

  Future<SessionHarness> pumpBoard(WidgetTester tester) async {
    final h = (await tester.runAsync(SessionHarness.start))!;
    addTearDown(() => tester.runAsync(h.dispose));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.square(
            dimension: _side,
            child: ChessBoardView(session: h.session),
          ),
        ),
      ),
    );
    await tester.pump();
    return h;
  }

  testWidgets('tap selects, tap target plays the move', (tester) async {
    final h = await pumpBoard(tester);

    await tester.tapAt(_center(tester, 'e2'));
    await tester.pump();
    expect(h.session.selectedSquare, 'e2');
    expect(h.session.legalTargets, {'e3', 'e4'});

    await tester.tapAt(_center(tester, 'e4'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.adapter.played, ['e2e4']);
    expect(h.session.selectedSquare, isNull);
  });

  testWidgets('drag and drop plays the move', (tester) async {
    final h = await pumpBoard(tester);

    final g = await tester.startGesture(_center(tester, 'g1'));
    await tester.pump();
    await g.moveTo(_center(tester, 'g1') + const Offset(10, -10));
    await tester.pump();
    await g.moveTo(_center(tester, 'f3'));
    await tester.pump();
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect(h.adapter.played, ['g1f3']);
  });

  testWidgets('dropping on an illegal square is refused', (tester) async {
    final h = await pumpBoard(tester);

    final g = await tester.startGesture(_center(tester, 'e2'));
    await tester.pump();
    await g.moveTo(_center(tester, 'e5'));
    await tester.pump();
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect(h.adapter.played, isEmpty);
    expect(heard, contains(FeedbackIntent.illegal));
  });

  testWidgets('right-click toggles a highlight, right-drag draws an arrow', (
    tester,
  ) async {
    final h = await pumpBoard(tester);

    await tester.tapAt(_center(tester, 'd4'), buttons: kSecondaryButton);
    await tester.pump();
    expect(h.session.highlights, {'d4'});

    final g = await tester.startGesture(
      _center(tester, 'e2'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await g.moveTo(_center(tester, 'e4'));
    await tester.pump();
    await g.up();
    await tester.pump();

    expect(h.session.arrows, hasLength(1));
    expect(h.session.arrows.single.from, 'e2');
    expect(h.session.arrows.single.to, 'e4');
    expect(h.adapter.played, isEmpty);
  });
}
