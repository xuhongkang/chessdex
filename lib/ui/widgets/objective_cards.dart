import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/objective_marks.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/keywords/keyword_registry.dart';
import 'package:chessdex/objectives/check_prompts.dart';
import 'package:chessdex/objectives/objective_engine.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objectives_controller.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/interactive_keywords.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Wash behind a card or task whose board marker is under the pointer.
final _markTint = AppColors.accentBlue.withValues(alpha: 0.14);

void _preview(
  GameSession session,
  String owner,
  Set<String> squares, [
  List<BoardArrow> arrows = const [],
]) {
  if (squares.isEmpty && arrows.isEmpty) {
    session.clearKeywordEffect(owner: owner);
    return;
  }
  session.setKeywordEffect(
    KeywordBoardEffect(
      mode: KeywordBoardMode.highlight,
      highlightSquares: squares,
      arrows: arrows,
    ),
    owner: owner,
  );
}

/// One objective, kept short so the panel never scrolls: the objective and
/// its branch on one line, then its top task. The rest of its tasks open
/// from the "+N" in the header.
class ObjectiveCard extends StatefulWidget {
  const ObjectiveCard({
    super.key,
    required this.session,
    required this.objective,
    this.compact = false,
  });

  final GameSession session;
  final Objective objective;
  final bool compact;

  @override
  State<ObjectiveCard> createState() => _ObjectiveCardState();
}

