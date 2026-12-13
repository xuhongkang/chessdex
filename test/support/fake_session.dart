import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/engine/live_analysis.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/openings/opening_repository.dart';

/// In-memory store: no path_provider in unit tests.
class MemObjectivesStore extends ObjectivesStore {
  @override
  Future<void> load() async {}

  @override
  Future<void> save() async {}
}

/// Adapter whose event stream is driven by the test; records played moves.
class ScriptedAdapter implements ChessPlatformAdapter {
  ScriptedAdapter({this.platform = ChessPlatform.practice});

  @override
  final ChessPlatform platform;

  final controller = StreamController<MatchEvent>.broadcast();
  final played = <String>[];
  int resigns = 0;

  @override
  Stream<MatchEvent> events() => controller.stream;

  @override
  Future<void> playMove(String uci) async => played.add(uci);

  @override
  Future<void> resign() async => resigns++;

  @override
  List<TimeControlOption> timeControls() => const [
    TimeControlOption(
      id: 'unlimited',
      label: 'Unlimited',
      minutes: 0,
      increment: 0,
      category: 'unlimited',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class SessionHarness {
  SessionHarness._(this.session, this.adapter);

  final GameSession session;
  final ScriptedAdapter adapter;
  final _board = ch.Chess();
  final _san = <String>[];
  final _uci = <String>[];

  /// [book] loads the real opening book and plan tags from assets.
  static Future<SessionHarness> start({
    bool book = false,
    ChessPlatform platform = ChessPlatform.practice,
    LiveAnalysis? live,
  }) async {
    final adapter = ScriptedAdapter(platform: platform);
    final openings = OpeningRepository();
    if (book) await openings.initFromAssets();
    final session = GameSession(
      adapter: adapter,
      openings: openings,
      objectivesStore: MemObjectivesStore(),
      live: live,
    );
    await session.startListening();
    final h = SessionHarness._(session, adapter);
    await h.emit(const MatchFoundEvent(url: 'test://game'));
    return h;
  }

  Future<void> emit(MatchEvent e) async {
    adapter.controller.add(e);
    await pumpEventQueue();
  }

  /// Plays [sans] on the reference board and pushes one MovesEvent.
  Future<void> play(List<String> sans) async {
    for (final san in sans) {
      final ok = _board.move(san);
      expect(ok, isTrue, reason: 'illegal test move $san');
      final last = _board.history.last.move;
      final promo = last.promotion?.name ?? '';
      _uci.add('${last.fromAlgebraic}${last.toAlgebraic}$promo');
      _san.add(san);
    }
    await emit(
      MovesEvent(
        moves: List.of(_san),
        url: 'test://game',
        fen: _board.fen,
        uciMoves: List.of(_uci),
      ),
    );
  }

  Future<void> dispose() async {
    await adapter.controller.close();
  }
}
