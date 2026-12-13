import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Globally positioned, tightly wrapped gloss card.
///
/// ## Problem
/// `CompositedTransformFollower` under clipped ancestors (sidebar ListView)
/// still got cut off, and a fixed 260px card looked oversized next to a
/// single bold word.
///
/// ## Solution
/// Insert into the root [Overlay] with absolute `Positioned` coords measured
/// via [TextPainter], prefer below → above → side, clamp to the safe area.
class KeywordOverlay {
  KeywordOverlay._();

  static OverlayEntry? _entry;
  static const double _border = 2;

  static void show({
    required BuildContext context,
    required String title,
    required String gloss,
    required Rect anchorGlobal,
  }) {
    hide();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    const gap = 6.0;
    const margin = 10.0;
    const maxTextWidth = 200.0;

    final titleStyle = AppType.label(color: AppColors.accent);
    final glossStyle = AppType.bodySecondary(size: AppType.minBody);

    final titleTp = TextPainter(
      text: TextSpan(text: title, style: titleStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxTextWidth);

    final glossTp = TextPainter(
      text: TextSpan(text: gloss, style: glossStyle),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxTextWidth);

    const padH = 8.0;
    const padV = 6.0;
    final cardW =
        (titleTp.width > glossTp.width ? titleTp.width : glossTp.width) +
        padH * 2 +
        _border * 2;
    final cardH = titleTp.height + 3 + glossTp.height + padV * 2 + _border * 2;

    final media = MediaQuery.of(context);
    final safe = Rect.fromLTRB(
      media.padding.left + margin,
      media.padding.top + margin,
      media.size.width - media.padding.right - margin,
      media.size.height - media.padding.bottom - margin,
    );

    final below = Offset(anchorGlobal.left, anchorGlobal.bottom + gap);
    final above = Offset(anchorGlobal.left, anchorGlobal.top - gap - cardH);
    final right = Offset(anchorGlobal.right + gap, anchorGlobal.top);
    final left = Offset(anchorGlobal.left - gap - cardW, anchorGlobal.top);

    Offset pick;
    if (below.dy + cardH <= safe.bottom) {
      pick = below;
    } else if (above.dy >= safe.top) {
      pick = above;
    } else if (right.dx + cardW <= safe.right) {
      pick = right;
    } else if (left.dx >= safe.left) {
      pick = left;
    } else {
      pick = below;
    }

    final leftClamped = pick.dx.clamp(safe.left, safe.right - cardW);
    final topClamped = pick.dy.clamp(safe.top, safe.bottom - cardH);

    _entry = OverlayEntry(
      builder: (ctx) {
        return IgnorePointer(
          child: Stack(
            children: [
              Positioned(
                left: leftClamped,
                top: topClamped,
                width: cardW,
                child: _GlossCard(
                  title: title,
                  gloss: gloss,
                  titleStyle: titleStyle,
                  glossStyle: glossStyle,
                  padH: padH,
                  padV: padV,
                ),
              ),
            ],
          ),
        );
      },
    );
    overlay.insert(_entry!);
  }

  static void hide() {
    _entry?.remove();
    _entry = null;
  }
}

class _GlossCard extends StatelessWidget {
  const _GlossCard({
    required this.title,
    required this.gloss,
    required this.titleStyle,
    required this.glossStyle,
    required this.padH,
    required this.padV,
  });

  final String title;
  final String gloss;
  final TextStyle titleStyle;
  final TextStyle glossStyle;
  final double padH;
  final double padV;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        decoration: const BoxDecoration(
          color: PixelPalette.ink,
          border: Border.fromBorderSide(
            BorderSide(color: AppColors.accent, width: KeywordOverlay._border),
          ),
          boxShadow: [BoxShadow(color: AppColors.shadow, offset: Offset(4, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: titleStyle),
            const SizedBox(height: 3),
            Text(gloss, style: glossStyle),
          ],
        ),
      ),
    );
  }
}
