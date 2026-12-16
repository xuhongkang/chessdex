import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/widgets/settings_dialog.dart';
import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_pick.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/widgets/agnes_key_dialog.dart';
import 'package:chessdex/ui/widgets/coach_panel.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/automation/selectors/selector_pack.dart';
import 'package:chessdex/practice/practice_opponents.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/widgets/opponent_widgets.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/searching_overlay.dart';
import 'package:chessdex/ui/widgets/stockfish_install_dialog.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';

/// "Player select": player card, mode tiles, big START.
class LobbyScreen extends ConsumerStatefulWidget {
  const LobbyScreen({super.key});

  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  GameSession? _bound;
  VoidCallback? _listener;
  SessionPhase? _phase;
  final _sections = _Sections();

  @override
  void dispose() {
    if (_bound != null && _listener != null) {
      _bound!.removeListener(_listener!);
    }
    _sections.dispose();
    super.dispose();
  }

  void _bind(GameSession session) {
    if (_bound == session) return;
    if (_bound != null && _listener != null) {
      _bound!.removeListener(_listener!);
    }
    _bound = session;
    // Only leave for /game when play() starts a match — not when the
    // previous game is still marked playing and a card notifies listeners.
    _phase = session.phase;
    _listener = () {
      if (!mounted) return;
      final was = _phase;
      _phase = session.phase;
      if (session.phase == SessionPhase.playing &&
          was != SessionPhase.playing) {
        context.go('/game');
      }
    };
    session.addListener(_listener!);
  }

  Future<void> _start(GameSession session, bool practice) async {
    if (practice) {
      final ready = await ensureStockfishInstalled(context);
      if (!ready) return;
    }
    await session.play();
    if (mounted && session.phase == SessionPhase.playing) {
      context.go('/game');
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(appControllerProvider);
    final session = controller.session;
    if (session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }
    _bind(session);

    final practice = controller.platform?.isPractice == true;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final searching = session.phase == SessionPhase.searching;
        final selected = session.selectedTimeControl;

        final player = _PlayerCard(session: session, practice: practice);
        final options = _ModeSelect(
          session: session,
          practice: practice,
          sections: _sections,
        );
        final start = PxButton(
          title: practice
              ? tr('Play {name}', {'name': session.practiceOpponent.shownName})
              : tr('Play'),
          subtitle: selected?.label ?? tr('Pick a time control'),
          primary: true,
          enabled: selected != null,
          autofocus: true,
          onPressed: () => _start(session, practice),
        );
        final ready = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            start,
            const SizedBox(height: 8),
            PxKeyHints([
              tr('WASD / ARROWS CHOOSE'),
              tr('ENTER PICK'),
              tr('ESC BACK'),
            ]),
          ],
        );
        final error = session.errorMessage == null
            ? null
            : PxBox(
                edge: AppColors.accentHot,
                padding: const EdgeInsets.all(10),
                child: Text(
                  session.errorMessage!,
                  style: AppType.bodyPrimary(
                    size: AppType.minBody,
                    color: AppColors.accentHot,
                  ),
                ),
              );

