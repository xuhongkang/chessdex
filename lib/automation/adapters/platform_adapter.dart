import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/i18n/i18n.dart';

enum ChessPlatform { lichess, chesscom, practice }

extension ChessPlatformX on ChessPlatform {
  String get id => switch (this) {
    ChessPlatform.lichess => 'lichess',
    ChessPlatform.chesscom => 'chesscom',
    ChessPlatform.practice => 'practice',
  };

  String get displayName => switch (this) {
    ChessPlatform.lichess => 'Lichess',
    ChessPlatform.chesscom => 'Chess.com',
    ChessPlatform.practice => tr('Practice'),
  };

  bool get isPractice => this == ChessPlatform.practice;
}

class AuthResult {
  const AuthResult({required this.success, this.username, this.message});

  final bool success;
  final String? username;
  final String? message;
}

class PlayerProfile {
  const PlayerProfile({
    required this.username,
    this.rating,
    this.ratings = const {},
  });

  final String username;
  final int? rating;
  final Map<String, int> ratings;
}

sealed class MatchEvent {
  const MatchEvent();
}

class BridgeReadyEvent extends MatchEvent {
  const BridgeReadyEvent({required this.url});
  final String url;
}

class AuthEvent extends MatchEvent {
  const AuthEvent({required this.loggedIn, this.profile});
  final bool loggedIn;
  final PlayerProfile? profile;
}

class SearchingEvent extends MatchEvent {
  const SearchingEvent();
}

class SeekCancelledEvent extends MatchEvent {
  const SeekCancelledEvent();
}

class MatchFoundEvent extends MatchEvent {
  const MatchFoundEvent({required this.url});
  final String url;
}

/// Which side the player has in the current online game.
class SideEvent extends MatchEvent {
  const SideEvent({required this.playerWhite});
  final bool playerWhite;
}

class MovesEvent extends MatchEvent {
  const MovesEvent({
    required this.moves,
    required this.url,
    this.fen,
    this.uciMoves = const [],
  });

  /// SAN move list for display / opening book.
  final List<String> moves;
  final String url;

  /// Authoritative position — prefer this over replaying SANs when present.
  final String? fen;

  /// UCI history matching [fen] (same length as [moves] when provided).
  final List<String> uciMoves;
}

class ClocksEvent extends MatchEvent {
  const ClocksEvent({required this.white, required this.black});
  final String white;
  final String black;
}

class GameOverEvent extends MatchEvent {
  const GameOverEvent({required this.result});
  final String result;
}

class AdapterErrorEvent extends MatchEvent {
  const AdapterErrorEvent({required this.code, required this.message});
  final String code;
  final String message;
}

class OpponentThinkingEvent extends MatchEvent {
  const OpponentThinkingEvent({required this.thinking});
  final bool thinking;
}

abstract class ChessPlatformAdapter {
  ChessPlatform get platform;
  SelectorPack get pack;

  Future<void> attach();
  Future<AuthResult> signIn({required String user, required String pass});
  Future<PlayerProfile> readProfile();
  List<TimeControlOption> timeControls();
  Future<void> seek(TimeControlOption tc);
  Future<void> cancelSeek();
  Stream<MatchEvent> events();
  Future<void> playMove(String uci);
  Future<void> resign();
  Future<void> offerDraw();
  Future<void> dispose();
}
