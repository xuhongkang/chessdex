import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/engine/maia/maia_installer.dart';
import 'package:chessdex/engine/maia/maia_policy.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/i18n/i18n.dart';

import 'package:chessdex/objectives/objectives_controller.dart';
import 'package:chessdex/objectives/objectives_store.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/agnes_key_dialog.dart';
import 'package:chessdex/ui/widgets/stockfish_install_dialog.dart';

/// Settings over whatever is on screen. Games are live (even practice), so
/// nothing pauses while this is open.
Future<void> showSettings(
  BuildContext context, {
  required ObjectivesStore store,
  ObjectivesController? objectives,
  bool inGame = false,
}) {
  return showPxDialog<void>(
    context: context,
    builder: (context) => PxDialogFrame(
      title: tr('Settings'),
      maxWidth: 520,
      actions: [
        PxButton(
          title: tr('Done'),
          primary: true,
          dense: true,
          expand: false,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: _SettingsBody(
        store: store,
        objectives: objectives,
        inGame: inGame,
      ),
    ),
  );
}

/// Gear key that opens [showSettings] outside a game.
class SettingsButton extends ConsumerWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PxIconButton(
      icon: PxIcons.gear,
      tooltip: tr('Settings'),
      onPressed: () =>
          showSettings(context, store: ref.read(objectivesStoreProvider)),
    );
  }
}

/// Whether the Maia-2 model is on this device, with download / remove.
class _MaiaModelRow extends StatefulWidget {
  const _MaiaModelRow();

  @override
  State<_MaiaModelRow> createState() => _MaiaModelRowState();
}

class _MaiaModelRowState extends State<_MaiaModelRow> {
  bool? _installed;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final installed = await MaiaInstaller.isInstalled();
      if (mounted) setState(() => _installed = installed);
    } catch (e) {
      debugPrint('Maia model status unavailable: $e');
    }
  }

  Future<void> _download() async {
    await showInstallProgress(
      context,
      install: (onProgress) => MaiaInstaller.install(onProgress: onProgress),
      cancelled: tr('Model download cancelled'),
    );
    await _refresh();
  }

  Future<void> _remove() async {
    MaiaService.instance.unload();
    await MaiaInstaller.remove();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final installed = _installed;
    if (installed == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              installed
                  ? tr('Maia-2 model installed.')
                  : tr(
                      'Maia-2 model not downloaded ({size}). Until then '
                      'opponents use the built-in picker.',
                      {'size': MaiaInstaller.approximateSizeLabel},
                    ),
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
          ),
          const SizedBox(width: 8),
          PxButton(
            key: const ValueKey('settings-maia'),
            title: installed ? tr('Remove') : tr('Download'),
            dense: true,
            expand: false,
            onPressed: installed ? _remove : _download,
          ),
        ],
      ),
    );
  }
}

class _SettingsBody extends StatefulWidget {
  const _SettingsBody({
    required this.store,
    required this.objectives,
    required this.inGame,
  });

  final ObjectivesStore store;
  final ObjectivesController? objectives;
  final bool inGame;

  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  bool get _checks =>
      widget.objectives?.checksEnabled ?? widget.store.questsEnabled;

