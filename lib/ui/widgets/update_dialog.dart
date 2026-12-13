import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';

import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/update/app_updater.dart';

/// Quiet startup check. No toast when already current or the network fails.
Future<void> checkForAppUpdate(
  BuildContext context, {
  bool quiet = true,
  VoidCallback? onChecked,
}) async {
  if (!context.mounted) return;
  try {
    final updater = AppUpdater();
    final AppUpdate? update;
    try {
      update = await updater.check();
    } finally {
      onChecked?.call();
    }
    if (!context.mounted) return;
    if (update == null) {
      if (!quiet) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ChessDex is up to date')));
      }
      return;
    }
    await _offerUpdate(context, updater, update);
  } catch (e) {
    if (!quiet && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not check for updates: $e')),
      );
    }
  }
}

Future<void> _offerUpdate(
  BuildContext context,
  AppUpdater updater,
  AppUpdate update,
) async {
  final go = await showPxDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) => PxDialogFrame(
      title: 'Update available',
      actions: [
        PxButton(
          title: 'Skip',
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        PxButton(
          title: 'Update',
          primary: true,
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
      child: Text(
        'ChessDex ${update.remoteVersion} is ready '
        '(you have ${update.localVersion}).\n\n'
        'Update downloads the installer for this device.',
        style: AppType.bodySecondary(size: AppType.minBody),
      ),
    ),
  );
  if (go != true || !context.mounted) return;

  final progress = ValueNotifier<double>(0);
  showPxDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PxDialogFrame(
      title: 'Downloading…',
      actions: const [],
      child: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, p, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              update.assetName,
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
            const SizedBox(height: 12),
            if (p <= 0)
              const PxLoader(label: 'Starting')
            else ...[
              PxProgressBar(value: p.clamp(0.0, 1.0)),
              const SizedBox(height: 8),
              Text(
                '${(p * 100).round()}%',
                textAlign: TextAlign.center,
                style: AppType.label(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  File? file;
  try {
    file = await updater.download(
      update,
      onProgress: (p) => progress.value = p,
    );
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context).pop(); // download dialog
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Download failed: $e')));
    }
    progress.dispose();
    return;
  }
  progress.dispose();
  if (!context.mounted) return;
  Navigator.of(context).pop(); // download dialog

  final open = await showPxDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PxDialogFrame(
      title: 'Ready to install',
      actions: [
        PxButton(
          title: 'Open & quit',
          primary: true,
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
      child: Text(
        '${AppUpdater.installHint()}\n\n'
        'ChessDex will quit so the installer can replace this copy.',
        style: AppType.bodySecondary(size: AppType.minBody),
      ),
    ),
  );
  if (open == true) {
    await updater.openAndQuit(file);
  }
}
