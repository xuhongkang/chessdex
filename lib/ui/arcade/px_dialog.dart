import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Modal with a stepped pop-in and a dark ink barrier.
Future<T?> showPxDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  FeedbackSystem.instance.emit(FeedbackIntent.questOpen);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: tr('Dismiss'),
    barrierColor: PixelPalette.ink.withValues(alpha: 0.82),
    transitionDuration: AppMotion.slow,
    pageBuilder: (context, _, _) =>
        SafeArea(child: Center(child: builder(context))),
    transitionBuilder: (context, anim, _, child) {
      final t = AppMotion.pop.transform(anim.value);
      return Opacity(
        opacity: anim.value < 0.2 ? 0 : 1,
        child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
      );
    },
  );
}

/// Dialog body: title bar, content, right-aligned actions.
class PxDialogFrame extends StatelessWidget {
  const PxDialogFrame({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.accent = AppColors.accent,
    this.maxWidth = 440,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final Color accent;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          type: MaterialType.transparency,
          child: PxBox(
            edge: accent,
            edgeWidth: Px.borderThick,
            shadowDepth: Px.drop * 2,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title.toUpperCase(),
                  style: AppType.display(size: 16, color: accent),
                ),
                const SizedBox(height: 16),
                Flexible(child: child),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// RPG text box reveal. Tap to finish instantly; [done] swaps in once the
/// whole text is shown (e.g. interactive keyword text).
class PxTypewriter extends StatefulWidget {
  const PxTypewriter({
    super.key,
    required this.text,
    required this.style,
    this.done,
    this.charsPerSecond = 90,
  });

  final String text;
  final TextStyle style;
  final Widget? done;
  final double charsPerSecond;

  @override
  State<PxTypewriter> createState() => _PxTypewriterState();
}

class _PxTypewriterState extends State<PxTypewriter> {
  Timer? _timer;
  int _shown = 0;

  bool get _finished => _shown >= widget.text.length;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant PxTypewriter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _start();
  }

  void _start() {
    _timer?.cancel();
    _shown = 0;
    final step = Duration(microseconds: (1e6 / widget.charsPerSecond).round());
    _timer = Timer.periodic(step, (_) {
      if (!mounted) return;
      setState(() => _shown += 1);
      if (_finished) _timer?.cancel();
    });
  }

  void _skip() {
    _timer?.cancel();
    setState(() => _shown = widget.text.length);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished && widget.done != null) return widget.done!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finished ? null : _skip,
      child: Stack(
        children: [
          // Reserve the final height so the box doesn't grow as text types.
          Opacity(opacity: 0, child: Text(widget.text, style: widget.style)),
          Text(
            widget.text.substring(0, _shown.clamp(0, widget.text.length)),
            style: widget.style,
          ),
        ],
      ),
    );
  }
}

/// Small helper for dialog copy.
TextStyle pxDialogBody() => AppType.bodySecondary(size: AppType.body);
