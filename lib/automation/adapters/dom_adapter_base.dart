import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Shared DOM-automation adapter backed by [WebViewBridge] + selector packs.
abstract class DomAdapterBase implements ChessPlatformAdapter {
  DomAdapterBase({required this.bridge, required this.pack});

  final WebViewBridge bridge;
  @override
  final SelectorPack pack;
  final _controller = StreamController<MatchEvent>.broadcast();
  Future<void>? _attachFuture;

  @override
  Stream<MatchEvent> events() => _controller.stream;

  void emit(MatchEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  @override
  Future<void> attach() {
    _attachFuture ??= _doAttach();
    return _attachFuture!;
  }

  Future<void> _doAttach() async {
    bridge.onMessage = _onBridgeMessage;
    await bridge.ensureScriptsLoaded();
    await bridge.ensureController();
    await bridge.setSelectors(pack.selectors);
    await bridge.loadUrl(pack.lobbyUrl);
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type']?.toString();
    if (type != 'clocks' && type != 'auth' && msg['repeat'] != true) {
      debugPrint('bridge: $msg');
    }
    switch (type) {
      case 'bridge_loaded':
      case 'ready':
        emit(BridgeReadyEvent(url: msg['url']?.toString() ?? ''));
      case 'auth':
        emit(
          AuthEvent(
            loggedIn: msg['loggedIn'] == true,
            profile: profileFromRaw(msg['profile']),
          ),
        );
      case 'searching':
        emit(const SearchingEvent());
      case 'seek_cancelled':
        emit(const SeekCancelledEvent());
      case 'match_found':
        emit(MatchFoundEvent(url: msg['url']?.toString() ?? ''));
      case 'side':
        emit(SideEvent(playerWhite: msg['white'] == true));
      case 'moves':
        final moves =
            (msg['moves'] as List?)?.map((e) => e.toString()).toList() ?? [];
        emit(
          MovesEvent(
            moves: moves,
            url: msg['url']?.toString() ?? '',
            fen: msg['fen']?.toString(),
          ),
        );
      case 'clocks':
        emit(
          ClocksEvent(
            white: msg['white']?.toString() ?? '',
            black: msg['black']?.toString() ?? '',
          ),
        );
      case 'game_over':
        emit(GameOverEvent(result: msg['result']?.toString() ?? 'Game over'));
      case 'error':
        emit(
          AdapterErrorEvent(
            code: msg['code']?.toString() ?? 'unknown',
            message:
                msg['message']?.toString() ?? tr('Unknown automation error'),
          ),
        );
    }
  }

  @override
  List<TimeControlOption> timeControls() => pack.timeControls;

  @override
  Future<AuthResult> signIn({
    required String user,
    required String pass,
  }) async {
    try {
      await attach();
      await bridge.loadUrl(pack.loginUrl);
      final result = await _loginLoop(user, pass);
      bridge.hideSite();
      if (result.success) {
        await bridge.loadUrl(pack.lobbyUrl);
      } else {
        emit(
          AdapterErrorEvent(
            code: 'login_fields_missing',
            message: result.message ?? tr('Sign-in did not finish'),
          ),
        );
      }
      return result;
    } catch (e, st) {
      debugPrint('signIn failed: $e\n$st');
      bridge.hideSite();
      _attachFuture = null;
      return AuthResult(success: false, message: e.toString());
    }
  }

  /// How long to keep trying before giving up on a sign-in.
  @visibleForTesting
  static Duration loginPatience = const Duration(minutes: 3);

  /// Keeps filling the form as the page settles (bot checks, late renders,
  /// two-step forms). Shows the site when a person has to step in: a
  /// security check, a code, or a rejected password.
  Future<AuthResult> _loginLoop(String user, String pass) async {
    final site = platform.displayName;
    final started = DateTime.now();
    DateTime? filledAt;
    var fills = 0;
    var lastStatus = 'missing';

    Future<bool> loggedIn() async =>
        await bridge.eval('window.chessdex && window.chessdex.isLoggedIn();') ==
        true;

    while (DateTime.now().difference(started) < loginPatience) {
      await Future<void>.delayed(const Duration(seconds: 1));
      try {
        await bridge.injectBridge();
        await bridge.setSelectors(pack.selectors);
        if (await loggedIn()) {
          // Ratings load once after this returns — avoid a second racey fetch.
          return AuthResult(success: true, username: user);
        }
        if (filledAt == null && fills < 4) {
          final r = await bridge.call('fillLogin', [user, pass]);
          lastStatus = r is Map
              ? '${r['status']}'
              : (r == true ? 'filled' : 'missing');
          if (lastStatus == 'filled') filledAt = DateTime.now();
          if (lastStatus == 'filled' || lastStatus == 'step') fills++;
        }
      } catch (e) {
        debugPrint('login step: $e');
      }

      final waited = DateTime.now().difference(started);
      if (bridge.siteVisible.value) continue;
      if (lastStatus == 'challenge' && waited > const Duration(seconds: 6)) {
        bridge.showSite(
          tr(
            '{site} is running a security check. Finish it here and sign-in '
            'continues on its own.',
            {'site': site},
          ),
        );
      } else if (lastStatus == 'missing' &&
          waited > const Duration(seconds: 15)) {
        bridge.showSite(
          tr(
            "Couldn't find {site}'s sign-in form. Sign in here and ChessDex "
            'picks up the session.',
            {'site': site},
          ),
        );
      } else if (filledAt != null &&
          DateTime.now().difference(filledAt) > const Duration(seconds: 10)) {
        final error = await bridge.call('loginError');
        bridge.showSite(
          error is String && error.isNotEmpty
              ? tr('{site} says: {error}', {'site': site, 'error': error})
              : tr(
                  '{site} needs one more step (a code or a check). Finish it '
                  'here.',
                  {'site': site},
                ),
        );
      }
    }
    return AuthResult(
      success: false,
      message: switch (lastStatus) {
        'challenge' => tr('{site} security check was not completed.', {
          'site': site,
        }),
        'missing' => tr("{site}'s sign-in form never appeared.", {
          'site': site,
        }),
        _ => tr('{site} did not confirm the sign-in.', {'site': site}),
      },
    );
  }

  static PlayerProfile? profileFromRaw(Object? raw) {
    if (raw is! Map) return null;
    final username = raw['username']?.toString();
    if (username == null || username.isEmpty) return null;
    final ratings = <String, int>{};
    final ratingsRaw = raw['ratings'];
    if (ratingsRaw is Map) {
      for (final e in ratingsRaw.entries) {
        final v = e.value;
        final n = v is num ? v.toInt() : int.tryParse('$v');
        if (n != null) ratings[e.key.toString()] = n;
      }
    }
    final rating = raw['rating'];
    return PlayerProfile(
      username: username,
      rating: rating is num
          ? rating.toInt()
          : int.tryParse('$rating') ??
                ratings['blitz'] ??
                ratings['rapid'] ??
                ratings['bullet'],
      ratings: ratings,
    );
  }

  /// Ratings come from the site's public profile API, fetched inside the
  /// signed-in page; falls back to scraping the page.
  @override
  Future<PlayerProfile> readProfile() async {
    try {
      await attach();
      await bridge.injectBridge();
      await bridge.setSelectors(pack.selectors);
      final profile = profileFromRaw(
        await bridge.evalAsync(
          'return window.chessdex ? await window.chessdex.fetchProfile() : null;',
        ),
      );
      if (profile != null) return profile;
    } catch (e) {
      debugPrint('${platform.displayName} fetchProfile failed: $e');
    }
    try {
      final scraped = profileFromRaw(
        await bridge.eval('window.chessdex && window.chessdex.readProfile();'),
      );
      if (scraped != null) return scraped;
    } catch (e) {
      debugPrint('readProfile failed: $e');
    }
    return const PlayerProfile(username: 'unknown');
  }

  @override
  Future<void> seek(TimeControlOption tc) async {
    await attach();
    await bridge.loadUrl(pack.lobbyUrl);
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    await bridge.injectBridge();
    await bridge.setSelectors(pack.selectors);

    final result = await bridge.call('startSeek', [
      {
        'id': tc.id,
        'label': tc.label,
        'minutes': tc.minutes,
        'increment': tc.increment,
      },
    ]);
    final ok =
        result == true ||
        (result is Map && (result['ok'] == true || result['ok'] == 'true'));
    if (!ok) {
      final fallback = await bridge.call('clickTimeControl', [tc.id]);
      final fallbackOk =
          fallback == true ||
          (fallback is Map &&
              (fallback['ok'] == true || fallback['ok'] == 'true'));
      if (!fallbackOk) {
        emit(
          AdapterErrorEvent(
            code: 'time_control_missing',
            message: tr('Time control button not found: {id}', {'id': tc.id}),
          ),
        );
        return;
      }
    }
    emit(const SearchingEvent());
  }

  @override
  Future<void> cancelSeek() async {
    await bridge.call('cancelSeek');
    emit(const SeekCancelledEvent());
  }

  @override
  Future<void> playMove(String uci) async {
    await bridge.call('playUci', [uci]);
  }

  @override
  Future<void> resign() async {
    await bridge.call('resign');
  }

  @override
  Future<void> offerDraw() async {
    await bridge.call('offerDraw');
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
