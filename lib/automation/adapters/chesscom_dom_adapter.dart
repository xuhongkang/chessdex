import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chessdex/automation/adapters/dom_adapter_base.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/i18n/i18n.dart';

class ChessComDomAdapter extends DomAdapterBase {
  ChessComDomAdapter({required super.bridge, required super.pack});

  @override
  ChessPlatform get platform => ChessPlatform.chesscom;

  static Future<ChessComDomAdapter> create(WebViewBridge bridge) async {
    final pack = await SelectorPack.load('chesscom');
    return ChessComDomAdapter(bridge: bridge, pack: pack);
  }

  /// The page's own fetch of the stats API can be blocked inside the web
  /// view, so ratings fall back to a direct request.
  @override
  Future<PlayerProfile> readProfile() async {
    final profile = await super.readProfile();
    if (profile.ratings.isNotEmpty || profile.username == 'unknown') {
      return profile;
    }
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      final uri = Uri.https(
        'api.chess.com',
        '/pub/player/${profile.username.toLowerCase()}/stats',
      );
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'ChessDex/1.0');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      client.close();
      if (res.statusCode != 200) return profile;
      final stats = jsonDecode(body);
      if (stats is! Map) return profile;
      final ratings = <String, int>{};
      for (final kind in ['bullet', 'blitz', 'rapid']) {
        final r = (stats['chess_$kind'] as Map?)?['last']?['rating'];
        if (r is num) ratings[kind] = r.toInt();
      }
      return DomAdapterBase.profileFromRaw({
            'username': profile.username,
            'ratings': ratings,
          }) ??
          profile;
    } catch (e) {
      debugPrint('Chess.com stats request failed: $e');
      return profile;
    }
  }

  /// The New Game panel hides most time controls behind menus, so the
  /// bridge walks them asynchronously before pressing Start Game.
  @override
  Future<void> seek(TimeControlOption tc) async {
    await attach();
    for (var attempt = 0; attempt < 2; attempt++) {
      await bridge.loadUrl(pack.lobbyUrl);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      await bridge.injectBridge();
      await bridge.setSelectors(pack.selectors);
      if (await bridge.call('isLoggedIn') != true) {
        emit(
          AdapterErrorEvent(
            code: 'not_logged_in',
            message: tr('{site} is signed out. Sign in again to play online.', {
              'site': 'Chess.com',
            }),
          ),
        );
        return;
      }
      final result = await bridge.evalAsync(
        'return window.chessdex ? await window.chessdex.ccSeek(${jsonEncode(tc.id)}) : null;',
      );
      if (result is Map && result['ok'] == true) {
        emit(const SearchingEvent());
        return;
      }
    }
    emit(
      AdapterErrorEvent(
        code: 'time_control_missing',
        message: tr('Time control button not found: {id}', {'id': tc.id}),
      ),
    );
  }
}
