import 'package:material_ui/material_ui.dart';

import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Color and icon for each objective, shared by every screen. Objectives
/// a coach trains together never share a color.
Color objectiveAccent(Objective c) => switch (c) {
  Objective.fundamentals => AppColors.accentGreen,
  Objective.pieceSafety => PixelPalette.red,
  Objective.maneuvering => PixelPalette.green,
  Objective.coordination => PixelPalette.white,
  Objective.space => PixelPalette.cyan,
  Objective.pawnStructure => AppColors.accent,
  Objective.initiative => AppColors.accent,
  Objective.attacking => AppColors.accentHot,
  Objective.defending => AppColors.accentBlue,
  Objective.advantage => AppColors.accentHot,
  Objective.endgame => PixelPalette.mist,
};

/// Pixel icons drawn in `tool/sprites/objectives.txt` (plus two relics).
String objectiveSprite(Objective c) => switch (c) {
  Objective.fundamentals => 'relic_crown',
  Objective.pieceSafety => 'obj_warning',
  Objective.maneuvering => 'obj_route',
  Objective.coordination => 'obj_chain',
  Objective.space => 'obj_flag',
  Objective.pawnStructure => 'obj_pawns',
  Objective.initiative => 'obj_bolt',
  Objective.attacking => 'obj_sword',
  Objective.defending => 'obj_shield',
  Objective.advantage => 'relic_scales',
  Objective.endgame => 'obj_finish',
};

/// The one tag format: upper-case label type, a 1px border, a tinted fill,
/// an optional pixel icon, always a single line.
class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key, this.color, this.tooltip, this.sprite});

  final String label;
  final Color? color;
  final String? tooltip;

  /// A [PxSprite] drawn before the label.
  final String? sprite;

  static const padding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);
  static const _edge = 1.0;
  static const _icon = 12.0;
  static const _gap = 4.0;

  static TextStyle styleFor(Color c) => AppType.label(color: c);

  Color get _color => color ?? AppColors.textSecondary;

  /// Laid-out width, so rows can tell what fits before building.
  double measure(TextScaler scaler) {
    final tp = TextPainter(
      text: TextSpan(text: label.toUpperCase(), style: styleFor(_color)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w.ceilToDouble() +
        padding.horizontal +
        _edge * 2 +
        (sprite == null ? 0 : _icon + _gap);
  }

  @override
  Widget build(BuildContext context) {
    final c = _color;
    final chip = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        border: Border.all(color: c, width: _edge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sprite case final s?) ...[
            PxSprite(s, size: _icon),
            const SizedBox(width: _gap),
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: styleFor(c),
            ),
          ),
        ],
      ),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip!, child: chip);
  }
}

TagChip objectiveChip(Objective c, {Key? key}) => TagChip(
  c.chip,
  key: key,
  color: objectiveAccent(c),
  tooltip: c.blurb,
  sprite: objectiveSprite(c),
);

/// Tags on one line: as many as fit, then a "+N" chip. With [wrap], every
/// tag shows and whole chips move to a second line instead.
class TagRow extends StatelessWidget {
  const TagRow(this.chips, {super.key, this.spacing = 6, this.wrap = false});

  final List<TagChip> chips;
  final double spacing;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    if (wrap) {
      return Wrap(spacing: spacing, runSpacing: 4, children: chips);
    }
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        final widths = [for (final t in chips) t.measure(scaler)];
        var used = 0.0;
        var fit = 0;
        for (final w in widths) {
          final next = used + (fit == 0 ? 0 : spacing) + w;
          if (next > c.maxWidth) break;
          used = next;
          fit++;
        }
        final shown = chips.take(fit).toList();
        if (fit < chips.length) {
          final more = TagChip('+${chips.length - fit}').measure(scaler);
          while (shown.isNotEmpty && used + spacing + more > c.maxWidth) {
            used -= widths[shown.length - 1] + spacing;
            shown.removeLast();
          }
        }
        final dropped = chips.length - shown.length;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, t) in shown.indexed) ...[
              if (i > 0) SizedBox(width: spacing),
              t,
            ],
            if (dropped > 0) ...[
              if (shown.isNotEmpty) SizedBox(width: spacing),
              TagChip('+$dropped'),
            ],
          ],
        );
      },
    );
  }
}
