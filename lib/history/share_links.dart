import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'package:chessdex/history/game_record.dart';

/// Where a shared game link opens inside the app.
String replayRouteFor(String link) =>
    '/replay?link=${Uri.encodeComponent(link)}';

/// Opens `chessdex://replay/...` links (clicked in a chat, mail or browser)
/// in Playback, both at launch and while the app is running.
Future<StreamSubscription<Uri>?> listenForShareLinks(GoRouter router) async {
  void open(Uri uri) {
    if (uri.scheme != GameRecord.scheme) return;
    router.go(replayRouteFor(uri.toString()));
  }

  try {
    final links = AppLinks();
    final initial = await links.getInitialLink();
    if (initial != null) open(initial);
    return links.uriLinkStream.listen(open);
  } catch (e) {
    debugPrint('Share links unavailable: $e');
    return null;
  }
}
