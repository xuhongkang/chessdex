import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/game/app_controller.dart';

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
      title: 'Settings',
      maxWidth: 520,
      actions: [
        PxButton(
          title: 'Done',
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
      tooltip: 'Settings',
      onPressed: () =>
          showSettings(context, store: ref.read(objectivesStoreProvider)),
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
      listenable: Listenable.merge([app, sound]),
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.inGame) ...[
              Text(
                'Live game — the clock keeps running while you are here.',
                style: AppType.bodySecondary(
                  size: AppType.minBody,
                  color: AppColors.accentHot,
                ),
              ),
              const SizedBox(height: 12),
            ],
            const PxHeader('Sound', accent: AppColors.accentGreen),
            PxToggle(
              label: 'Sound effects',
              caption: 'M toggles anywhere',
              value: sound.sfxEnabled,
              onChanged: (v) => sound.update(sfxEnabled: v),
            ),
            PxSlider(
              label: 'Master',
              value: sound.masterVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(masterVolume: v),
            ),
            PxSlider(
              label: 'Game',
              value: sound.gameVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(gameVolume: v),
            ),
            PxSlider(
              label: 'Menus',
              value: sound.actionVolume,
              enabled: sound.sfxEnabled,
              onChanged: (v) => sound.update(actionVolume: v),
            ),
            PxToggle(
              label: 'Music',
              caption: 'N toggles anywhere',
              value: sound.musicEnabled,
              onChanged: (v) => sound.update(musicEnabled: v),
            ),
            PxSlider(
              label: 'Music volume',
              value: sound.musicVolume,
              enabled: sound.musicEnabled,
              onChanged: (v) => sound.update(musicVolume: v),
            ),
            const SizedBox(height: 16),
            const PxHeader('Board', accent: AppColors.accentBlue),
            PxToggle(
              label: 'Coordinates',
              value: app.showCoordinates,
              onChanged: (v) => app.update(showCoordinates: v),
            ),
            PxToggle(
              label: 'Legal move hints',
              caption: 'Dots on squares the selected piece can reach',
              value: app.showLegalMoves,
              onChanged: (v) => app.update(showLegalMoves: v),
            ),
            PxToggle(
              label: 'Slide pieces',
              value: app.animatePieces,
              onChanged: (v) => app.update(animatePieces: v),
            ),
            PxToggle(
              label: 'Board effects',
              caption: 'Capture bursts, check flash, promotion sparkle',
              value: app.boardEffects,
              onChanged: (v) => app.update(boardEffects: v),
            ),
            PxToggle(
              label: 'Move grades & tactics',
              caption: '!! ! !? ?! ? ?? coins, FORK / PIN / SKEWER call-outs',
              value: app.moveGrades,
              onChanged: (v) => app.update(moveGrades: v),
            ),
            PxToggle(
              label: 'Objective markers',
              caption: 'Small blue marks for what your objectives point at; hover one to find its objective',
              value: app.objectiveMarks,
              onChanged: (v) => app.update(objectiveMarks: v),
            ),
            PxToggle(
              label: 'Accuracy letter',
              caption: 'S+ to F running accuracy by the material bar',
              value: app.positionGrade,
              onChanged: (v) => app.update(positionGrade: v),
            ),
            PxToggle(
              label: 'Live accuracy online',
              caption:
                  'Show it during Lichess / Chess.com games, not just after',
              value: app.liveAccuracyOnline,
              onChanged: (v) => app.update(liveAccuracyOnline: v),
            ),
            const SizedBox(height: 16),
            const PxHeader('Game', accent: AppColors.accent),
            PxToggle(
              label: 'Quick checks',
              caption:
                  'One-click reads every few moves (open or closed? where '
                  'is the attack?). Off: objectives follow the board',
              value: _checks,
              onChanged: _setChecks,
            ),
            PxToggle(
              label: 'Confirm draw & resign',
              caption: 'Press twice to send',
              value: app.confirmActions,
              onChanged: (v) => app.update(confirmActions: v),
            ),
            const SizedBox(height: 16),
            const PxHeader('Coach dialogue', accent: AppColors.accentGreen),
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
                            ? 'Agnes AI key ${keys.masked}. Coach dialogue '
                                  'is written about your position.'
                            : 'No key. Coaches use their own lines and '
                                  'read the board themselves.',
                        style: AppType.bodySecondary(size: AppType.minBody),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PxButton(
                      key: const ValueKey('settings-agnes'),
                      title: keys.hasKey ? 'Change' : 'Add key',
                      dense: true,
                      expand: false,
                      onPressed: () => showAgnesKeyDialog(context),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            const PxHeader('Controls', accent: AppColors.accentHot),
            const SizedBox(height: 6),
            for (final (keys, what) in const [
              ('Click / drag', 'Move a piece'),
              ('Right-click', 'Mark a square'),
              ('Right-drag', 'Draw an arrow'),
              ('Type a move', 'Nf3, exd5, O-O, e8=Q or e2e4'),
              ('Enter', 'Play the typed move'),
              ('1 - 9', 'Play a book move, or pick between two'),
              ('Esc', 'Cancel typing, deselect, clear marks'),
              ('WASD / arrows', 'Move around menus'),
              ('M', 'Music on / off'),
              ('V', 'Sound on / off'),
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