        return PxScaffold(
          dex: DexSize.full,
          onBack: searching ? () => unawaited(session.cancelSearch()) : null,
          top: PxTopBar(
            title: controller.platform?.displayName ?? tr('Lobby'),
            onBack: () => context.go('/'),
            actions: const [SettingsButton()],
          ),
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 820;
                  final body = wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 300,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  player,
                                  const SizedBox(height: 16),
                                  Flexible(
                                    child: SingleChildScrollView(
                                      child: _Loadout(
                                        session: session,
                                        practice: practice,
                                        sections: _sections,
                                      ),
                                    ),
                                  ),
                                  if (error != null) ...[
                                    const SizedBox(height: 16),
                                    error,
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      child: options,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ready,
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    player,
                                    if (error != null) ...[
                                      const SizedBox(height: 12),
                                      error,
                                    ],
                                    const SizedBox(height: 20),
                                    options,
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _Loadout(
                              session: session,
                              practice: practice,
                              sections: _sections,
                              compact: true,
                            ),
                            const SizedBox(height: 8),
                            start,
                          ],
                        );
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
                        child: FocusTraversalGroup(child: body),
                      ),
                    ),
                  );
                },
              ),
              if (searching)
                Positioned.fill(
                  child: SearchingOverlay(
                    timeLabel: practice
                        ? '${session.practiceOpponent.shownName} · ${selected?.label ?? ''}'
                        : selected?.label,
                    onCancel: session.cancelSearch,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Anchors for the lobby sections, so the selection panel can jump to them,
/// and the current pick in each, so the keyboard lands on it.
class _Sections {
  final opponent = GlobalKey(debugLabel: 'opponent');
  final time = GlobalKey(debugLabel: 'time');
  final coach = GlobalKey(debugLabel: 'coach');
  final opponentPick = FocusNode(debugLabel: 'opponent pick');
  final timePick = FocusNode(debugLabel: 'time pick');
  final coachPick = FocusNode(debugLabel: 'coach pick');

  void reveal(GlobalKey key, FocusNode pick) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    pick.requestFocus();
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void dispose() {
    opponentPick.dispose();
    timePick.dispose();
    coachPick.dispose();
  }
}

class _ModeSelect extends StatelessWidget {
  const _ModeSelect({
    required this.session,
    required this.practice,
    required this.sections,
  });

  final GameSession session;
  final bool practice;
  final _Sections sections;

  @override
  Widget build(BuildContext context) {
    final timeControls = session.adapter.timeControls();
    final selected = session.selectedTimeControl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (practice) ...[
          _OpponentSelect(
            key: sections.opponent,
            session: session,
            pick: sections.opponentPick,
          ),
          const SizedBox(height: 28),
        ],
        PxHeader(tr('Time control'), key: sections.time),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, tc) in timeControls.indexed)
              PxChip(
                label: tc.label,
                autofocus: selected == null && i == 0,
                focusNode: (selected == null ? i == 0 : selected.id == tc.id)
                    ? sections.timePick
                    : null,
                numeric: tc.label.contains(RegExp(r'\d')),
                width: 128,
                focusOnHover: true,
                selected: selected?.id == tc.id,
                onPressed: () => session.selectTimeControl(tc),
              ),
          ],
        ),
        const SizedBox(height: 28),
        _CoachSelect(
          key: sections.coach,
          pick: sections.coachPick,
          session: session,
          practice: practice,
        ),
      ],
    );
  }
}

/// What is picked right now: opponent, time and coach. Stays in view while
/// the long lists scroll; tapping a row jumps to its section.
class _Loadout extends StatelessWidget {
  const _Loadout({
    required this.session,
    required this.practice,
    required this.sections,
    this.compact = false,
  });

  final GameSession session;
  final bool practice;
  final _Sections sections;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppSettings.instance,
        PracticeProgress.instance,
      ]),
      builder: (context, _) {
        final o = session.practiceOpponent;
        final tc = session.selectedTimeControl;
        final coach = CoachId.lookup(AppSettings.instance.coach);
        final rows = <Widget>[
          if (practice)
            _LoadoutRow(
              key: const ValueKey('loadout-opponent'),
              kind: compact ? tr('VS') : tr('Opponent'),
              title: o.shownName,
              detail: compact
                  ? null
                  : tr('{tier} TIER', {'tier': o.tier.label.toUpperCase()}),
              extra: compact ? null : tr('ELO {rating}', {'rating': o.rating}),
              accent: o.tier.accent,
              leading: OpponentPortrait(opponent: o, size: compact ? 28 : 40),
              trailing: compact ? null : PxSprite(o.tier.emblem, size: 28),
              compact: compact,
              onTap: () =>
                  sections.reveal(sections.opponent, sections.opponentPick),
            ),
          _LoadoutRow(
            key: const ValueKey('loadout-time'),
            kind: tr('Time'),
            title: tc?.label ?? tr('Not picked'),
            detail: compact
                ? null
                : (tc == null ? tr('Pick one below') : _tcBlurb(tc)),
            accent: AppColors.accent,
            leading: _LoadoutIcon(icon: PxIcons.clock, size: compact ? 28 : 40),
            compact: compact,
            onTap: () => sections.reveal(sections.time, sections.timePick),
          ),
          _LoadoutRow(
            key: const ValueKey('loadout-coach'),
            kind: tr('Coach'),
            title: coach?.shownName ?? tr('No coach'),
            detail: compact ? null : (coach?.role ?? tr('A quiet game')),
            accent: coach?.accent ?? AppColors.textSecondary,
            leading: coach == null
                ? _LoadoutIcon(icon: PxIcons.close, size: compact ? 28 : 40)
                : CoachPortrait(coach: coach, size: compact ? 28 : 40),
            compact: compact,
            onTap: () => sections.reveal(sections.coach, sections.coachPick),
          ),
        ];
        if (compact) {
          return Row(
            key: const ValueKey('loadout'),
            children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: r),
              ],
            ],
          );
        }
        return PxPanel(
          key: const ValueKey('loadout'),
          title: tr('Selected'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                r,
              ],
            ],
          ),
        );
      },
    );
  }

  static String _tcBlurb(TimeControlOption tc) {
    if (tc.id == 'unlimited') return tr('No clock');
    if (tc.increment > 0) {
      return tr('{minutes} min each + {seconds}s a move', {
        'minutes': tc.minutes,
        'seconds': tc.increment,
      });
    }
    return tr('{minutes} min each', {'minutes': tc.minutes});
  }
}

