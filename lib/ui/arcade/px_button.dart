import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Chunky arcade key. Hover/focus shows a blinking cursor; press sinks the
/// face into its hard shadow. Sound is built in.
class PxButton extends StatelessWidget {
  const PxButton({
    super.key,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.accent = AppColors.accent,
    this.enabled = true,
    this.primary = false,
    this.dense = false,
    this.selected = false,
    this.trailing,
    this.focusNode,
    this.autofocus = false,
    this.focusOnHover = false,
    this.expand = true,
    this.keepCase = false,
  });

  final String title;
  final String? subtitle;
  final Color accent;
  final bool enabled;

  /// Solid accent face (main call to action).
  final bool primary;
  final bool dense;

  /// Externally driven highlight (e.g. keyboard menu cursor).
  final bool selected;
  final Widget? trailing;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool focusOnHover;

  /// Fill the available width (menus). False sizes to content (dialogs).
  final bool expand;

  /// Show [title] as written (chess notation is case sensitive).
  final bool keepCase;

  @override
  Widget build(BuildContext context) {
    return PxPressable(
      enabled: enabled,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      focusOnHover: focusOnHover,
      builder: (context, s) {
        final lit = s.active || selected;
        final face = !s.enabled
            ? AppColors.surface
            : primary
            ? accent
            : (lit ? AppColors.surfaceElevated : AppColors.surface);
        final ink = !s.enabled
            ? AppColors.border
            : primary
            ? PixelPalette.ink
            : AppColors.textPrimary;
        final edge = !s.enabled
            ? AppColors.surfaceElevated
            : primary
            ? PixelPalette.ink
            : (lit ? accent : AppColors.border);
        return PxBox(
          fill: face,
          edge: edge,
          shadowDepth: Px.drop,
          pressed: s.pressed,
          bevel: s.enabled,
          padding: dense ? Px.padDense : Px.padButton,
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              SizedBox(
                width: dense ? 12 : 16,
                child: lit
                    ? PxBlink(
                        child: PxIcon(
                          PxIcons.cursor,
                          size: dense ? 12 : 16,
                          color: primary ? PixelPalette.ink : accent,
                        ),
                      )
                    : null,
              ),
              SizedBox(width: dense ? 8 : 12),
              _fit(
                expand,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      keepCase ? title : title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dense
                          ? AppType.bodyPrimary(
                              size: AppType.body,
                              weight: FontWeight.w700,
                              color: ink,
                            )
                          : AppType.display(size: 16, color: ink),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: dense ? 2 : 6),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodySecondary(
                          size: AppType.minBody,
                          height: 1,
                          color: primary
                              ? PixelPalette.ink.withValues(alpha: 0.75)
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!expand && trailing == null) SizedBox(width: dense ? 8 : 12),
              ?trailing,
            ],
          ),
        );
      },
    );
  }

  static Widget _fit(bool expand, Widget child) =>
      expand ? Expanded(child: child) : child;
}

/// Square HUD key with a pixel icon and optional inline label.
class PxIconButton extends StatelessWidget {
  const PxIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.label,
    this.accent = AppColors.accent,
    this.active = false,
    this.enabled = true,
  });

  final PxIcons icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? label;
  final Color accent;

  /// Solid accent face (toggled on / armed).
  final bool active;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return PxPressable(
      enabled: enabled,
      onPressed: onPressed,
      tooltip: tooltip,
      builder: (context, s) {
        final ink = !s.enabled
            ? AppColors.border
            : active
            ? PixelPalette.ink
            : (s.active ? accent : AppColors.textPrimary);
        return PxBox(
          fill: active ? accent : AppColors.surface,
          edge: active
              ? PixelPalette.ink
              : (s.active ? accent : AppColors.border),
          shadowDepth: Px.border,
          pressed: s.pressed,
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PxIcon(icon, size: 16, color: ink),
              if (label != null) ...[
                const SizedBox(width: 8),
                Text(
                  label!,
                  style: AppType.bodyPrimary(
                    size: AppType.minBody,
                    weight: FontWeight.w700,
                    color: ink,
                    height: 1,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Selectable tile (time controls, difficulties, quest choices).
class PxChip extends StatelessWidget {
  const PxChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.caption,
    this.leading,
    this.accent = AppColors.accent,
    this.width,
    this.focusOnHover = false,
    this.numeric = false,
    this.autofocus = false,
    this.focusNode,
  });

  final String label;
  final bool autofocus;
  final FocusNode? focusNode;

  /// Label is mostly digits (time controls): use the 8px-grid face.
  final bool numeric;
  final String? caption;
  final Widget? leading;
  final bool selected;
  final VoidCallback onPressed;
  final Color accent;
  final double? width;
  final bool focusOnHover;

  @override
  Widget build(BuildContext context) {
    return PxPressable(
      onPressed: onPressed,
      focusOnHover: focusOnHover,
      autofocus: autofocus,
      focusNode: focusNode,
      builder: (context, s) {
        final ink = selected ? PixelPalette.ink : AppColors.textPrimary;
        return SizedBox(
          width: width,
          child: PxBox(
            fill: selected ? accent : AppColors.surface,
            edge: selected
                ? PixelPalette.ink
                : (s.active ? accent : AppColors.border),
            shadowDepth: Px.drop,
            pressed: s.pressed || selected,
            bevel: true,
            padding: Px.padDense,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: numeric
                            ? AppType.mono(size: 16, color: ink, height: 1.25)
                            : AppType.bodyPrimary(
                                size: AppType.body,
                                weight: FontWeight.w700,
                                color: ink,
                              ),
                      ),
                      if (caption != null)
                        Text(
                          caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.bodySecondary(
                            size: AppType.minCaption,
                            height: 1,
                            color: selected
                                ? PixelPalette.ink.withValues(alpha: 0.7)
                                : AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
