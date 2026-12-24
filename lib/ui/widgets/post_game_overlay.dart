import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/game_text.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_director.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/i18n/opening_names.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/game_feedback_watcher.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/coach_panel.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Results screen over the final position.
class PostGameOverlay extends StatelessWidget {
  const PostGameOverlay({
    super.key,
    required this.session,
    required this.onPlayAgain,
    required this.onReplay,
    required this.onLobby,
    this.onScout,
  });

  final GameSession session;
  final VoidCallback onPlayAgain;

  /// Opens this game in Playback.
  final VoidCallback onReplay;
  final VoidCallback onLobby;

  /// Scouts the opponent of a finished online game; null in practice.
  final VoidCallback? onScout;

  @override
  Widget build(BuildContext context) {
    final result = session.gameResult ?? '';
    final white = session.orientationWhite;
    final outcome = classifyResult(result, playerWhite: white);
    final (verdict, color) = switch (outcome) {
      FeedbackIntent.gameWin => (tr('VICTORY'), AppColors.accentGreen),
      FeedbackIntent.gameLose => (tr('DEFEAT'), AppColors.danger),
      FeedbackIntent.gameDraw => (tr('DRAW'), AppColors.accentBlue),
      _ => (tr('GAME OVER'), AppColors.accent),
    };
    final objs = session.objectives;
    final snap = objs.materialSnapshot(session.chess, white);
    final moves = (session.sanMoves.length + 1) ~/ 2;
    final line = objs.lastBookLine;
    final me = white ? 'w' : 'b';
    final them = white ? 'b' : 'w';

    Widget hero = switch (outcome) {
      FeedbackIntent.gameWin =>
        PxSprite('${me}K', size: 96)
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: 0, end: -8, duration: 420.ms, curve: Curves.easeOut),
      FeedbackIntent.gameLose =>
        PxSprite('${me}K', size: 96)
            .animate()
            .rotate(
              begin: 0,
              end: 0.25,
              delay: 300.ms,
              duration: 500.ms,
              curve: Curves.bounceOut,
            )
            .moveY(begin: 0, end: 16, delay: 300.ms, duration: 500.ms),
      _ => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PxSprite('${me}K', size: 80),
          const SizedBox(width: 8),
          PxSprite('${them}K', size: 80),
        ],
      ),
    };

    return ColoredBox(
      color: PixelPalette.ink.withValues(alpha: 0.82),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              type: MaterialType.transparency,
              child: PxBox(
                fill: PixelPalette.ink,
                edge: color,
                edgeWidth: Px.borderThick,
                shadowDepth: Px.drop * 2,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 112, child: Center(child: hero)),
                    const SizedBox(height: 8),
                    Text(
                          verdict,
                          textAlign: TextAlign.center,
                          style: AppType.display(
                            size: 32,
                            color: color,
                            height: 1,
                          ),
                        )
                        .animate()
                        .scale(
                          begin: const Offset(1.8, 1.8),
                          curve: AppMotion.pop,
                          duration: AppMotion.slow,
                        )
                        .fadeIn(duration: AppMotion.fast),
                    const SizedBox(height: 8),
                    Text(
                      GameText.result(result),
                      textAlign: TextAlign.center,
                      style: AppType.bodySecondary(size: AppType.body),
                    ),
                    const SizedBox(height: 16),
                    Row(
                          children: [
                            _Stat(label: tr('MOVES'), value: '$moves'),
                            const SizedBox(width: 8),
                            _Stat(
                              label: tr('MATERIAL'),
                              value: snap.deltaForPlayer > 0
                                  ? '+${snap.deltaForPlayer}'
                                  : '${snap.deltaForPlayer}',
                              color: snap.deltaForPlayer > 0
                                  ? AppColors.accentGreen
                                  : snap.deltaForPlayer < 0
                                  ? AppColors.danger
                                  : AppColors.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            _Stat(
                              label: tr('TASKS'),
                              value: '${objs.tasksDone}',
                              color: AppColors.accent,
                            ),
                          ],
                        )
                        .animate()
                        .fadeIn(delay: 200.ms, duration: AppMotion.normal),
                    if (session.coach.coach case final who?) ...[
                      const SizedBox(height: 12),
                      _CoachVerdict(coach: session.coach, who: who)
                          .animate()
                          .fadeIn(delay: 250.ms, duration: AppMotion.normal)
                          .moveY(begin: 6, end: 0, delay: 250.ms),
                    ],
                    if (session.unlockedTier case final tier?) ...[
                      const SizedBox(height: 12),
                      Row(
                            key: const ValueKey('tier-unlocked'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PxSprite(tier.emblem, size: 32),
                              const SizedBox(width: 8),
                              Text(
                                tr('{tier} TIER UNLOCKED', {
                                  'tier': tier.label.toUpperCase(),
                                }),
                                style: AppType.label(color: tier.accent),
                              ),
                            ],
                          )
                          .animate()
                          .fadeIn(delay: 280.ms, duration: AppMotion.normal)
                          .scale(
                            begin: const Offset(0.9, 0.9),
                            end: const Offset(1, 1),
                            delay: 280.ms,
                          ),
                    ],
                    if (line != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${line.eco}  ${OpeningNames.display(line.name)}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final (i, c) in objs.trained.indexed)
                          _ObjectiveTally(
                                objective: c,
                                done: objs.stateOf(c).done,
                              )
                              .animate()
                              .fadeIn(
                                delay: (300 + 80 * i).ms,
                                duration: AppMotion.fast,
                              )
                              .moveY(
                                begin: 8,
                                end: 0,
                                delay: (300 + 80 * i).ms,
                                duration: AppMotion.normal,
                              ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    PxButton(
                      title: tr('Play again'),
                      primary: true,
                      autofocus: true,
                      accent: color,
                      trailing: const PxIcon(
                        PxIcons.replay,
                        size: 16,
                        color: PixelPalette.ink,
                      ),
                      onPressed: onPlayAgain,
                    ),
                    if (onScout case final scout?) ...[
                      const SizedBox(height: 8),
                      PxButton(
                        key: const ValueKey('post-game-scout'),
                        title: tr('Scout opponent'),
                        dense: true,
                        accent: AppColors.accentBlue,
                        trailing: const PxIcon(
                          PxIcons.ghost,
                          size: 14,
                          color: AppColors.accentBlue,
                        ),
                        onPressed: scout,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: PxButton(
                            key: const ValueKey('post-game-replay'),
                            title: tr('Review & replay'),
                            dense: true,
                            onPressed: onReplay,
                          ),
                        ),
                        if (session.record case final record?) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: PxButton(
                              key: const ValueKey('post-game-share'),
                              title: tr('Share'),
                              dense: true,
                              accent: PixelPalette.cyan,
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: record.shareLink()),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      tr(
                                        'Link copied. Anyone with ChessDex can '
                                        'replay this game. It is also in '
                                        'Playback.',
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: PxButton(
                            title: tr('Lobby'),
                            dense: true,
                            onPressed: onLobby,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: AppMotion.normal);
  }
}

/// One objective's sprite and the tasks finished for it this game.
class _ObjectiveTally extends StatelessWidget {
  const _ObjectiveTally({required this.objective, required this.done});

  final Objective objective;
  final int done;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: trn(
      done,
      '{objective}: {n} task done',
      '{objective}: {n} tasks done',
      {'objective': objective.label},
    ),
    child: Column(
      key: ValueKey('post-game-objective-${objective.name}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        PxSprite(
          objectiveSprite(objective),
          size: 40,
          tint: done > 0 ? null : AppColors.surfaceElevated,
        ),
        const SizedBox(height: 4),
        TagChip(
          '${objective.chip} $done',
          color: done > 0 ? objectiveAccent(objective) : null,
        ),
      ],
    ),
  );
}

/// The coach's last word on the game, plus the takeaway it is based on.
class _CoachVerdict extends StatelessWidget {
  const _CoachVerdict({required this.coach, required this.who});

  final CoachDirector coach;
  final CoachId who;

  @override
  Widget build(BuildContext context) {
    final line = coach.current;
    final ending =
        line != null &&
        (line.cue == CoachCue.win ||
            line.cue == CoachCue.loss ||
            line.cue == CoachCue.draw);
    final style = AppType.bodyPrimary(size: AppType.body, height: 1.25);
    final review = coach.review;
    return PxBox(
      key: const ValueKey('post-game-coach'),
      fill: AppColors.surface,
      edge: who.accent,
      shadowDepth: 0,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoachPortrait(coach: who, size: 56),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  who.shownName.toUpperCase(),
                  style: AppType.label(color: who.accent),
                ),
                const SizedBox(height: 4),
                if (coach.thinking || !ending)
                  PxBlink(
                    key: const ValueKey('post-game-coach-thinking'),
                    child: Text(
                      '. . .',
                      style: style.copyWith(color: who.accent),
                    ),
                  )
                else
                  PxTypewriter(
                    key: ValueKey('post-game-coach-${coach.history.length}'),
                    text: line.text,
                    style: style,
                    charsPerSecond: 60,
                  ),
                if (review != null && review.text.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    review.text,
                    key: const ValueKey('post-game-review'),
                    style: AppType.bodySecondary(size: AppType.minBody),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.color = AppColors.textPrimary,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PxBox(
        fill: AppColors.surface,
        shadowDepth: 0,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(label, style: AppType.label()),
            const SizedBox(height: 6),
            Text(
              value,
              style: AppType.display(size: 16, color: color, height: 1),
            ),
          ],
        ),
      ),
    );
  }
}
