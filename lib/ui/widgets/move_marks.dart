import 'package:material_ui/material_ui.dart';

import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/i18n/i18n.dart';

String gradeSprite(MoveGrade g) => 'mark_${g.name}';

Color gradeColor(MoveGrade g) => switch (g) {
  MoveGrade.brilliant => PixelPalette.cyan,
  MoveGrade.great => PixelPalette.sky,
  MoveGrade.interesting => PixelPalette.lime,
  MoveGrade.dubious => PixelPalette.coin,
  MoveGrade.mistake => PixelPalette.orange,
  MoveGrade.blunder => PixelPalette.red,
  MoveGrade.book => PixelPalette.mist,
};

Color tacticColor(TacticKind k) => switch (k) {
  TacticKind.fork => PixelPalette.coin,
  TacticKind.pin => PixelPalette.sky,
  TacticKind.skewer => PixelPalette.orange,
  TacticKind.discovered => PixelPalette.lime,
  TacticKind.doubleCheck => PixelPalette.red,
  TacticKind.checkmate => PixelPalette.red,
};

/// The grade coin as a pixel sprite, with a tooltip naming it.
class GradeCoin extends StatelessWidget {
  const GradeCoin(
    this.grade, {
    super.key,
    this.size = 16,
    this.note,
    this.unsure = false,
  });

  final MoveGrade grade;
  final double size;
  final String? note;

  /// Only a quick read so far: drawn faded until the engine settles it.
  final bool unsure;

  @override
  Widget build(BuildContext context) {
    final label = note == null
        ? grade.label
        : tr('{grade}: {note}', {
            'grade': grade.label,
            'note': MoveInsight.noteFor(note),
          });
    return Tooltip(
      message: unsure ? '$label\n${tr('Quick read, still checking')}' : label,
      child: AnimatedOpacity(
        opacity: unsure ? unsureOpacity : 1,
        duration: AppMotion.slow * 3,
        curve: Curves.easeOut,
        child: PxSprite(gradeSprite(grade), size: size),
      ),
    );
  }

  static const unsureOpacity = 0.5;
}