  void _setChecks(bool v) {
    final live = widget.objectives;
    if (live != null) {
      live.checksEnabled = v;
    } else {
      widget.store.questsEnabled = v;
      widget.store.save();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = AppSettings.instance;
    final sound = FeedbackSystem.instance.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([app, sound, I18n.instance]),
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.inGame) ...[
              Text(
                tr('Live game — the clock keeps running while you are here.'),
                style: AppType.bodySecondary(
                  size: AppType.minBody,
                  color: AppColors.accentHot,
                ),
              ),
              const SizedBox(height: 12),
            ],
            PxHeader(tr('Sound'), accent: AppColors.accentGreen),
            PxToggle(
              label: tr('Sound effects'),
              caption: tr('V toggles anywhere'),
              value: sound.sfxEnabled,
              onChanged: (v) => sound.update(sfxEnabled: v),
            ),
            PxSlider(
              label: tr('Master volume'),
              value: sound.masterVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(masterVolume: v),
            ),
            PxSlider(
              label: tr('Game'),
              value: sound.gameVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(gameVolume: v),
            ),
            PxSlider(
              label: tr('Menus'),
              value: sound.actionVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(actionVolume: v),
            ),
            PxToggle(
              label: tr('Music'),
              caption: tr('M toggles anywhere'),
              value: sound.musicEnabled,
              onChanged: (v) => sound.update(musicEnabled: v),
            ),
            PxSlider(
              label: tr('Music volume'),
              value: sound.musicVolume,
              enabled: sound.musicEnabled,
              onChanged: (v) => sound.update(musicVolume: v),
            ),
            if (!widget.inGame) ...[
              const SizedBox(height: 16),
              PxHeader(tr('Title screen'), accent: AppColors.accentHot),
              PxToggle(
                key: const ValueKey('settings-town'),
                label: tr('Town map'),
                caption: tr(
                  'A pixel town instead of the classic menu. Early: more '
                  'of it is coming',
                ),
                value: app.townMap,
                onChanged: (v) => app.update(townMap: v),
              ),
            ],
            const SizedBox(height: 16),
            PxHeader(tr('Board'), accent: AppColors.accentBlue),
            PxToggle(
              label: tr('Coordinates'),
              value: app.showCoordinates,
              onChanged: (v) => app.update(showCoordinates: v),
            ),
            PxToggle(
              label: tr('Legal move hints'),
              caption: tr('Dots on squares the selected piece can reach'),
              value: app.showLegalMoves,
              onChanged: (v) => app.update(showLegalMoves: v),
            ),
            PxToggle(
              label: tr('Slide pieces'),
              value: app.animatePieces,
              onChanged: (v) => app.update(animatePieces: v),
            ),
            PxToggle(
              label: tr('Board effects'),
              caption: tr('Capture bursts, check flash, promotion sparkle'),
              value: app.boardEffects,
              onChanged: (v) => app.update(boardEffects: v),
            ),
            PxToggle(
              label: tr('Move grades & tactics'),
              caption: tr(
                '!! ! !? ?! ? ?? coins, FORK / PIN / SKEWER call-outs',
              ),
              value: app.moveGrades,
              onChanged: (v) => app.update(moveGrades: v),
            ),
            PxToggle(
              label: tr('Objective markers'),
              caption: tr(
                'Small blue marks for what your objectives point at; hover one to find its objective',
              ),
              value: app.objectiveMarks,
              onChanged: (v) => app.update(objectiveMarks: v),
            ),
            PxToggle(
              label: tr('Accuracy letter'),
              caption: tr('S+ to F running accuracy by the material bar'),
              value: app.positionGrade,
              onChanged: (v) => app.update(positionGrade: v),
            ),
            const SizedBox(height: 16),
            PxHeader(tr('Game'), accent: AppColors.accent),
            PxToggle(
              label: tr('Quick checks'),
              caption: tr(
                'One-click reads every few moves (open or closed? where '
                'is the attack?). Off: objectives follow the board',
              ),
              value: _checks,
              onChanged: _setChecks,
            ),
            PxToggle(
              label: tr('Confirm draw & resign'),
              caption: tr('Press twice to send'),
              value: app.confirmActions,
              onChanged: (v) => app.update(confirmActions: v),
            ),
            PxToggle(
              label: tr('Human-like opponents'),
              caption: tr(
                'Opponents rated {min}-{max} play the moves real players '
                'at their rating play (Maia-2)',
                {'min': MaiaPolicy.minElo, 'max': MaiaPolicy.maxElo},
              ),
              value: app.humanEngine,
              onChanged: (v) {
                app.update(humanEngine: v);
                if (!v) MaiaService.instance.unload();
              },
            ),
            const _MaiaModelRow(),
            const SizedBox(height: 16),
            PxHeader(tr('Coach dialogue'), accent: AppColors.accentGreen),
            const SizedBox(height: 6),
            ListenableBuilder(
              listenable: AgnesKeyStore.instance,
              builder: (context, _) {
                final keys = AgnesKeyStore.instance;
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        keys.hasKey
                            ? tr(
                                'Agnes AI key {key}. Coach dialogue '
                                'is written about your position.',
                                {'key': keys.masked},
                              )
                            : tr(
                                'No key. Coaches use their own lines and '
                                'read the board themselves.',
                              ),
                        style: AppType.bodySecondary(size: AppType.minBody),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PxButton(
                      key: const ValueKey('settings-agnes'),
                      title: keys.hasKey ? tr('Change') : tr('Add key'),
                      dense: true,
                      expand: false,
                      onPressed: () => showAgnesKeyDialog(context),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            PxHeader(tr('Controls'), accent: AppColors.accentHot),
            const SizedBox(height: 6),
            for (final (keys, what) in [
              (tr('Click / drag'), tr('Move a piece')),
              (tr('Right-click'), tr('Mark a square')),
              (tr('Right-drag'), tr('Draw an arrow')),
              (tr('Type a move'), tr('Nf3, exd5, O-O, e8=Q or e2e4')),
              (tr('Enter'), tr('Play the typed move')),
              ('1 - 9', tr('Play a book move, or pick between two')),
              (tr('Esc'), tr('Cancel typing, deselect, clear marks')),
              (tr('WASD / arrows'), tr('Move around menus')),
              ('M', tr('Music on / off')),
              ('V', tr('Sound on / off')),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 120,
                      child: Text(
                        keys,
                        style: AppType.bodyPrimary(
                          size: AppType.minBody,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        what,
                        style: AppType.bodySecondary(size: AppType.minBody),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
