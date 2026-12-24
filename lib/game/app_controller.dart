import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:chessdex/automation/adapters/chesscom_dom_adapter.dart';
import 'package:chessdex/automation/adapters/lichess_dom_adapter.dart';
import 'package:chessdex/automation/adapters/mock_dom_adapter.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/scouting/ghost.dart';

final webViewBridgeProvider = ChangeNotifierProvider<WebViewBridge>((ref) {
  return WebViewBridge();
});

final credentialStoreProvider = Provider<CredentialStore>((ref) {
  return CredentialStore();
});

final openingRepositoryProvider = Provider<OpeningRepository>((ref) {
  return OpeningRepository();
});

final objectivesStoreProvider = Provider<ObjectivesStore>((ref) {
  return ObjectivesStore();
});

/// Use [ref.read] (not watch) for deps — watching [webViewBridgeProvider] would
/// recreate this controller whenever the WebView notifies, wiping session state.
final appControllerProvider = ChangeNotifierProvider<AppController>((ref) {
  return AppController(
    bridge: ref.read(webViewBridgeProvider),
    credentials: ref.read(credentialStoreProvider),
    openings: ref.read(openingRepositoryProvider),
    objectivesStore: ref.read(objectivesStoreProvider),
  );
});

class AppController extends ChangeNotifier {
  AppController({
    required this.bridge,
    required this.credentials,
    required this.openings,
    required this.objectivesStore,
  });

  final WebViewBridge bridge;
  final CredentialStore credentials;
  final OpeningRepository openings;
  final ObjectivesStore objectivesStore;

  ChessPlatform? platform;
  ChessPlatformAdapter? adapter;
  GameSession? session;
  bool openingsReady = false;
  bool bootstrapped = false;
  bool selectingPlatform = false;
  String? lastError;

  Future<void> bootstrap() async {
    if (bootstrapped) return;
    await openings.init();
    await objectivesStore.load();
    openingsReady = true;
    bootstrapped = true;
    notifyListeners();
  }

  /// Sets platform + session immediately so navigation isn't blocked by WebView.
  Future<void> selectPlatform(ChessPlatform p) async {
    selectingPlatform = true;
    lastError = null;
    platform = p;
    notifyListeners();

    try {
      await adapter?.dispose();
      adapter = switch (p) {
        ChessPlatform.lichess => await LichessDomAdapter.create(bridge),
        ChessPlatform.chesscom => await ChessComDomAdapter.create(bridge),
        ChessPlatform.practice => MockDomAdapter(),
      };
      session?.dispose();
      session = GameSession(
        adapter: adapter!,
        openings: openings,
        objectivesStore: objectivesStore,
      );
      await session!.startListening();
      // Forward session updates so lobby rating / errors refresh.
      session!.addListener(notifyListeners);

      if (p.isPractice) {
        session!.enterLobbyLocally('You');
        session!.profile = const PlayerProfile(username: 'You');
        final unlimited = adapter!
            .timeControls()
            .where((tc) => tc.id == 'unlimited')
            .toList();
        if (unlimited.isNotEmpty) {
          session!.selectTimeControl(unlimited.first);
        }
        session!.selectPracticeOpponent(session!.practiceOpponent);
        // Engine starts on first seek after optional install prompt.
      } else {
        // Attach in the background — don't fail platform selection if WebView is slow.
        // ignore: unawaited_futures
        adapter!.attach().catchError((Object e, StackTrace st) {
          debugPrint('adapter.attach failed: $e\n$st');
          lastError = e.toString();
          notifyListeners();
        });
      }
      notifyListeners();
    } catch (e, st) {
      debugPrint('selectPlatform failed: $e\n$st');
      lastError = e.toString();
      rethrow;
    } finally {
      selectingPlatform = false;
      notifyListeners();
    }
  }

  Future<StoredCredentials?> cachedCredentials() async {
    final p = platform;
    if (p == null) return null;
    return credentials.load(p);
  }

  Future<void> saveCredentials(String user, String pass) async {
    final p = platform;
    if (p == null) return;
    await credentials.save(
      p,
      StoredCredentials(username: user, password: pass),
    );
  }

  Future<void> clearCredentials() async {
    final p = platform;
    if (p == null) return;
    await credentials.clear(p);
  }

  /// Switches to practice with [ghost] as the opponent.
  Future<void> sparWith(Ghost ghost) async {
    await selectPlatform(ChessPlatform.practice);
    session?.selectGhost(ghost);
  }
}
