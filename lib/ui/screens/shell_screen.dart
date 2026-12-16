import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Keeps the site WebView mounted for the whole app lifecycle. It lives
/// off-screen and is brought forward only when the player must act on the
/// site itself (a security check, a code, a rejected password).
class ShellScreen extends ConsumerWidget {
  const ShellScreen({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // read() — do not watch the bridge or WebView ready events rebuild the shell.
    final bridge = ref.read(webViewBridgeProvider);
    final host = bridge.buildHost();
    return LayoutBuilder(
      builder: (context, c) => Stack(
        fit: StackFit.expand,
        children: [
          child,
          // The tree below keeps one shape whether shown or hidden, so the
          // WebView (and the site session in it) is never rebuilt.
          ValueListenableBuilder<bool>(
            valueListenable: bridge.siteVisible,
            builder: (context, visible, _) {
              final margin = c.maxWidth < 600 ? 8.0 : 48.0;
              // Hidden stays inside the window and painted: off-screen or
              // fully transparent, the WebView drops out of the frame and
              // WebKit suspends the page's timers (Chess.com freezes). A tiny
              // corner patch keeps it live without stealing clicks.
              const tiny = 8.0;
              return Positioned(
                left: visible ? margin : c.maxWidth - tiny,
                top: visible ? margin : c.maxHeight - tiny,
                width: visible ? c.maxWidth - margin * 2 : tiny,
                height: visible ? c.maxHeight - margin * 2 : tiny,
                child: _SiteFrame(
                  bridge: bridge,
                  visible: visible,
                  child: host,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SiteFrame extends StatelessWidget {
  const _SiteFrame({
    required this.bridge,
    required this.visible,
    required this.child,
  });

  final WebViewBridge bridge;
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: Opacity(
        // Not 0: a zero-opacity child is never painted.
        opacity: visible ? 1 : 0.02,
        child: PxBox(
          fill: PixelPalette.ink,
          edge: AppColors.accent,
          edgeWidth: Px.borderThick,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: visible ? null : 0,
                child: ClipRect(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            bridge.siteNote,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyPrimary(size: AppType.body),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PxButton(
                          title: tr('Hide site'),
                          dense: true,
                          expand: false,
                          onPressed: bridge.hideSite,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