class _ObjectiveCardState extends State<ObjectiveCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final objective = widget.objective;
    final objs = session.objectives;
    final s = objs.stateOf(objective);
    final accent = objectiveAccent(objective);
    if (!s.awake) return _Dormant(objective: objective, note: s.sleep);

    final shown = _expanded ? s.tasks : s.tasks.take(1).toList();
    final more = s.tasks.length - shown.length + (_expanded ? 0 : s.hidden);
    return ValueListenableBuilder(
      valueListenable: objs.markFocus,
      builder: (context, focus, child) {
        final lit = s.armed.any((t) => focus.contains(t.key));
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: PxBox(
            key: ValueKey('objective-${objective.name}'),
            fill: lit
                ? Color.alphaBlend(_markTint, AppColors.surface)
                : AppColors.surface,
            edge: lit ? AppColors.accentBlue : AppColors.surfaceElevated,
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 5),
            child: child!,
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            objs: objs,
            state: s,
            accent: accent,
            more: more,
            expanded: _expanded,
            onToggle: s.tasks.length > 1 || s.hidden > 0
                ? () => setState(() => _expanded = !_expanded)
                : null,
          ),
          if (s.tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                tr('Nothing to do here yet.'),
                style: AppType.bodySecondary(size: AppType.minCaption),
              ),
            ),
          for (final t in shown)
            TaskTile(
              key: ValueKey('task-${t.key}'),
              task: t,
              session: session,
              accent: accent,
              fresh: objs.completedNow.contains(t.key),
              concise: true,
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.objs,
    required this.state,
    required this.accent,
    required this.more,
    required this.expanded,
    this.onToggle,
  });

  final ObjectivesController objs;
  final ObjectiveState state;
  final Color accent;
  final int more;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = state.objective;
    final branch = state.branchDef.title;
    return Row(
      children: [
        PxSprite(objectiveSprite(c), size: 16),
        const SizedBox(width: 6),
        if (AppSettings.instance.objectiveMarks) ...[
          Tooltip(
            message: tr('Its marker on the board'),
            child: MarkGlyph(
              c.index,
              key: ValueKey('objective-mark-${c.name}'),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Tooltip(
            message: state.boardBranch
                ? '${tr('The board\'s read until you answer the quick check.')}\n'
                      '${state.branchDef.theory}'
                : state.branchDef.theory,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${c.chip}  ',
                    style: AppType.label(color: accent),
                  ),
                  TextSpan(
                    text: branch,
                    style: AppType.bodySecondary(
                      size: AppType.minCaption,
                      color: state.boardBranch
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              key: ValueKey('objective-branch-${c.name}'),
            ),
          ),
        ),
        if (onToggle != null)
          Tooltip(
            message: expanded
                ? tr('Show the top task only')
                : tr('Show all tasks'),
            child: PxPressable(
              key: ValueKey('objective-more-${c.name}'),
              onPressed: onToggle,
              builder: (context, s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  expanded ? tr('LESS') : '+$more',
                  style: AppType.label(
                    color: s.active
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        if (!state.due && objs.checksEnabled)
          Tooltip(
            message: tr('Read it again now'),
            child: PxPressable(
              key: ValueKey('objective-reread-${c.name}'),
              onPressed: () => objs.askNow(c),
              builder: (context, s) => Padding(
                padding: const EdgeInsets.all(4),
                child: PxIcon(
                  PxIcons.replay,
                  size: 10,
                  color: s.active ? AppColors.textPrimary : AppColors.border,
                ),
              ),
            ),
          ),
        if (state.done > 0) ...[
          const SizedBox(width: 4),
          Text(
            '${state.done}',
            key: ValueKey('objective-done-${c.name}'),
            style: AppType.display(size: 16, color: AppColors.accentGreen),
          ),
          const SizedBox(width: 2),
          const PxIcon(PxIcons.check, size: 10, color: AppColors.accentGreen),
        ],
      ],
    );
  }
}

/// A sleeping objective: one dim line, its wake-up note in a tooltip.
class _Dormant extends StatelessWidget {
  const _Dormant({required this.objective, required this.note});

  final Objective objective;
  final String note;

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey('objective-asleep-${objective.name}'),
    padding: const EdgeInsets.only(bottom: 4),
    child: Tooltip(
      message: note,
      child: Row(
        children: [
          Opacity(
            opacity: 0.4,
            child: PxSprite(objectiveSprite(objective), size: 12),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${objective.chip}  ', style: AppType.label()),
                  TextSpan(
                    text: note,
                    style: AppType.bodySecondary(size: AppType.minCaption),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The recurring one-click read: a question and its answers, pinned above
/// the objectives and never blocking the board. ✕ moves it out of the way
/// for a couple of moves.
class QuickCheckBar extends StatelessWidget {
  const QuickCheckBar({
    super.key,
    required this.session,
    required this.objective,
  });

  final GameSession session;
  final Objective objective;

  @override
  Widget build(BuildContext context) {
    final objs = session.objectives;
    final s = objs.stateOf(objective);
    final question = s.prompt?.question ?? s.lens.def.check.question;
    final options = s.prompt?.options ?? s.lens.def.check.options;
    final stacked = options.any((o) => o.label.length > 11);
    final accent = objectiveAccent(objective);
    Widget key(CheckOption o) => _CheckKey(
      key: ValueKey('quick-${objective.name}-${o.id}'),
      label: o.label,
      accent: accent,
      wrap: stacked,
      onPressed: () {
        FeedbackSystem.instance.emit(FeedbackIntent.questConfirm);
        objs.answerCheck(objective, o.id);
      },
    );
    return Container(
          key: ValueKey('quick-check-${objective.name}'),
          padding: const EdgeInsets.fromLTRB(8, 6, 4, 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(
              left: BorderSide(color: accent, width: Px.borderThick),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PxSprite(objectiveSprite(objective), size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 12,
                    child: Text(
                      objective.chip,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: AppType.label(color: accent),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: tr(
                      'Quick check: one click, then the board shows its own read',
                    ),
                    child: PxBlink(
                      child: Container(width: 6, height: 6, color: accent),
                    ),
                  ),
                  const Spacer(),
                  Tooltip(
                    message: tr('Later (asks again in a couple of moves)'),
                    child: PxPressable(
                      key: ValueKey('quick-check-later-${objective.name}'),
                      onPressed: () {
                        FeedbackSystem.instance.emit(FeedbackIntent.questClose);
                        objs.snoozeCheck(objective);
                      },
                      builder: (context, p) => Padding(
                        padding: const EdgeInsets.all(4),
                        child: PxIcon(
                          PxIcons.close,
                          size: 10,
                          color: p.active
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: question,
                      style: AppType.bodyPrimary(
                        size: AppType.body,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (s.dueReason case final why?)
                      TextSpan(
                        text: '  $why',
                        style: AppType.bodySecondary(size: AppType.minCaption),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (stacked)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, o) in options.indexed) ...[
                      if (i > 0) const SizedBox(height: 6),
                      key(o),
                    ],
                  ],
                )
              else
                Row(
                  children: [
                    for (final (i, o) in options.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: key(o)),
                    ],
                  ],
                ),
            ],
          ),
        )
        .animate(key: ValueKey('quick-${objective.name}-${s.dueSince}'))
        .custom(
          duration: AppMotion.slow,
          builder: (context, t, child) => Transform.translate(
            offset: Offset(0, (1 - t) * 12),
            child: Opacity(opacity: t.clamp(0, 1), child: child),
          ),
        );
  }
}

class _CheckKey extends StatelessWidget {
  const _CheckKey({
    super.key,
    required this.label,
    required this.accent,
    required this.onPressed,
    this.wrap = false,
  });

  final String label;
  final Color accent;
  final VoidCallback onPressed;

  /// Long labels (task names) wrap instead of fading out.
  final bool wrap;

  @override
  Widget build(BuildContext context) => PxPressable(
    onPressed: onPressed,
    focusOnHover: true,
    builder: (context, s) => PxBox(
      fill: s.active ? accent : AppColors.surfaceElevated,
      edge: s.active ? PixelPalette.ink : accent,
      shadowDepth: Px.border,
      pressed: s.pressed,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Center(
        child: Text(
          label.toUpperCase(),
          maxLines: wrap ? 2 : 1,
          softWrap: wrap,
          textAlign: TextAlign.center,
          overflow: TextOverflow.fade,
          style: AppType.label(
            color: s.active ? PixelPalette.ink : AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

/// Task mode after a read, in stages: "You said X", then "Board says Y"
/// (agrees, disagrees or in between), then a tip, the board's facts and the
/// task the read leads to. Neutral: it reports the board, it never says what
/// to play. Hovering shows the board's squares. It closes itself after a
/// while (hovering pauses it); a thin bar shows the time left.
class ReadFeedbackCard extends StatefulWidget {
  const ReadFeedbackCard({
    super.key,
    required this.session,
    required this.objective,
    this.compact = false,
  });

  final GameSession session;
  final Objective objective;

  /// Phones pin the card above the tabs: answer and tip only.
  final bool compact;

  static const step = Duration(milliseconds: 450);

  /// How long the card stays before it closes itself: long enough to read
  /// the tip once all the stages are in.
  static Duration lingerFor(CheckFeedback f) => Duration(
    milliseconds: (6000 + 45 * (f.tip.length + f.you.length))
        .clamp(8000, 16000)
        .toInt(),
  );

  @override
  State<ReadFeedbackCard> createState() => _ReadFeedbackCardState();
}

class _ReadFeedbackCardState extends State<ReadFeedbackCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _life = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _close();
    });
  int? _ply;

  void _close() {
    widget.session.clearKeywordEffect(owner: 'objective-read');
    widget.session.objectives.dismissFeedback(widget.objective);
  }

  void _arm() {
    final f = widget.session.objectives.stateOf(widget.objective).feedback;
    if (f == null || f.ply == _ply) return;
    _ply = f.ply;
    _life
      ..duration = ReadFeedbackCard.lingerFor(f)
      ..forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(ReadFeedbackCard old) {
    super.didUpdateWidget(old);
    _arm();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final objective = widget.objective;
    final compact = widget.compact;
    const step = ReadFeedbackCard.step;
    final objs = session.objectives;
    final s = objs.stateOf(objective);
    final f = s.feedback;
    if (f == null) return const SizedBox.shrink();
    final accent = objectiveAccent(objective);
    final (verdict, tone) = switch (f.agrees) {
      true => (tr('BOARD AGREES'), AppColors.accentGreen),
      false => (
        tr('BOARD SAYS {answer}', {'answer': f.board?.toUpperCase() ?? '?'}),
        AppColors.accentHot,
      ),
      null => (
        f.board == null
            ? tr('BOARD: IN BETWEEN')
            : tr('BOARD SAYS {answer}', {'answer': f.board!.toUpperCase()}),
        AppColors.textSecondary,
      ),
    };
    Widget stage(int i, Widget child) => child
        .animate(delay: step * i)
        .fadeIn(duration: AppMotion.fast)
        .slideX(begin: -0.15, end: 0, duration: AppMotion.fast);

    Widget board = Text(
      verdict,
      key: ValueKey('feedback-board-${objective.name}'),
      style: AppType.label(color: tone),
    );
    board = switch (f.agrees) {
      false => board.animate(delay: step * 2).shakeX(hz: 5, amount: 2),
      true =>
        board
            .animate(delay: step * 2)
            .scaleXY(begin: 1.3, end: 1, duration: AppMotion.fast),
      null => board,
    };
    final next = compact ? null : s.tasks.where((t) => !t.done).firstOrNull;

    return MouseRegion(
          cursor: SystemMouseCursors.help,
          onEnter: (_) {
            _life.stop();
            _preview(session, 'objective-read', f.squares);
          },
          onExit: (_) {
            if (_life.value < 1) _life.forward();
            session.clearKeywordEffect(owner: 'objective-read');
          },
          child: Tooltip(
            message: f.facts.isEmpty ? f.question : '${f.question}\n${f.facts}',
            waitDuration: const Duration(milliseconds: 700),
            child: Container(
              key: ValueKey('objective-verdict-${objective.name}'),
              padding: const EdgeInsets.fromLTRB(8, 4, 4, 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  left: BorderSide(color: accent, width: Px.borderThick),
                ),
              ),
              child: Column(
                key: ValueKey('feedback-${objective.name}-${f.ply}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PxSprite(objectiveSprite(objective), size: 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            stage(
                              0,
                              Text(
                                tr('YOU SAID {answer}', {
                                  'answer': f.you.toUpperCase(),
                                }),
                                style: AppType.label(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            stage(1, board),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      _CheckKey(
                        key: ValueKey('feedback-ok-${objective.name}'),
                        label: tr('Got it'),
                        accent: accent,
                        onPressed: () {
                          FeedbackSystem.instance.emit(
                            FeedbackIntent.questClose,
                          );
                          _close();
                        },
                      ),
                    ],
                  ),
                  if (f.tip.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    stage(
                      2,
                      Text(
                        f.tip,
                        key: ValueKey('feedback-tip-${objective.name}'),
                        style: AppType.bodyPrimary(
                          size: AppType.minBody,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                  if (next != null)
                    stage(
                      3,
                      Row(
                        key: ValueKey('feedback-next-${objective.name}'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              tr('NEXT'),
                              style: AppType.label(color: accent),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TaskTile(
                              task: next,
                              session: session,
                              accent: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  AnimatedBuilder(
                    animation: _life,
                    builder: (context, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        key: ValueKey('feedback-timer-${objective.name}'),
                        widthFactor: 1 - _life.value,
                        child: Container(height: 2, color: AppColors.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .animate(key: ValueKey('read-${objective.name}-${f.ply}'))
        .custom(
          duration: AppMotion.slow,
          builder: (context, t, child) => Transform.translate(
            offset: Offset(0, (1 - t) * 12),
            child: Opacity(opacity: t.clamp(0, 1), child: child),
          ),
        );
  }
}

/// One live task. Hovering shows its squares on the board; keywords in the
/// text still teach themselves.
class TaskTile extends StatefulWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.session,
    required this.accent,
    this.fresh = false,
    this.concise = false,
  });

  final LiveTask task;
  final GameSession session;
  final Color accent;

  /// Clamp long task text (the short objective card).
  /// The short title instead of the full sentence (the objectives list);
  /// the sentence moves to the tooltip.
  final bool concise;

  /// Completed on this refresh (shimmers once).
  final bool fresh;

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  static const _owner = 'task';
  bool _hover = false;

  void _engage() {
    final t = widget.task;
    if (t.squares.isNotEmpty || t.arrows.isNotEmpty) {
      _preview(widget.session, _owner, t.squares, t.arrows);
      FeedbackSystem.instance.emit(FeedbackIntent.keywordBoardEngage);
      return;
    }
    final effect = KeywordRegistry.highlightOnlyFromText(
      t.text,
      widget.session.chess,
    );
    if (effect.mode == KeywordBoardMode.none) return;
    widget.session.setKeywordEffect(effect, owner: _owner);
  }

  void _clear() => widget.session.clearKeywordEffect(owner: _owner);

  @override
  void dispose() {
    if (_hover) _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final (icon, color) = switch (t.status) {
      TaskStatus.done => (PxIcons.check, AppColors.accentGreen),
      TaskStatus.alert => (null, AppColors.accentHot),
      TaskStatus.ok => (PxIcons.check, AppColors.border),
      TaskStatus.open => (null, AppColors.border),
    };
    Widget tile = MouseRegion(
      onEnter: (_) {
        setState(() => _hover = true);
        FeedbackSystem.instance.emit(FeedbackIntent.uiHover);
        _engage();
      },
      onExit: (_) {
        setState(() => _hover = false);
        _clear();
      },
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Tooltip(
          message: widget.concise
              ? '${t.text}\n${t.id.why}'
              : '${t.id.title}\n${t.id.why}',
          waitDuration: const Duration(milliseconds: 700),
          child: ValueListenableBuilder(
            valueListenable: widget.session.objectives.markFocus,
            builder: (context, focus, child) {
              final lit = focus.contains(t.key);
              return Container(
                key: lit ? ValueKey('task-lit-${t.key}') : null,
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                decoration: BoxDecoration(
                  color: _hover
                      ? AppColors.surfaceElevated
                      : lit
                      ? Color.alphaBlend(_markTint, PixelPalette.ink)
                      : PixelPalette.ink,
                  border: Border(
                    left: BorderSide(
                      color: lit ? AppColors.accentBlue : Colors.transparent,
                      width: Px.border,
                    ),
                  ),
                ),
                child: child,
              );
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 1),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.done ? color : null,
                    border: Border.all(color: color, width: Px.border),
                  ),
                  child: t.status == TaskStatus.alert
                      ? Text(
                          '!',
                          style: AppType.display(
                            size: 8,
                            color: color,
                            height: 1,
                          ),
                        )
                      : icon == null
                      ? null
                      : PxIcon(
                          icon,
                          size: 8,
                          color: t.done ? PixelPalette.ink : color,
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InteractiveKeywordText(
                    text: widget.concise ? t.id.title : t.text,
                    session: widget.session,
                    baseStyle: AppType.bodyPrimary(
                      size: AppType.minBody,
                      height: 1.15,
                      decoration: t.done ? TextDecoration.lineThrough : null,
                      color: t.done
                          ? AppColors.textSecondary
                          : (t.status == TaskStatus.ok
                                ? AppColors.textSecondary
                                : AppColors.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.fresh) {
      tile = tile
          .animate()
          .shimmer(color: AppColors.accentGreen, duration: 900.ms)
          .scaleXY(
            begin: 1.04,
            end: 1,
            duration: AppMotion.normal,
            curve: Curves.easeOutBack,
          );
    }
    return tile;
  }
}
