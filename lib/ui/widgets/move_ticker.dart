import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/move_marks.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Compact numbered move list that keeps the latest move in view.
class MoveTicker extends StatefulWidget {
  const MoveTicker({super.key, required this.moves, this.insights = const {}});

  final List<String> moves;

  /// Grades by ply index; shown as !!, ?, … after the move.
  final Map<int, MoveInsight> insights;

  @override
  State<MoveTicker> createState() => _MoveTickerState();
}

class _MoveTickerState extends State<MoveTicker> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant MoveTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moves.length != widget.moves.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moves = widget.moves;
    if (moves.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(tr('WAITING FOR MOVES'), style: AppType.label()),
      );
    }
    final num = AppType.bodySecondary(color: AppColors.border, height: 1.3);
    final san = AppType.bodyPrimary(height: 1.3);
    final last = san.copyWith(
      color: PixelPalette.ink,
      backgroundColor: AppColors.accent,
    );
    final spans = <InlineSpan>[];
    for (var i = 0; i < moves.length; i++) {
      if (i.isEven) spans.add(TextSpan(text: '${i ~/ 2 + 1}.', style: num));
      final insight = widget.insights[i];
      final grade = insight?.grade;
      final glyph = grade == null || grade == MoveGrade.book
          ? null
          : grade.glyph;
      spans.add(
        TextSpan(
          text: ' ${Notation.san(moves[i])}${glyph == null ? ' ' : ''}',
          style: i == moves.length - 1 ? last : san,
        ),
      );
      if (glyph != null) {
        spans.add(
          TextSpan(
            text: '$glyph ',
            style: san.copyWith(
              color: gradeColor(grade!).withValues(
                alpha: insight!.unsure ? GradeCoin.unsureOpacity : 1,
              ),
            ),
          ),
        );
      }
      if (i.isOdd) spans.add(TextSpan(text: '  ', style: san));
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      child: Text.rich(TextSpan(children: spans)),
    );
  }
}
