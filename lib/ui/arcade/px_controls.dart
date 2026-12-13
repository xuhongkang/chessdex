import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Tab strip: selected tab gets a solid accent underline block.
class PxTabs extends StatelessWidget {
  const PxTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.badges = const {},
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  /// Optional counter per tab index (e.g. open quests).
  final Map<int, int> badges;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: PxPressable(
              onPressed: () => onChanged(i),
              builder: (context, s) {
                final on = i == index;
                final color = on
                    ? AppColors.accent
                    : (s.active
                          ? AppColors.textPrimary
                          : AppColors.textSecondary);
                final count = badges[i] ?? 0;
                return Container(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            labels[i].toUpperCase(),
                            style: AppType.label(color: color),
                          ),
                          if (count > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              color: AppColors.accentHot,
                              child: Text(
                                '$count',
                                style: AppType.label(
                                  size: AppType.minCaption,
                                  color: PixelPalette.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: Px.unit,
                        color: on
                            ? AppColors.accent
                            : AppColors.surfaceElevated,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Pixel checkbox with label.
class PxToggle extends StatelessWidget {
  const PxToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.caption,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? caption;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return PxPressable(
      enabled: enabled,
      onPressed: () => onChanged(!value),
      builder: (context, s) {
        final edge = s.active ? AppColors.accent : AppColors.border;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 22,
                child: PxBox(
                  fill: value ? AppColors.accent : AppColors.background,
                  edge: value ? AppColors.accent : edge,
                  padding: const EdgeInsets.all(1),
                  child: value
                      ? const PxIcon(
                          PxIcons.check,
                          size: 16,
                          color: PixelPalette.ink,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppType.bodyPrimary(
                        size: AppType.minBody,
                        height: 1,
                        color: !s.enabled
                            ? AppColors.border
                            : s.active
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (caption != null)
                      Text(
                        caption!,
                        style: AppType.bodySecondary(
                          size: AppType.minCaption,
                          height: 1,
                          color: AppColors.border,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Stepped level control (volume). Click a segment, or focus it and use
/// left/right arrows.
class PxSlider extends StatelessWidget {
  const PxSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.steps = 10,
    this.enabled = true,
  });

  final String label;

  /// 0..1
  final double value;
  final ValueChanged<double> onChanged;
  final int steps;
  final bool enabled;

  int get _level => (value.clamp(0.0, 1.0) * steps).round();

  void _set(int level) => onChanged(level.clamp(0, steps) / steps);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: AppType.bodyPrimary(
                size: AppType.minBody,
                color: enabled ? AppColors.textSecondary : AppColors.border,
              ),
            ),
          ),
          Expanded(
            child: Focus(
              canRequestFocus: enabled,
              onKeyEvent: (_, e) {
                if (!enabled || e is KeyUpEvent) return KeyEventResult.ignored;
                if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
                  _set(_level - 1);
                  return KeyEventResult.handled;
                }
                if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
                  _set(_level + 1);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Builder(
                builder: (context) {
                  final focused = Focus.of(context).hasFocus;
                  return PxBox(
                    fill: PixelPalette.ink,
                    edge: focused ? AppColors.accent : AppColors.border,
                    shadowDepth: 0,
                    padding: const EdgeInsets.all(2),
                    child: SizedBox(
                      height: 16,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 1; i <= steps; i++)
                            Expanded(
                              child: MouseRegion(
                                cursor: enabled
                                    ? SystemMouseCursors.click
                                    : MouseCursor.defer,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: enabled
                                      ? (_) {
                                          Focus.of(context).requestFocus();
                                          _set(i == _level ? i - 1 : i);
                                        }
                                      : null,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 1,
                                    ),
                                    child: ColoredBox(
                                      color: !enabled
                                          ? AppColors.surface
                                          : i <= _level
                                          ? Color.lerp(
                                              AppColors.accentGreen,
                                              AppColors.accentHot,
                                              i / steps,
                                            )!
                                          : AppColors.surfaceElevated,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              '${_level * 100 ~/ steps}',
              textAlign: TextAlign.end,
              style: AppType.label(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Segmented loading bar; [value] null = indeterminate marquee.
class PxProgressBar extends StatelessWidget {
  const PxProgressBar({super.key, this.value, this.segments = 20});

  final double? value;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final filled = ((value ?? 0).clamp(0.0, 1.0) * segments).floor();
    return PxBox(
      fill: PixelPalette.ink,
      edge: AppColors.border,
      padding: const EdgeInsets.all(2),
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            for (var i = 0; i < segments; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: ColoredBox(
                    color: i < filled
                        ? AppColors.accent
                        : AppColors.surfaceElevated,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Square-edged field with a solid block caret.
class PxTextField extends StatelessWidget {
  const PxTextField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.obscureText = false,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      cursorWidth: 9,
      cursorRadius: Radius.zero,
      cursorColor: AppColors.accent,
      style: AppType.bodyPrimary(size: AppType.title, weight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        suffixIcon: suffix,
      ),
    );
  }
}
