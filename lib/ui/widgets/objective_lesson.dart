import 'package:material_ui/material_ui.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/objective_cards.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Takes the book's place once the game leaves the book: one objective at
/// a time, in depth. The branch's plan and why, every live task in full
/// with its reason, and the last read beside the board's. Follows the
/// objective with the latest task activity unless one is picked.
class ObjectiveLesson extends StatefulWidget {
  const ObjectiveLesson({super.key, required this.session});

  final GameSession session;

  @override
  State<ObjectiveLesson> createState() => _ObjectiveLessonState();
}

class _ObjectiveLessonState extends State<ObjectiveLesson> {
  Objective? _picked;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final objs = session.objectives;
        final awake = [
          for (final c in objs.ordered)
            if (objs.stateOf(c).awake) c,
        ];
        if (awake.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                tr(
                  'Out of the book. Lessons start as soon as an objective '
                  'wakes up.',
                ),
                textAlign: TextAlign.center,
                style: AppType.bodySecondary(size: AppType.minBody),
              ),
            ),
          );
        }
        final current = awake.contains(_picked) ? _picked! : awake.first;
        final s = objs.stateOf(current);
        final accent = objectiveAccent(current);
        final branch = s.branchDef;
        final feedback = s.feedback;

        return ListView(
          key: const ValueKey('objective-lesson'),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in awake)
                  PxPressable(
                    key: ValueKey('lesson-pick-${c.name}'),
                    onPressed: () => setState(() => _picked = c),
                    builder: (context, p) => TagChip(
                      c.chip,
                      color: c == current || p.active
                          ? objectiveAccent(c)
                          : AppColors.border,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              branch.title,
              key: const ValueKey('lesson-branch'),
              style: AppType.display(size: 14, color: accent, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              branch.theory,
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
            const SizedBox(height: 10),
            Text(tr('TASKS'), style: AppType.label(color: accent)),
            if (s.armed.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  tr('Nothing to do here yet.'),
                  style: AppType.bodySecondary(size: AppType.minCaption),
                ),
              ),
            for (final t in s.armed) ...[
              TaskTile(
                key: ValueKey('lesson-task-${t.key}'),
                task: t,
                session: session,
                accent: accent,
                fresh: objs.completedNow.contains(t.key),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
                child: Text(
                  t.id.why,
                  style: AppType.bodySecondary(size: AppType.minCaption),
                ),
              ),
            ],
            if (feedback != null) ...[
              const SizedBox(height: 10),
              Text(tr('YOUR LAST READ'), style: AppType.label(color: accent)),
              const SizedBox(height: 4),
              Text(
                feedback.question,
                style: AppType.bodyPrimary(size: AppType.minBody),
              ),
              Text(
                tr('You said {you} · the board says {board}', {
                  'you': feedback.you,
                  'board': feedback.board ?? tr('in between'),
                }),
                key: const ValueKey('lesson-read'),
                style: AppType.bodySecondary(size: AppType.minBody),
              ),
              if (feedback.tip.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    feedback.tip,
                    style: AppType.bodySecondary(size: AppType.minCaption),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
