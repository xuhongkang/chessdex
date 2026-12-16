import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';
import 'package:chessdex/i18n/i18n.dart';

/// The backseat coach: portrait, their latest line, and the objectives they
/// train.
/// [compact] is a single strip for phones.
class CoachPanel extends StatefulWidget {
  const CoachPanel({
    super.key,
    required this.coach,
    this.compact = false,
    this.onShowSquares,
  });

  final CoachDirector coach;
  final bool compact;

  /// Hovering a line that names squares shows them (null: hover ended).
  final ValueChanged<Set<String>?>? onShowSquares;

  @override
  State<CoachPanel> createState() => _CoachPanelState();
}

class _CoachPanelState extends State<CoachPanel> {
  int _lines = 0;

  CoachDirector get coach => widget.coach;
  bool get compact => widget.compact;

  @override
  void initState() {
    super.initState();
    _lines = coach.history.length;
    coach.addListener(_onCoach);
  }

  @override
  void didUpdateWidget(CoachPanel old) {
    super.didUpdateWidget(old);
    if (old.coach != coach) {
      old.coach.removeListener(_onCoach);
      coach.addListener(_onCoach);
    }
  }

  @override
  void dispose() {
    coach.removeListener(_onCoach);
    super.dispose();
  }

  /// A new line chirps.
  void _onCoach() {
    final lines = coach.history.length;
    if (lines > _lines) {
      FeedbackSystem.instance.emit(FeedbackIntent.coachSpeak);
    }
    _lines = lines;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: coach,
      builder: (context, _) {
        final who = coach.coach;
        if (who == null || coach.hidden) return const SizedBox.shrink();
        final line = coach.current;
        final style = AppType.bodyPrimary(
          size: compact ? AppType.minBody : AppType.body,
          height: 1.2,
        );
        Widget bubble = line == null
            ? const SizedBox.shrink()
            : KeyedSubtree(
                key: ValueKey('coach-line-${coach.history.length}'),
                child: PxTypewriter(
                  text: line.text,
                  style: style,
                  charsPerSecond: 60,
                ),
              ).animate().fadeIn(duration: 160.ms).moveX(begin: -6, end: 0);
        if (coach.thinking) {
          bubble = PxBlink(
            key: const ValueKey('coach-thinking'),
            child: Text('. . .', style: style.copyWith(color: who.accent)),
          );
        } else if (line != null &&
            line.squares.isNotEmpty &&
            widget.onShowSquares != null) {
          bubble = MouseRegion(
            cursor: SystemMouseCursors.help,
            onEnter: (_) => widget.onShowSquares!(line.squares),
            onExit: (_) => widget.onShowSquares!(null),
            child: bubble,
          );
        }
        if (line != null && line.hint && !coach.thinking) {
          bubble = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 6),
                child: PxIcon(PxIcons.bulb, size: 10, color: who.accent),
              ),
              Expanded(child: bubble),
            ],
          );
        }

        return PxBox(
          key: const ValueKey('coach-panel'),
          fill: PixelPalette.ink,
          edge: who.accent,
          padding: EdgeInsets.all(compact ? 6 : 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoachPortrait(coach: who, size: compact ? 48 : 72),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                who.shownName.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.label(color: who.accent),
                              ),
                            ),
                            _HintButton(
                              left: coach.hintsLeft,
                              accent: who.accent,
                              onPressed: coach.canHint ? coach.hint : null,
                            ),
                            const SizedBox(width: 6),
                            _HideButton(onPressed: coach.hide),
                          ],
                        ),
                        const SizedBox(height: 2),
                        bubble,
                      ],
                    ),
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 8),
                TagRow(key: const ValueKey('coach-objectives'), [
                  for (final o in who.objectives) objectiveChip(o),
                ], wrap: true),
              ],
            ],
          ),
        );
      },
    );
  }
}

class CoachPortrait extends StatelessWidget {
  const CoachPortrait({super.key, required this.coach, this.size = 48});

  final CoachId coach;
  final double size;

  @override
  Widget build(BuildContext context) => PxBox(
    fill: PixelPalette.ink,
    edge: coach.accent,
    padding: EdgeInsets.zero,
    shadowDepth: Px.border,
    child: Image.asset(
      'assets/coaches/${coach.sprite}.png',
      width: size,
      height: size,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      isAntiAlias: false,
      gaplessPlayback: true,
    ),
  );
}

/// Asks the coach for a thought about the position (3 a game).
class _HintButton extends StatelessWidget {
  const _HintButton({
    required this.left,
    required this.accent,
    required this.onPressed,
  });

  final int left;
  final Color accent;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: left > 0
        ? tr(
            'Ask what your coach sees in the position ({count} left).\n'
            'They talk about the board, never about moves.',
            {'count': left},
          )
        : tr('Your coach has shared all their thoughts this game'),
    child: PxPressable(
      key: const ValueKey('coach-hint'),
      onPressed: onPressed,
      enabled: onPressed != null,
      builder: (context, s) {
        final on = onPressed != null;
        final color = !on
            ? AppColors.border
            : s.active
            ? AppColors.textPrimary
            : accent;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: Px.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PxIcon(PxIcons.bulb, size: 10, color: color),
              const SizedBox(width: 4),
              Text('$left', style: AppType.mono(color: color, height: 1)),
            ],
          ),
        );
      },
    ),
  );
}

class _HideButton extends StatelessWidget {
  const _HideButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('Hide the coach for this game'),
    child: PxPressable(
      onPressed: onPressed,
      builder: (context, s) => Padding(
        padding: const EdgeInsets.all(2),
        child: PxIcon(
          PxIcons.close,
          size: 10,
          color: s.active ? AppColors.textPrimary : AppColors.textSecondary,
        ),
      ),
    ),
  );
}