class _LoadoutIcon extends StatelessWidget {
  const _LoadoutIcon({required this.icon, required this.size});

  final PxIcons icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return PxBox(
      fill: PixelPalette.ink,
      edge: AppColors.border,
      padding: EdgeInsets.zero,
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: PxIcon(icon, size: size * 0.4, color: AppColors.textSecondary),
        ),
      ),
    );
  }
}

class _LoadoutRow extends StatelessWidget {
  const _LoadoutRow({
    super.key,
    required this.kind,
    required this.title,
    required this.accent,
    required this.leading,
    required this.compact,
    required this.onTap,
    this.detail,
    this.extra,
    this.trailing,
  });

  final String kind;
  final String title;
  final String? detail;
  final String? extra;
  final Color accent;
  final Widget leading;
  final Widget? trailing;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PxPressable(
      onPressed: onTap,
      focusOnHover: true,
      builder: (context, s) => PxBox(
        fill: AppColors.surface,
        edge: s.active ? accent : AppColors.border,
        pressed: s.pressed,
        padding: EdgeInsets.all(compact ? 4 : 6),
        child: Row(
          children: [
            leading,
            SizedBox(width: compact ? 6 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(kind.toUpperCase(), style: AppType.label(color: accent)),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyPrimary(
                      size: AppType.minBody,
                      weight: FontWeight.w700,
                    ),
                  ),
                  for (final line in [detail, extra])
                    if (line != null)
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(),
                      ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Practice opponents in skill tiers. Each tier mixes all kinds of people;
/// beating two of them opens the next tier.
class _OpponentSelect extends StatelessWidget {
  const _OpponentSelect({super.key, required this.session, required this.pick});

  final GameSession session;
  final FocusNode pick;

  @override
  Widget build(BuildContext context) {
    final progress = PracticeProgress.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([progress, AppSettings.instance]),
      builder: (context, _) {
        final picked = session.practiceOpponent;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PxHeader(tr('Opponent'), accent: AppColors.accentBlue),
            const SizedBox(height: 8),
            Text(
              trn(
                PracticeTier.winsToAdvance,
                'Climb the tiers: beat {n} player '
                    'in a tier to unlock the next. Good and bad players are '
                    'everywhere, from your cousin to the park.',
                'Climb the tiers: beat {n} players '
                    'in a tier to unlock the next. Good and bad players are '
                    'everywhere, from your cousin to the park.',
              ),
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
            const SizedBox(height: 12),
            _OpponentProfile(
              opponent: picked,
              beaten: progress.hasBeaten(picked),
            ),
            for (final t in PracticeTier.values) ...[
              const SizedBox(height: 16),
              _TierHeader(tier: t, progress: progress),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 12.0;
                  final fit = ((box.maxWidth + gap) / (150 + gap)).floor();
                  final cols = fit >= 4 ? 4 : 2;
                  final width = (box.maxWidth - gap * (cols - 1)) / cols;
                  final open = progress.unlocked(t);
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final o in PracticeOpponent.inTier(t))
                        _OpponentTile(
                          opponent: o,
                          width: width,
                          selected: o == picked,
                          focusNode: o == picked ? pick : null,
                          locked: !open,
                          beaten: progress.hasBeaten(o),
                          onPressed: () => session.selectPracticeOpponent(o),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TierHeader extends StatelessWidget {
  const _TierHeader({required this.tier, required this.progress});

  final PracticeTier tier;
  final PracticeProgress progress;

  @override
  Widget build(BuildContext context) {
    final open = progress.unlocked(tier);
    final wins = progress.winsIn(tier);
    final prev = tier.previous;
    final status = !open
        ? tr('Beat {count} in {tier} to unlock', {
            'count': PracticeTier.winsToAdvance,
            'tier': prev!.label,
          })
        : tier == PracticeTier.values.last
        ? trn(wins, '{n} beaten', '{n} beaten')
        : wins >= PracticeTier.winsToAdvance
        ? tr('Cleared')
        : tr('{wins}/{total} wins to advance', {
            'wins': wins,
            'total': PracticeTier.winsToAdvance,
          });
    final done = open && wins >= PracticeTier.winsToAdvance;
    return Row(
      key: ValueKey('tier-${tier.name}'),
      children: [
        Opacity(
          opacity: open ? 1 : 0.35,
          child: PxSprite(tier.emblem, size: 40),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    tr('{tier} TIER', {'tier': tier.label.toUpperCase()}),
                    style: AppType.label(
                      color: open ? tier.accent : AppColors.textSecondary,
                    ),
                  ),
                  if (!open)
                    const PxIcon(
                      PxIcons.lock,
                      size: 10,
                      color: AppColors.textSecondary,
                    ),
                  Text(
                    status.toUpperCase(),
                    style: AppType.label(
                      color: done
                          ? AppColors.accentGreen
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Text(
                tier.blurb,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodySecondary(size: AppType.minBody),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The picked opponent up close: who they are, how they learned, a fun
/// fact, and a rough guess at their strength.
class _OpponentProfile extends StatelessWidget {
  const _OpponentProfile({required this.opponent, required this.beaten});

  final PracticeOpponent opponent;
  final bool beaten;

  @override
  Widget build(BuildContext context) {
    final o = opponent;
    final body = AppType.bodyPrimary(size: AppType.minBody, height: 1.3);
    final dim = AppType.bodySecondary(size: AppType.minBody, height: 1.3);
    return PxBox(
      key: const ValueKey('opponent-profile'),
      fill: AppColors.surfaceElevated,
      edge: o.accent,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OpponentPortrait(opponent: o, size: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        o.shownName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyPrimary(
                          size: AppType.title,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (beaten) ...[
                      const SizedBox(width: 8),
                      const PxIcon(
                        PxIcons.check,
                        size: 12,
                        color: AppColors.accentGreen,
                      ),
                    ],
                  ],
                ),
                Text(o.role, style: dim),
                const SizedBox(height: 6),
                TagRow([
                  for (final (i, t) in o.tags.indexed)
                    TagChip(t, color: i == 0 ? o.tier.accent : null),
                ]),
                const SizedBox(height: 6),
                _Elo(
                  o.rating,
                  color: o.tier.accent,
                  key: const ValueKey('opponent-elo'),
                ),
                const SizedBox(height: 6),
                Text(o.blurb, style: body),
                const SizedBox(height: 4),
                Text(o.background, style: dim),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: tr('Fun fact: '),
                        style: body.copyWith(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: o.funFact, style: dim),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpponentTile extends StatelessWidget {
  const _OpponentTile({
    required this.opponent,
    required this.width,
    required this.selected,
    required this.locked,
    required this.beaten,
    required this.onPressed,
    this.focusNode,
  });

  final FocusNode? focusNode;
  final PracticeOpponent opponent;
  final double width;
  final bool selected;
  final bool locked;
  final bool beaten;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final o = opponent;
    final narrow = width < 190;
    final tile = PxPressable(
      key: ValueKey('opponent-${o.name}'),
      focusNode: focusNode,
      onPressed: locked ? null : onPressed,
      focusOnHover: !locked,
      builder: (context, s) => SizedBox(
        width: width,
        child: PxBox(
          fill: selected ? AppColors.surfaceElevated : AppColors.surface,
          edge: selected || s.active ? o.accent : AppColors.border,
          edgeWidth: selected ? Px.borderThick : Px.border,
          pressed: s.pressed,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Opacity(
                opacity: locked ? 0.3 : 1,
                child: OpponentPortrait(opponent: o, size: narrow ? 34 : 44),
              ),
              SizedBox(width: narrow ? 6 : 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            o.shownName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyPrimary(
                              size: AppType.minBody,
                              weight: FontWeight.w700,
                              color: locked ? AppColors.textSecondary : null,
                            ),
                          ),
                        ),
                        if (beaten) ...[
                          const SizedBox(width: 4),
                          const PxIcon(
                            PxIcons.check,
                            size: 10,
                            color: AppColors.accentGreen,
                          ),
                        ],
                      ],
                    ),
                    if (locked)
                      Text(
                        tr('LOCKED'),
                        key: ValueKey('opponent-rating-${o.name}'),
                        maxLines: 1,
                        style: AppType.label(),
                      )
                    else
                      _Elo(
                        o.rating,
                        color: o.tier.accent,
                        key: ValueKey('opponent-rating-${o.name}'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Tooltip(
      message: locked
          ? tr('Unlock the {tier} tier first.', {'tier': o.tier.label})
          : '${o.role} · ${o.tags.join(', ')}\n${o.blurb}',
      child: locked
          ? MouseRegion(cursor: SystemMouseCursors.forbidden, child: tile)
          : tile,
    );
  }
}

class _CoachSelect extends StatefulWidget {
  const _CoachSelect({
    super.key,
    required this.pick,
    required this.session,
    required this.practice,
  });

  final FocusNode pick;
  final GameSession session;
  final bool practice;

  @override
  State<_CoachSelect> createState() => _CoachSelectState();
}

class _CoachSelectState extends State<_CoachSelect> {
  /// The objective the coach list is filtered by (null: every coach).
  Objective? _filter;

  bool get _recommend => recommendFundamentals(
    practice: widget.practice,
    beaten: PracticeProgress.instance.beaten,
    profile: widget.session.profile,
  );

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final keys = AgnesKeyStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, keys]),
      builder: (context, _) {
        maybeOfferAgnesKey(context);
        final picked = CoachId.lookup(settings.coach);
        final recommend = _recommend;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: PxHeader(tr('Coach'), accent: AppColors.accentGreen),
                ),
                PxChip(
                  key: const ValueKey('coach-ai'),
                  label: keys.hasKey ? tr('AI DIALOGUE ON') : tr('ADD AI KEY'),
                  selected: keys.hasKey,
                  accent: AppColors.accentGreen,
                  onPressed: () => showAgnesKeyDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'Pick what you want to train, then a coach who trains it. '
                'Their objectives become yours for the game, with quick '
                'checks and live tasks.',
              ),
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final o in Objective.values)
                  _ObjectiveFilter(
                    objective: o,
                    selected: _filter == o,
                    recommended: recommend && o == Objective.fundamentals,
                    onPressed: () =>
                        setState(() => _filter = _filter == o ? null : o),
                  ),
              ],
            ),
            if (_filter case final o?) ...[
              const SizedBox(height: 8),
              Text(
                '${o.label}: ${o.credited} ${o.blurb}',
                key: const ValueKey('coach-filter-note'),
                style: AppType.bodySecondary(size: AppType.minBody),
              ),
            ],
            const SizedBox(height: 12),
            for (final c in [...coachesFor(_filter), null]) ...[
              _CoachTile(
                coach: c,
                selected: picked == c,
                focusNode: picked == c ? widget.pick : null,
                onPressed: () => settings.update(coach: c?.name ?? 'none'),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

/// An objective chip that filters the coach list, with a small
/// RECOMMENDED tab in its top-right corner for newer players.
class _ObjectiveFilter extends StatelessWidget {
  const _ObjectiveFilter({
    required this.objective,
    required this.selected,
    required this.recommended,
    required this.onPressed,
  });

  final Objective objective;
  final bool selected;
  final bool recommended;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = objectiveAccent(objective);
    final chip = Tooltip(
      message: '${objective.credited}\n${objective.blurb}',
      waitDuration: const Duration(milliseconds: 600),
      child: PxChip(
        key: ValueKey('coach-filter-${objective.name}'),
        label: objective.chip,
        leading: PxSprite(objectiveSprite(objective), size: 12),
        selected: selected,
        accent: accent,
        focusOnHover: true,
        onPressed: onPressed,
      ),
    );
    if (!recommended) return chip;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        chip,
        Positioned(
          top: -6,
          right: -4,
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('coach-filter-recommended'),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              color: AppColors.accent,
              child: Text(
                tr('RECOMMENDED'),
                style: AppType.label(
                  size: AppType.minCaption,
                  color: PixelPalette.ink,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One coach per full-width row: portrait, then name, role, and their
/// objectives on a single line under them.
class _CoachTile extends StatelessWidget {
  const _CoachTile({
    required this.coach,
    required this.selected,
    required this.onPressed,
    this.focusNode,
  });

  final FocusNode? focusNode;

  final CoachId? coach;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = coach;
    final accent = c?.accent ?? AppColors.textSecondary;
    final tip = c == null
        ? tr('Play without a coach')
        : '${c.blurb}\n'
              '${c.objectives.map((t) => '${t.label}: ${t.blurb}').join('\n')}';
    final chips = TagRow(
      key: ValueKey('coach-tags-${c?.name ?? 'none'}'),
      c == null
          ? [TagChip(tr('Quiet game'))]
          : [for (final t in c.objectives) objectiveChip(t)],
      wrap: true,
    );
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 600),
      child: PxPressable(
        key: ValueKey('coach-${c?.name ?? 'none'}'),
        focusNode: focusNode,
        onPressed: onPressed,
        focusOnHover: true,
        builder: (context, s) => PxBox(
          fill: selected ? AppColors.surfaceElevated : AppColors.surface,
          edge: selected || s.active ? accent : AppColors.border,
          edgeWidth: selected ? Px.borderThick : Px.border,
          pressed: s.pressed,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              if (c != null)
                CoachPortrait(coach: c, size: 48)
              else
                SizedBox.square(
                  dimension: 50,
                  child: Center(
                    child: PxIcon(PxIcons.close, size: 14, color: accent),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      c?.shownName ?? tr('No coach'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.bodyPrimary(
                        size: AppType.body,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      c?.role ?? tr('Just you and the board'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.bodySecondary(size: AppType.minBody),
                    ),
                    const SizedBox(height: 4),
                    chips,
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                PxIcon(PxIcons.check, size: 12, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.session, required this.practice});

  final GameSession session;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    final name = session.profile?.username ?? tr('Player');
    final lines = practice
        ? [
            tr('PRACTICE'),
            tr('HIGHEST TIER: {tier}', {
              'tier': PracticeProgress.instance.highest.label.toUpperCase(),
            }),
          ]
        : _ratingLines(session.profile);

    return PxPanel(
      title: tr('Player 1'),
      child: Row(
        children: [
          PxBox(
            fill: PixelPalette.ink,
            edge: AppColors.accent,
            padding: EdgeInsets.zero,
            child: SizedBox.square(
              dimension: 56,
              child: Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: AppType.display(size: 24, color: AppColors.accent),
                ),
              ),
            ),
          ),
          const SizedBox(width: Px.unit * 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyPrimary(
                    size: AppType.title,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (session.readingRatings)
                  PxLoader(
                    key: const ValueKey('ratings-loading'),
                    label: tr('Reading ratings'),
                    block: 6,
                    center: false,
                  )
                else
                  for (final l in lines) Text(l, style: AppType.label()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<String> _ratingLines(PlayerProfile? profile) {
  if (profile == null) return [tr('RATING UNAVAILABLE')];
  final r = profile.ratings;
  final out = <String>[
    for (final k in const ['bullet', 'blitz', 'rapid'])
      if (r[k] case final v?)
        switch (k) {
          'bullet' => tr('BULLET {rating}', {'rating': v}),
          'blitz' => tr('BLITZ {rating}', {'rating': v}),
          _ => tr('RAPID {rating}', {'rating': v}),
        },
  ];
  if (out.isNotEmpty) return out;
  if (profile.rating != null) {
    return [
      tr('RATING {rating}', {'rating': profile.rating}),
    ];
  }
  return [tr('RATING UNAVAILABLE')];
}

/// "ELO 1240": label and value in one face and size, a tight gap between.
class _Elo extends StatelessWidget {
  const _Elo(this.rating, {super.key, required this.color});

  final int rating;
  final Color color;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: tr('ELO'),
          style: AppType.label(color: AppColors.textPrimary),
        ),
        const WidgetSpan(child: SizedBox(width: 4)),
        TextSpan(
          text: '$rating',
          style: AppType.label(color: color),
        ),
      ],
    ),
    textAlign: TextAlign.left,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}
