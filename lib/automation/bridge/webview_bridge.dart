import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

typedef BridgeMessageHandler = void Function(Map<String, dynamic> message);

/// Hosts a (usually offscreen) WebView and exposes JS evaluation + inbound events.
class WebViewBridge extends ChangeNotifier {
  InAppWebViewController? controller;
  bool ready = false;
  String? lastUrl;
  BridgeMessageHandler? onMessage;

  final Completer<void> _ready = Completer<void>();
  Future<void> get whenReady => _ready.future;

  String? _bridgeJs;
  Map<String, String> _selectors = {};

  /// When true the site is shown on screen so the player can get past a
  /// security check or finish signing in by hand.
  final siteVisible = ValueNotifier<bool>(false);

  /// Why the site is showing.
  String siteNote = '';

  void showSite(String note) {
    siteNote = note;
    siteVisible.value = true;
  }

  void hideSite() => siteVisible.value = false;

  Future<void> ensureScriptsLoaded() async {
    _bridgeJs ??= await rootBundle.loadString('assets/js/bridge.js');
  }

  Future<void> injectBridge() async {
    await ensureScriptsLoaded();
    final c = controller;
    if (c == null || _bridgeJs == null) return;
    await c.evaluateJavascript(source: _bridgeJs!);
    if (_selectors.isNotEmpty) {
      await setSelectors(_selectors);
    }
  }

  Future<void> setSelectors(Map<String, String> selectors) async {
    _selectors = selectors;
    final c = controller;
    if (c == null) return;
    final json = jsonEncode(selectors);
    await c.evaluateJavascript(
      source: 'window.chessdex && window.chessdex.setSelectors($json);',
    );
  }

  Future<dynamic> eval(String source) async {
    await ensureController();
    final c = controller;
    if (c == null) throw StateError('WebView not ready');
    return c.evaluateJavascript(source: source);
  }

  /// Runs [body] as an async function and returns what it resolves to.
  Future<dynamic> evalAsync(String body) async {
    await ensureController();
    final c = controller;
    if (c == null) throw StateError('WebView not ready');
    final result = await c.callAsyncJavaScript(functionBody: body);
    if (result?.error != null) throw StateError(result!.error!);
    return result?.value;
  }

  Future<dynamic> call(String method, [List<dynamic> args = const []]) async {
    final encoded = args.map((a) => jsonEncode(a)).join(',');
    return eval('window.chessdex && window.chessdex.$method($encoded);');
  }

  Future<void> ensureController({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (controller != null && ready) return;
    try {
      await whenReady.timeout(timeout);
    } on TimeoutException {
      // Controller may exist even if first load never signaled ready.
      if (controller == null) {
        throw StateError('WebView failed to initialize');
      }
    }
  }

  Future<void> loadUrl(String url) async {
    await ensureController();
    final c = controller;
    if (c == null) throw StateError('WebView not ready');
    await c.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  void handleControllerCreated(InAppWebViewController c) {
    controller = c;
    c.addJavaScriptHandler(
      handlerName: 'chessdex',
      callback: (args) {
        if (args.isEmpty) return null;
        final raw = args.first;
        Map<String, dynamic>? map;
        if (raw is Map) {
          map = raw.map((k, v) => MapEntry(k.toString(), v));
        } else if (raw is String) {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              map = decoded.map((k, v) => MapEntry(k.toString(), v));
            }
          } catch (_) {}
        }
        if (map != null) {
          onMessage?.call(map);
        }
        return null;
      },
    );
    // Mark ready as soon as the native controller exists so callers aren't
    // stuck waiting for a page that never loads.
    if (!_ready.isCompleted) _ready.complete();
    ready = true;
    // Avoid notifyListeners here — dependents should not rebuild on ready.
  }

  Future<void> onLoadStop(WebUri? url) async {
    lastUrl = url?.toString();
    try {
      await injectBridge();
    } catch (e) {
      debugPrint('injectBridge failed: $e');
    }
    if (!_ready.isCompleted) _ready.complete();
    ready = true;
  }

  /// The site's WebView. The shell keeps it off-screen and only brings it
  /// forward while [siteVisible].
  Widget buildHost() {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri('about:blank')),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        isInspectable: kDebugMode,
        // The engine is WebKit; claiming Chrome trips bot checks.
        userAgent: _safariAgent,
      ),
      onWebViewCreated: handleControllerCreated,
      onLoadStop: (controller, url) async {
        await onLoadStop(url);
      },
      onReceivedError: (controller, request, error) {
        debugPrint('WV error: ${error.description}');
      },
      onConsoleMessage: (controller, msg) {
        debugPrint('WV: ${msg.message}');
      },
    );
  }
}

String get _safariAgent => defaultTargetPlatform == TargetPlatform.iOS
    ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) '
          'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Mobile/15E148 '
          'Safari/604.1'
    : 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
          '(KHTML, like Gecko) Version/18.1 Safari/605.1.15';
