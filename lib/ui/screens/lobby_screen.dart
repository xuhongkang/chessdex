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
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/scouting/scout_store.dart';
import 'package:chessdex/ui/widgets/scout_dialog.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/widgets/opponent_widgets.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/searching_overlay.dart';
import 'package:chessdex/ui/widgets/stockfish_install_dialog.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';

/// Wide enough for browse + dossier; three panes once the start rail fits.
const _wideLobby = 900.0;
const _threePaneLobby = 1100.0;

/// The three picks a game needs, shown as peer tabs.
enum _Pick { opponents, time, coaches }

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

  /// Null until the player opens a tab; then that tab stays put.
  _Pick? _pick;

  /// Ghosts tab; null follows whether a ghost is picked.
  bool? _ghosts;

  PracticeTier? _tier;
  PracticeOpponent? _previewOpponent;
  Ghost? _previewGhost;
  CoachId? _previewCoach;
  bool _previewNoCoach = false;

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

  bool _showingGhosts(GameSession session) => _ghosts ?? session.ghost != null;

  PracticeTier _showingTier(GameSession session) =>
      _tier ?? session.practiceOpponent.tier;

  _Pick _showingPick(GameSession session, bool practice) {
    if (_pick != null) return _pick!;
    if (session.selectedTimeControl == null) return _Pick.time;
    return practice ? _Pick.opponents : _Pick.coaches;
  }

  void _openOpponents(GameSession session) {
    setState(() {
      _pick = _Pick.opponents;
      _ghosts = session.ghost != null;
      _tier = session.practiceOpponent.tier;
      _previewCoach = null;
      _previewNoCoach = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sections.reveal(_sections.opponent, _sections.opponentPick);
    });
  }

  void _openCoaches() {
    setState(() {
      _pick = _Pick.coaches;
      _previewOpponent = null;
      _previewGhost = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sections.reveal(_sections.coach, _sections.coachPick);
    });
  }

  void _openTime() {
    setState(() => _pick = _Pick.time);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sections.reveal(_sections.time, _sections.timePick);
    });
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

        final start = PxButton(
          title: practice
              ? tr('Play {name}', {'name': session.practiceName})
              : tr('Play'),
          primary: true,
          enabled: selected != null,
          autofocus: true,
          onPressed: () => _start(session, practice),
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
                  final wide = constraints.maxWidth >= _wideLobby;
                  final three = constraints.maxWidth >= _threePaneLobby;
                  final roomy = constraints.maxWidth >= _wideLobby;
                  final player = _PlayerCard(
                    session: session,
                    practice: practice,
                    compact: !wide,
                  );
                  final pick = _showingPick(session, practice);
                  final dossier = _Dossier(
                    session: session,
                    practice: practice,
                    pick: pick,
                    previewOpponent: _previewOpponent,
                    previewGhost: _previewGhost,
                    previewCoach: _previewCoach,
                    previewNoCoach: _previewNoCoach,
                    roomy: roomy,
                    compact: !wide,
                  );
                  final browse = _Browse(
                    session: session,
                    practice: practice,
                    sections: _sections,
                    pick: pick,
                    ghosts: _showingGhosts(session),
                    tier: _showingTier(session),
                    onBrowse: (next) => setState(() {
                      _pick = next;
                      _previewOpponent = null;
                      _previewGhost = null;
                      _previewCoach = null;
                      _previewNoCoach = false;
                    }),
                    onGhosts: () => setState(() {
                      _ghosts = true;
                      _previewOpponent = null;
                    }),
                    onTier: (t) => setState(() {
                      _ghosts = false;
                      _tier = t;
                      _previewGhost = null;
                    }),
                    onPreviewOpponent: (o) => setState(() {
                      _previewOpponent = o;
                      _previewGhost = null;
                      _pick = _Pick.opponents;
                    }),
                    onPreviewGhost: (g) => setState(() {
                      _previewGhost = g;
                      _previewOpponent = null;
                    }),
                    onPreviewCoach: (c) => setState(() {
                      _previewCoach = c;
                      _previewNoCoach = c == null;
                      _pick = _Pick.coaches;
                    }),
                    onPickedOpponent: () => setState(() {
                      _ghosts = false;
                      _previewGhost = null;
                    }),
                    onPickedGhost: () => setState(() {
                      _ghosts = true;
                      _previewOpponent = null;
                    }),
                    compact: !wide,
                    fill: three,
                  );
                  final loadout = _Loadout(
                    session: session,
                    practice: practice,
                    onOpponent: () => _openOpponents(session),
                    onTime: _openTime,
                    onCoach: _openCoaches,
                  );

                  final Widget panes;
                  if (three) {
                    panes = Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 272,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              player,
                              if (error != null) ...[
                                const SizedBox(height: 12),
                                error,
                              ],
                              const SizedBox(height: 12),
                              loadout,
                              const Spacer(),
                              SizedBox(width: double.infinity, child: start),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(child: browse),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 360,
                          child: SingleChildScrollView(child: dossier),
                        ),
                      ],
                    );
                  } else if (wide) {
                    panes = Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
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
                                      const SizedBox(height: 12),
                                      browse,
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(width: double.infinity, child: start),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 340,
                          child: SingleChildScrollView(child: dossier),
                        ),
                      ],
                    );
                  } else {
                    panes = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (error != null) ...[
                                  error,
                                  const SizedBox(height: 8),
                                ],
                                browse,
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 76),
                          child: SingleChildScrollView(child: dossier),
                        ),
                        const SizedBox(height: 8),
                        _Loadout(
                          session: session,
                          practice: practice,
                          onOpponent: () => _openOpponents(session),
                          onTime: _openTime,
                          onCoach: _openCoaches,
                        ),
                        const SizedBox(height: 8),
                        start,
                      ],
                    );
                  }
                  final body = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: panes),
                      if (wide) ...[
                        const SizedBox(height: 8),
                        Text(
                          [
                            tr('WASD / ARROWS CHOOSE'),
                            tr('ENTER PICK'),
                            tr('ESC BACK'),
                          ].join('   ·   '),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.label(color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  );
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: FocusTraversalGroup(child: body),
                  );
                },
              ),
              if (searching)
                Positioned.fill(
                  child: SearchingOverlay(
                    timeLabel: practice
                        ? '${session.practiceName} · ${selected?.label ?? ''}'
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

class _Browse extends StatelessWidget {
  const _Browse({
    required this.session,
    required this.practice,
    required this.sections,
    required this.pick,
    required this.ghosts,
    required this.tier,
    required this.onBrowse,
    required this.onGhosts,
    required this.onTier,
    required this.onPreviewOpponent,
    required this.onPreviewGhost,
    required this.onPreviewCoach,
    required this.onPickedOpponent,
    required this.onPickedGhost,
    this.compact = false,
    this.fill = false,
  });

  final GameSession session;
  final bool practice;
  final _Sections sections;
  final _Pick pick;
  final bool ghosts;
  final PracticeTier tier;
  final bool compact;
  final bool fill;
  final ValueChanged<_Pick> onBrowse;
  final VoidCallback onGhosts;
  final ValueChanged<PracticeTier> onTier;
  final ValueChanged<PracticeOpponent> onPreviewOpponent;
  final ValueChanged<Ghost> onPreviewGhost;
  final ValueChanged<CoachId?> onPreviewCoach;
  final VoidCallback onPickedOpponent;
  final VoidCallback onPickedGhost;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PxChip(
              key: const ValueKey('browse-time'),
              label: tr('Time'),
              selected: pick == _Pick.time,
              accent: AppColors.accent,
              focusOnHover: true,
              onPressed: () => onBrowse(_Pick.time),
            ),
            if (practice)
              PxChip(
                key: const ValueKey('browse-opponents'),
                label: tr('Opponents'),
                selected: pick == _Pick.opponents,
                accent: AppColors.accentBlue,
                focusOnHover: true,
                onPressed: () => onBrowse(_Pick.opponents),
              ),
            PxChip(
              key: const ValueKey('browse-coaches'),
              label: tr('Coaches'),
              selected: pick == _Pick.coaches,
              accent: AppColors.accentGreen,
              focusOnHover: true,
              onPressed: () => onBrowse(_Pick.coaches),
            ),
          ],
        ),
        const SizedBox(height: 12),
        fill ? Expanded(child: SingleChildScrollView(child: body)) : body,
      ],
    );
  }

  Widget get body => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (practice && pick == _Pick.opponents)
        _OpponentSelect(
          key: sections.opponent,
          session: session,
          pick: sections.opponentPick,
          ghosts: ghosts,
          tier: tier,
          onGhosts: onGhosts,
          onTier: onTier,
          onPreviewOpponent: onPreviewOpponent,
          onPreviewGhost: onPreviewGhost,
          onPickedOpponent: onPickedOpponent,
          onPickedGhost: onPickedGhost,
          compact: compact,
        ),
      if (pick == _Pick.time)
        _TimeSelect(
          key: sections.time,
          session: session,
          pick: sections.timePick,
        ),
      if (pick == _Pick.coaches)
        _CoachSelect(
          key: sections.coach,
          pick: sections.coachPick,
          session: session,
          practice: practice,
          grid: true,
          onPreview: onPreviewCoach,
        ),
    ],
  );
}

