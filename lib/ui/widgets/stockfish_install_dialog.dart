import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/engine/stockfish_installer.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Asks the user to install Stockfish the first time they open Practice.
///
/// Returns `true` if Stockfish is ready afterward, `false` if they declined
/// or the install failed.
Future<bool> ensureStockfishInstalled(BuildContext context) async {
  if (!StockfishInstaller.requiresDownload) return true;
  if (await StockfishInstaller.isInstalled()) return true;
  if (!context.mounted) return false;

  final go = await showPxDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return PxDialogFrame(
        title: tr('Install Stockfish?'),
        accent: AppColors.accentBlue,
        actions: [
          PxButton(
            title: tr('Not now'),
            dense: true,
            expand: false,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          PxButton(
            title: tr('Install'),
            dense: true,
            expand: false,
            primary: true,
            accent: AppColors.accentBlue,
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
        child: Text(
          tr(
            'Practice needs the Stockfish chess engine. '
            'ChessDex can download the official build once '
            '({size}) and keep it on this device — '
            'like a one-time update. You can play online platforms without it.',
            {'size': StockfishInstaller.approximateSizeLabel},
          ),
          style: pxDialogBody(),
        ),
      );
    },
  );

  if (go != true || !context.mounted) return false;
  return showStockfishInstallProgress(context);
}

/// Progress UI for the download/extract step.
Future<bool> showStockfishInstallProgress(BuildContext context) =>
    showInstallProgress(
      context,
      install: (onProgress) =>
          StockfishInstaller.install(onProgress: onProgress),
      cancelled: tr('Stockfish install cancelled'),
    );

/// Progress UI for any one-time download ([install] reports its progress).
Future<bool> showInstallProgress(
  BuildContext context, {
  required Future<void> Function(
    void Function(StockfishInstallProgress) onProgress,
  )
  install,
  required String cancelled,
}) async {
  var success = false;
  String? error;

  await showPxDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return _InstallProgressDialog(
        install: install,
        onDone: (ok, err) {
          success = ok;
          error = err;
          if (context.mounted) Navigator.of(context).pop();
        },
      );
    },
  );

  if (!context.mounted) return success;
  if (!success) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? cancelled)));
  }
  return success;
}

class _InstallProgressDialog extends StatefulWidget {
  const _InstallProgressDialog({required this.install, required this.onDone});
  final Future<void> Function(
    void Function(StockfishInstallProgress) onProgress,
  )
  install;
  final void Function(bool ok, String? error) onDone;

  @override
  State<_InstallProgressDialog> createState() => _InstallProgressDialogState();
}

class _InstallProgressDialogState extends State<_InstallProgressDialog> {
  StockfishInstallProgress _progress = StockfishInstallProgress(
    receivedBytes: 0,
    totalBytes: null,
    phase: tr('Starting'),
  );
  late final DateTime _started;

  @override
  void initState() {
    super.initState();
    _started = DateTime.now();
    _run();
  }

  Future<void> _run() async {
    try {
      await widget.install((p) {
        if (!mounted) return;
        setState(() => _progress = p);
      });
      if (!mounted) return;
      widget.onDone(true, null);
    } catch (e) {
      if (!mounted) return;
      widget.onDone(false, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PxDialogFrame(
      title: tr('Installing'),
      accent: AppColors.accentBlue,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_progress.label, style: AppType.bodyPrimary()),
          const SizedBox(height: 6),
          Text(
            stockfishEtaHint(_progress, _started),
            style: AppType.bodySecondary(size: AppType.minBody),
          ),
          const SizedBox(height: 16),
          PxProgressBar(value: _progress.fraction),
          const SizedBox(height: 12),
          PxLoader(label: tr('Please wait'), accent: AppColors.accentBlue),
        ],
      ),
    );
  }
}
