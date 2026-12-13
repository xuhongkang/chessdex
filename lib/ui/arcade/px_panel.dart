import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Framed surface with an optional HUD-style header.
class PxPanel extends StatelessWidget {
  const PxPanel({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.accent = AppColors.accent,
    this.edge = AppColors.border,
    this.fill = AppColors.surface,
    this.padding = Px.padPanel,
    this.raised = true,
    this.expandChild = false,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final Color accent;
  final Color edge;
  final Color fill;
  final EdgeInsetsGeometry padding;
  final bool raised;

  /// Let [child] fill the panel's bounded height (e.g. a scrolling list).
  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    return PxBox(
      fill: fill,
      edge: edge,
      shadowDepth: raised ? Px.drop : 0,
      padding: padding,
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: expandChild ? MainAxisSize.max : MainAxisSize.min,
              children: [
                PxHeader(title!, accent: accent, trailing: trailing),
                const SizedBox(height: 12),
                if (expandChild) Expanded(child: child) else child,
              ],
            ),
    );
  }
}

/// `■ TITLE` header row used across panels and HUD columns.
class PxHeader extends StatelessWidget {
  const PxHeader(
    this.text, {
    super.key,
    this.accent = AppColors.accent,
    this.trailing,
  });

  final String text;
  final Color accent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 8, height: 8, color: accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label(color: accent),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Horizontal pixel rule.
class PxDivider extends StatelessWidget {
  const PxDivider({super.key, this.color = AppColors.surfaceElevated});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: Px.border,
    child: ColoredBox(color: color),
  );
}
