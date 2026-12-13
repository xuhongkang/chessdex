import 'package:chessdex/openings/opening_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late OpeningRepository repo;

  setUpAll(() async {
    repo = OpeningRepository();
    await repo.initFromAssets();
  });

  const benoni = ['d2d4', 'c7c5'];
  const benoniTrap = [
    'd2d4', 'c7c5', 'd4c5', 'e7e6', 'b2b4', 'a7a5', 'c2c3', 'a5b4', //
  ];

  test('the Old Benoni lists the moves masters play, most common first', () {
    final cards = repo.nextMoves(benoni);
    expect(cards.first.uci, 'd4d5');
    expect(cards.map((c) => c.uci), containsAll(['d4d5', 'd4c5', 'e2e3']));
    expect(cards.first.name, contains('Benoni'));
  });

  test('a known trap move is red and not book; its punisher leads', () {
    final trap = repo.nextMoves(benoniTrap).firstWhere((c) => c.uci == 'c3b4');
    expect(trap.isMistake, isTrue);
    expect(trap.isBook, isFalse);
    expect(trap.trap!.name, contains('Old Benoni'));
    expect(trap.trap!.forSide, 'white');

    final punish = repo.nextMoves([...benoniTrap, 'c3b4']).first;
    expect(punish.uci, 'd8f6');
    expect(punish.isPunish, isTrue);
    expect(punish.isBook, isTrue);
    expect(repo.trapFor([...benoniTrap, 'c3b4'])?.name, contains('Old Benoni'));
  });

  test("Legal's Mate: taking the queen is the trap, Bxf7+ springs it", () {
    const line = [
      'e2e4', 'e7e5', 'g1f3', 'd7d6', 'f1c4', 'c8g4', 'b1c3', 'g7g6', //
      'f3e5',
    ];
    final grab = repo.nextMoves(line).firstWhere((c) => c.uci == 'g4d1');
    expect(grab.isMistake, isTrue);
    final cards = repo.nextMoves([...line, 'g4d1']);
    expect(cards.first.uci, 'c4f7');
    expect(cards.first.isPunish, isTrue);
  });

  test('transpositions share the book', () {
    Set<String> moves(List<String> uci) =>
        repo.nextMoves(uci).map((c) => c.uci).toSet();
    final viaD4 = moves(['d2d4', 'd7d5', 'g1f3']);
    final viaNf3 = moves(['g1f3', 'd7d5', 'd2d4']);
    expect(viaD4, isNotEmpty);
    expect(viaNf3, viaD4);
  });

  test('rare named sidelines drop out unless starred', () {
    final afterE5 = repo.nextMoves(['e2e4', 'e7e5']).map((c) => c.uci);
    expect(afterE5, isNot(contains('a2a3')));
    final starred = repo.nextMoves(
      ['e2e4', 'e7e5'],
      starred: {'e2e4 e7e5 d1h5'},
    );
    expect(starred.first.uci, 'd1h5');
  });
}
