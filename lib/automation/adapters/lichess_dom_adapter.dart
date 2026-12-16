import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chessdex/automation/adapters/dom_adapter_base.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/i18n/i18n.dart';

class LichessDomAdapter extends DomAdapterBase {
  LichessDomAdapter({required super.bridge, required super.pack});

  @override
  ChessPlatform get platform => ChessPlatform.lichess;

  static Future<LichessDomAdapter> create(WebViewBridge bridge) async {
    final pack = await SelectorPack.load('lichess');
    return LichessDomAdapter(bridge: bridge, pack: pack);
  }

  /// WebView fetch of /api/user can be flaky; fall back to a direct request.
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
        'lichess.org',
        '/api/user/${profile.username.toLowerCase()}',
      );
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'ChessDex/1.0');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      client.close();
      if (res.statusCode != 200) return profile;
      final user = jsonDecode(body);
      if (user is! Map) return profile;
      final ratings = <String, int>{};
      final perfs = user['perfs'];
      if (perfs is Map) {
        for (final kind in ['bullet', 'blitz', 'rapid', 'classical']) {
          final r = (perfs[kind] as Map?)?['rating'];
          if (r is num) ratings[kind] = r.toInt();
        }
      }
      return DomAdapterBase.profileFromRaw({
            'username': user['username'] ?? profile.username,
            'ratings': ratings,
          }) ??
          profile;
    } catch (e) {
      debugPrint('Lichess profile request failed: $e');
      return profile;
    }
  }

  @override
  Future<void> seek(TimeControlOption tc) async {
    await attach();
    for (var attempt = 0; attempt < 2; attempt++) {
      await bridge.loadUrl(pack.lobbyUrl);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await bridge.injectBridge();
      await bridge.setSelectors(pack.selectors);
      if (await bridge.call('isLoggedIn') != true) {
        emit(
          AdapterErrorEvent(
            code: 'not_logged_in',
            message: tr('{site} is signed out. Sign in again to play online.', {
              'site': 'Lichess',
            }),
          ),
        );
        return;
      }
      final result = await bridge.call('startSeek', [
        {
          'id': tc.id,
          'label': tc.label,
          'minutes': tc.minutes,
          'increment': tc.increment,
        },
      ]);
      if (result is Map && (result['ok'] == true || result['ok'] == 'true')) {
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
