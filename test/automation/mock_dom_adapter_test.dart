import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/engine/chess_engine.dart';
import 'package:chessdex/engine/practice_difficulty.dart';

class _ScriptedEngine implements ChessEngine {
  @override
  Future<void> start() async {}

  @override
  Future<void> setDifficulty(PracticeDifficulty difficulty, {int? elo}) async {}

  @override
  Future<String> bestMove({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    Duration? moveTime,
  }) async {
    final board = ch.Chess();
    board.load(fen);
    final legal = board.moves({'verbose': true});
    expect(legal, isNotEmpty);
    final m = legal.first as Map;
    final promo = m['promotion']?.toString() ?? '';
    return '${m['from']}${m['to']}$promo';
  }

  @override
  Future<void> cancelSearch() async {}

  @override
  Future<void> dispose() async {}
}

class _HangingEngine implements ChessEngine {
  final _cancelled = Completer<void>();

  @override
  Future<void> start() async {}

  @override
  Future<void> setDifficulty(PracticeDifficulty difficulty, {int? elo}) async {}

  @override
  Future<String> bestMove({
    required String fen,
    required List<String> uciMoves,
    required PracticeDifficulty difficulty,
    Duration? moveTime,
  }) async {
    await Future.any([
      Future<void>.delayed(const Duration(days: 1)),
      _cancelled.future,
    ]);
    throw StateError('search cancelled');
  }

  @override
  Future<void> cancelSearch() async {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  test('engine hang still produces an opponent reply', () async {
    final adapter = MockDomAdapter(
      engine: _HangingEngine(),
      replyDelay: Duration.zero,
    );
    addTearDown(adapter.dispose);
    // Shortest moveTime among presets → watchdog fires sooner.
    adapter.setDifficulty(PracticeDifficulty.rating250);

    final events = <MatchEvent>[];
    final sub = adapter.events().listen(events.add);
    addTearDown(sub.cancel);

    final tc = adapter.timeControls().firstWhere((t) => t.id == 'unlimited');
    await adapter.seek(tc);

    final reply = Completer<void>();
    final waitSub = adapter.events().listen((e) {
      if (e is MovesEvent && e.moves.length >= 2 && !reply.isCompleted) {
        reply.complete();
      }
    });
    addTearDown(waitSub.cancel);

    await adapter.playMove('e2e4');
    await reply.future.timeout(const Duration(seconds: 15));

    expect(events.whereType<OpponentThinkingEvent>().last.thinking, isFalse);
    expect(
      events.whereType<MovesEvent>().last.moves.length,
      greaterThanOrEqualTo(2),
    );
  });

  test('practice seek finds a match and engine replies', () async {
    final adapter = MockDomAdapter(
      engine: _ScriptedEngine(),
      replyDelay: Duration.zero,
    );
    addTearDown(adapter.dispose);
    adapter.setDifficulty(PracticeDifficulty.beginner);

    final events = <MatchEvent>[];
    final sub = adapter.events().listen(events.add);
    addTearDown(sub.cancel);

    final tc = adapter.timeControls().firstWhere((t) => t.id == 'unlimited');
    await adapter.seek(tc);

    expect(events.whereType<SearchingEvent>(), isNotEmpty);
    expect(events.whereType<MatchFoundEvent>(), isNotEmpty);
    expect(events.whereType<ClocksEvent>().last.white, '∞');

    final reply = Completer<void>();
    final waitSub = adapter.events().listen((e) {
      if (e is MovesEvent && e.moves.length >= 2 && !reply.isCompleted) {
        reply.complete();
      }
    });
    addTearDown(waitSub.cancel);

    await adapter.playMove('e2e4');
    await reply.future.timeout(const Duration(seconds: 2));

    final movesEvents = events.whereType<MovesEvent>().toList();
    expect(movesEvents, isNotEmpty);
    expect(movesEvents.last.moves.length, greaterThanOrEqualTo(2));
    expect(events.whereType<OpponentThinkingEvent>(), isNotEmpty);

    await adapter.resign();
    expect(events.whereType<GameOverEvent>(), isNotEmpty);
  });
}