class _TimeSelect extends StatelessWidget {
  const _TimeSelect({super.key, required this.session, required this.pick});

  final GameSession session;
  final FocusNode pick;

  @override
  Widget build(BuildContext context) {
    final timeControls = session.adapter.timeControls();
    final selected = session.selectedTimeControl;
    PxChip chip(int i, TimeControlOption tc, {double? width}) => PxChip(
      label: tc.label,
      autofocus: selected == null && i == 0,
      focusNode: (selected == null ? i == 0 : selected.id == tc.id)
          ? pick
          : null,
      numeric: tc.label.contains(RegExp(r'\d')),
      width: width,
      focusOnHover: true,
      selected: selected?.id == tc.id,
      onPressed: () => session.selectTimeControl(tc),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PxHeader(tr('Time control')),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            const minSlot = 88.0;
            final n = timeControls.length;
            final slot = n == 0 ? 0.0 : (box.maxWidth - gap * (n - 1)) / n;
            // One row: share the width when every chip still fits, otherwise
            // scroll sideways. Wrapping would hide the pick under the fold.
            if (slot >= minSlot) {
              return Row(
                children: [
                  for (final (i, tc) in timeControls.indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    Expanded(child: chip(i, tc, width: slot)),
                  ],
                ],
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, tc) in timeControls.indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    chip(i, tc, width: 96),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Sticky card for whoever is hovered, focused, or picked.
class _Dossier extends StatelessWidget {
  const _Dossier({
    required this.session,
    required this.practice,
    required this.pick,
    required this.previewOpponent,
    required this.previewGhost,
    required this.previewCoach,
    required this.previewNoCoach,
    required this.roomy,
    this.compact = false,
  });

  final GameSession session;
  final bool practice;
  final _Pick pick;
  final PracticeOpponent? previewOpponent;
  final Ghost? previewGhost;
  final CoachId? previewCoach;
  final bool previewNoCoach;
  final bool roomy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppSettings.instance,
        PracticeProgress.instance,
      ]),
      builder: (context, _) {
        if (pick == _Pick.time) {
          return _TimeProfile(
            control: session.selectedTimeControl,
            roomy: roomy,
            compact: compact,
          );
        }
        if (pick == _Pick.coaches || !practice) {
          final coach = previewNoCoach
              ? null
              : (previewCoach ?? CoachId.lookup(AppSettings.instance.coach));
          return _CoachProfile(coach: coach, roomy: roomy, compact: compact);
        }
        final ghost = previewGhost ?? session.ghost;
        if (ghost != null && previewOpponent == null) {
          return _GhostProfile(ghost: ghost, roomy: roomy, compact: compact);
        }
        final o = previewOpponent ?? session.practiceOpponent;
        return _OpponentProfile(
          opponent: o,
          beaten: PracticeProgress.instance.hasBeaten(o),
          roomy: roomy,
          compact: compact,
        );
      },
    );
  }
}

