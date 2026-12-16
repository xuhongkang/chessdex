import 'package:material_ui/material_ui.dart';

import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

class OpponentPortrait extends StatelessWidget {
  const OpponentPortrait({super.key, required this.opponent, this.size = 48});

  final PracticeOpponent opponent;
  final double size;

  @override
  Widget build(BuildContext context) => PxBox(
    fill: PixelPalette.ink,
    edge: opponent.accent,
    padding: EdgeInsets.zero,
    shadowDepth: Px.border,
    child: Image.asset(
      opponent.asset,
      width: size,
      height: size,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      isAntiAlias: false,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => SizedBox.square(
        dimension: size,
        child: Center(
          child: Text(
            opponent.shownName.characters.first,
            style: AppType.display(size: size * 0.4, color: opponent.accent),
          ),
        ),
      ),
    ),
  );
}

/// What the opponent just said, as a speech bubble pointing at them. Typed
/// out at the coach's pace.
class OpponentSpeech extends StatelessWidget {
  const OpponentSpeech({super.key, required this.opponent, required this.text});

  final PracticeOpponent opponent;
  final String text;

  @override
  Widget build(BuildContext context) {
    return PxBox(
      fill: AppColors.surfaceElevated,
      edge: opponent.accent,
      shadowDepth: 0,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: PxTypewriter(
        text: text,
        style: AppType.bodyPrimary(size: AppType.minBody, height: 1.25),
        charsPerSecond: 60,
      ),
    );
  }
}