/// What is picked right now: opponent, time and coach. Stays in view while
/// the long lists scroll; tapping a row jumps to its section.
class _Loadout extends StatelessWidget {
  const _Loadout({
    required this.session,
    required this.practice,
    required this.onOpponent,
    required this.onTime,
    required this.onCoach,
  });

  final GameSession session;
  final bool practice;
  final VoidCallback onOpponent;
  final VoidCallback onTime;
  final VoidCallback onCoach;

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
        final ghost = session.ghost;
        final rows = <Widget>[
          _LoadoutRow(
            key: const ValueKey('loadout-time'),
            title: tc?.label ?? tr('Not picked'),
            accent: AppColors.accent,
            leading: _LoadoutIcon(icon: PxIcons.clock, size: 36),
            onTap: onTime,
          ),
          if (practice && ghost != null)
            _LoadoutRow(
              key: const ValueKey('loadout-opponent'),
              title: ghost.title,
              accent: AppColors.accentBlue,
              leading: _LoadoutIcon(
                icon: PxIcons.ghost,
                size: 36,
              ),
              onTap: onOpponent,
            )
          else if (practice)
            _LoadoutRow(
              key: const ValueKey('loadout-opponent'),
              title: o.shownName,
              accent: o.tier.accent,
              leading: OpponentPortrait(opponent: o, size: 36),
              onTap: onOpponent,
            ),
          _LoadoutRow(
            key: const ValueKey('loadout-coach'),
            title: coach?.shownName ?? tr('No coach'),
            accent: coach?.accent ?? AppColors.textSecondary,
            leading: coach == null
                ? _LoadoutIcon(icon: PxIcons.close, size: 36)
                : CoachPortrait(coach: coach, size: 36),
            onTap: onCoach,
          ),
        ];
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
    required this.title,
    required this.accent,
    required this.leading,
    required this.onTap,
  });

  final String title;
  final Color accent;
  final Widget leading;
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
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodyPrimary(
                  size: AppType.minBody,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Practice opponents in skill tiers. Each tier mixes all kinds of people;
/// beating two of them opens the next tier.
class _OpponentSelect extends StatelessWidget {
  const _OpponentSelect({
    super.key,
    required this.session,
    required this.pick,
    required this.ghosts,
    required this.tier,
    required this.onGhosts,
    required this.onTier,
    required this.onPreviewOpponent,
    required this.onPreviewGhost,
    required this.onPickedOpponent,
    required this.onPickedGhost,
    this.compact = false,
  });

  final GameSession session;
  final FocusNode pick;
  final bool ghosts;
  final bool compact;
  final PracticeTier tier;
  final VoidCallback onGhosts;
  final ValueChanged<PracticeTier> onTier;
  final ValueChanged<PracticeOpponent> onPreviewOpponent;
  final ValueChanged<Ghost> onPreviewGhost;
  final VoidCallback onPickedOpponent;
  final VoidCallback onPickedGhost;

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
            if (!compact) ...[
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
                style: AppType.bodySecondary(
                  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PxChip(
                  key: const ValueKey('tier-ghosts'),
                  label: tr('GHOSTS'),
                  selected: ghosts,
                  accent: AppColors.accentBlue,
                  focusOnHover: true,
                  onPressed: onGhosts,
                ),
                for (final t in PracticeTier.values)
                  PxChip(
                    key: ValueKey('tier-${t.name}'),
                    label: t.label,
                    selected: !ghosts && t == tier,
                    accent: t.accent,
                    focusOnHover: true,
                    onPressed: () => onTier(t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (ghosts)
              _GhostSelect(
                session: session,
                compact: compact,
                onPreview: onPreviewGhost,
                onPicked: onPickedGhost,
              )
            else ...[
              if (!compact) ...[
                _TierHeader(tier: tier, progress: progress),
                const SizedBox(height: 8),
              ],
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 12.0;
                  final cols = box.maxWidth < 360
                      ? 2
                      : ((box.maxWidth + gap) / (160 + gap)).floor().clamp(
                          2,
                          6,
                        );
                  final width = (box.maxWidth - gap * (cols - 1)) / cols;
                  final open = progress.unlocked(tier);
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final o in PracticeOpponent.inTier(tier))
                        _OpponentTile(
                          opponent: o,
                          width: width,
                          selected: session.ghost == null && o == picked,
                          focusNode: o == picked ? pick : null,
                          locked: !open,
                          beaten: progress.hasBeaten(o),
                          onPreview: () => onPreviewOpponent(o),
                          onPressed: () {
                            session.selectPracticeOpponent(o);
                            onPickedOpponent();
                          },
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

/// Ghosts: opponents built from real players' public games.
class _GhostSelect extends StatefulWidget {
  const _GhostSelect({
    required this.session,
    required this.onPreview,
    required this.onPicked,
    this.compact = false,
  });

  final GameSession session;
  final ValueChanged<Ghost> onPreview;
  final VoidCallback onPicked;
  final bool compact;

  @override
  State<_GhostSelect> createState() => _GhostSelectState();
}

class _GhostSelectState extends State<_GhostSelect> {
  List<ScoutSync> _scouted = const [];
  String? _loading;

  @override
  void initState() {
    super.initState();
    ScoutService.instance.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    ScoutService.instance.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final list = await ScoutService.instance.scouted();
      if (mounted) setState(() => _scouted = list.take(12).toList());
    } catch (e) {
      debugPrint('Scouted players unavailable: $e');
    }
  }

  Future<void> _scout() async {
    final ghost = await showScoutDialog(context);
    if (ghost != null) {
      widget.session.selectGhost(ghost);
      widget.onPicked();
      widget.onPreview(ghost);
    }
  }

  Future<void> _pick(ScoutSync s) async {
    setState(() => _loading = '${s.site.id}:${s.player}');
    try {
      final ghost = await ScoutService.instance.ghost(s.site, s.player);
      if (!mounted) return;
      if (ghost == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('Not enough games to build a ghost of {name}.', {
                'name': s.name,
              }),
            ),
          ),
        );
        return;
      }
      widget.session.selectGhost(ghost);
      widget.onPicked();
      widget.onPreview(ghost);
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.session.ghost;
    return Column(
      key: const ValueKey('ghosts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) ...[
          Text(
            tr(
              'Spar with anyone from Lichess or Chess.com: their openings, '
              'their rating, their pace. Sign in to a site once and your '
              'own games sync for a mirror match.',
            ),
            style: AppType.bodySecondary(
              size: AppType.readingSize(MediaQuery.sizeOf(context).width),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: PxButton(
            key: const ValueKey('ghost-scout'),
            title: tr('Scout a player'),
            dense: true,
            expand: false,
            onPressed: _scout,
          ),
        ),
        if (_scouted.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _scouted)
                PxChip(
                  key: ValueKey('ghost-${s.site.id}-${s.player}'),
                  label: s.mine
                      ? tr('Your mirror ({name})', {'name': s.name})
                      : s.name,
                  caption: _loading == '${s.site.id}:${s.player}'
                      ? tr('Loading')
                      : s.site.displayName,
                  leading: const PxIcon(
                    PxIcons.ghost,
                    size: 12,
                    color: AppColors.accentBlue,
                  ),
                  accent: AppColors.accentBlue,
                  selected:
                      current != null &&
                      current.site == s.site &&
                      current.name.toLowerCase() == s.player,
                  onPressed: () => _pick(s),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The picked ghost: whose games, what rating, what pace.
class _GhostProfile extends StatelessWidget {
  const _GhostProfile({
    required this.ghost,
    required this.roomy,
    this.compact = false,
  });

  final Ghost ghost;
  final bool roomy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final g = ghost;
    final size = roomy ? AppType.body : AppType.minBody;
    final dim = AppType.bodySecondary(size: size, height: 1.3);
    return PxBox(
      key: const ValueKey('ghost-profile'),
      fill: AppColors.surfaceElevated,
      edge: AppColors.accentBlue,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: compact ? 48 : (roomy ? 80 : 72),
            child: Center(
              child: PxIcon(
                PxIcons.ghost,
                size: compact ? 32 : (roomy ? 52 : 48),
                color: AppColors.accentBlue,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.title,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyPrimary(
                    size: compact ? AppType.body : AppType.title,
                    weight: FontWeight.w700,
                  ),
                ),
                Text('${g.name} · ${g.site.displayName}', style: dim),
                const SizedBox(height: 6),
                _Elo(g.rating, color: AppColors.accentBlue),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  Text(
                    trn(
                      g.games,
                      'Opens like their {n} game with Black, then plays '
                          'like a {rating} player.',
                      'Opens like their {n} games with Black, then plays '
                          'like a {rating} player.',
                      {'rating': g.rating},
                    ),
                    style: dim,
                  ),
                  if (g.secondsPerMove != null)
                    Text(
                      tr('Thinks about {seconds}s a move, like they do.', {
                        'seconds': g.secondsPerMove!.toStringAsFixed(1),
                      }),
                      style: dim,
                    ),
                  Text(
                    tr('Ghosts keep quiet and don\'t count toward tiers.'),
                    style: dim,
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodySecondary(
                  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
                ),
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
  const _OpponentProfile({
    required this.opponent,
    required this.beaten,
    required this.roomy,
    this.compact = false,
  });

  final PracticeOpponent opponent;
  final bool beaten;
  final bool roomy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final o = opponent;
    final size = roomy ? AppType.body : AppType.minBody;
    final body = AppType.bodyPrimary(size: size, height: 1.3);
    final dim = AppType.bodySecondary(size: size, height: 1.3);
    return PxBox(
      key: const ValueKey('opponent-profile'),
      fill: AppColors.surfaceElevated,
      edge: o.accent,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OpponentPortrait(opponent: o, size: compact ? 48 : (roomy ? 80 : 72)),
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
                          size: compact ? AppType.body : AppType.title,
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
                if (!compact) Text(o.role, style: dim),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  TagRow([
                    for (final (i, t) in o.tags.indexed)
                      TagChip(t, color: i == 0 ? o.tier.accent : null),
                  ]),
                ],
                const SizedBox(height: 6),
                _Elo(
                  o.rating,
                  color: o.tier.accent,
                  key: const ValueKey('opponent-elo'),
                ),
                const SizedBox(height: 6),
                Text(o.blurb, maxLines: compact ? 1 : null, style: body),
                if (!compact) ...[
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeProfile extends StatelessWidget {
  const _TimeProfile({
    required this.control,
    required this.roomy,
    this.compact = false,
  });

  final TimeControlOption? control;
  final bool roomy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tc = control;
    final size = roomy ? AppType.body : AppType.minBody;
    final dim = AppType.bodySecondary(size: size, height: 1.3);
    final detail = tc == null
        ? tr('Pick a time control')
        : tc.id == 'unlimited'
        ? tr('No clock')
        : tc.increment > 0
        ? tr('{minutes} min each + {seconds}s a move', {
            'minutes': tc.minutes,
            'seconds': tc.increment,
          })
        : tr('{minutes} min each', {'minutes': tc.minutes});
    return PxBox(
      key: const ValueKey('time-profile'),
      fill: AppColors.surfaceElevated,
      edge: AppColors.accent,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          _LoadoutIcon(
            icon: PxIcons.clock,
            size: compact ? 48 : (roomy ? 80 : 72),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tc?.label ?? tr('Not picked'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyPrimary(
                    size: compact ? AppType.body : AppType.title,
                    weight: FontWeight.w700,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  Text(detail, style: dim),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoachProfile extends StatelessWidget {
  const _CoachProfile({
    required this.coach,
    required this.roomy,
    this.compact = false,
  });

  final CoachId? coach;
  final bool roomy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = coach;
    final accent = c?.accent ?? AppColors.textSecondary;
    final size = roomy ? AppType.body : AppType.minBody;
    final body = AppType.bodyPrimary(size: size, height: 1.3);
    final dim = AppType.bodySecondary(size: size, height: 1.3);
    return PxBox(
      key: const ValueKey('coach-profile'),
      fill: AppColors.surfaceElevated,
      edge: accent,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c != null)
            CoachPortrait(coach: c, size: compact ? 48 : (roomy ? 80 : 72))
          else
            SizedBox.square(
              dimension: compact ? 48 : (roomy ? 80 : 72),
              child: Center(
                child: PxIcon(PxIcons.close, size: 18, color: accent),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c?.shownName ?? tr('No coach'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyPrimary(
                    size: AppType.title,
                    weight: FontWeight.w700,
                  ),
                ),
                if (!compact)
                  Text(c?.role ?? tr('Just you and the board'), style: dim),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  TagRow(
                    c == null
                        ? [TagChip(tr('Quiet game'))]
                        : [for (final t in c.objectives) objectiveChip(t)],
                    wrap: true,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  c?.blurb ?? tr('Play without a coach'),
                  maxLines: compact ? 1 : null,
                  style: body,
                ),
                if (c != null && !compact) ...[
                  const SizedBox(height: 4),
                  Text(c.style, style: dim),
                ],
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
    required this.onPreview,
    this.focusNode,
  });

  final FocusNode? focusNode;
  final PracticeOpponent opponent;
  final double width;
  final bool selected;
  final bool locked;
  final bool beaten;
  final VoidCallback onPressed;
  final VoidCallback onPreview;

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
      child: MouseRegion(
        onEnter: (_) => onPreview(),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (f) {
            if (f) onPreview();
          },
          child: locked
              ? MouseRegion(cursor: SystemMouseCursors.forbidden, child: tile)
              : tile,
        ),
      ),
    );
  }
}

class _CoachSelect extends StatefulWidget {
  const _CoachSelect({
    super.key,
    required this.pick,
    required this.session,
    required this.practice,
    required this.onPreview,
    this.grid = false,
  });

  final FocusNode pick;
  final GameSession session;
  final bool practice;
  final ValueChanged<CoachId?> onPreview;
  final bool grid;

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
        final coaches = [...coachesFor(_filter), null];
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
              style: AppType.bodySecondary(
                size: AppType.readingSize(MediaQuery.sizeOf(context).width),
              ),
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
                style: AppType.bodySecondary(
                  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (widget.grid)
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 8.0;
                  final cols = box.maxWidth >= 520 ? 2 : 1;
                  final width = (box.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final c in coaches)
                        SizedBox(
                          width: width,
                          child: _CoachTile(
                            coach: c,
                            selected: picked == c,
                            focusNode: picked == c ? widget.pick : null,
                            onPreview: () => widget.onPreview(c),
                            onPressed: () {
                              settings.update(coach: c?.name ?? 'none');
                              widget.onPreview(c);
                            },
                          ),
                        ),
                    ],
                  );
                },
              )
            else
              for (final c in coaches) ...[
                _CoachTile(
                  coach: c,
                  selected: picked == c,
                  focusNode: picked == c ? widget.pick : null,
                  onPreview: () => widget.onPreview(c),
                  onPressed: () {
                    settings.update(coach: c?.name ?? 'none');
                    widget.onPreview(c);
                  },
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

/// One coach per row or grid cell: portrait, then name, role, and their
/// objectives on a single line under them.
class _CoachTile extends StatelessWidget {
  const _CoachTile({
    required this.coach,
    required this.selected,
    required this.onPressed,
    required this.onPreview,
    this.focusNode,
  });

  final FocusNode? focusNode;

  final CoachId? coach;
  final bool selected;
  final VoidCallback onPressed;
  final VoidCallback onPreview;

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
      child: MouseRegion(
        onEnter: (_) => onPreview(),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (f) {
            if (f) onPreview();
          },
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
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.session,
    required this.practice,
    this.compact = false,
  });

  final GameSession session;
  final bool practice;
  final bool compact;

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
              dimension: compact ? 40 : 56,
              child: Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: AppType.display(
                    size: compact ? 16 : 24,
                    color: AppColors.accent,
                  ),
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
                else if (compact)
                  Text(lines.first, style: AppType.label())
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
