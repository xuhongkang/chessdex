import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/coach/agnes_client.dart';
import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

bool _askedThisLaunch = false;

/// First time the coach picker shows (and on later launches after "Later"),
/// offer to connect an Agnes AI key. "No thanks" stops asking; the key can
/// still be added from Settings. Skipped until the key store has loaded, so
/// tests and previews never see it.
void maybeOfferAgnesKey(BuildContext context) {
  final keys = AgnesKeyStore.instance;
  final pref = AppSettings.instance.agnesPrompt;
  if (_askedThisLaunch || !keys.loaded || keys.hasKey || pref == 'never') {
    return;
  }
  _askedThisLaunch = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) showAgnesKeyDialog(context, firstTime: true);
  });
}

Future<void> showAgnesKeyDialog(
  BuildContext context, {
  bool firstTime = false,
}) => showPxDialog<void>(
  context: context,
  barrierDismissible: !firstTime,
  builder: (context) => _AgnesKeyDialog(firstTime: firstTime),
);

class _AgnesKeyDialog extends StatefulWidget {
  const _AgnesKeyDialog({required this.firstTime});
  final bool firstTime;

  @override
  State<_AgnesKeyDialog> createState() => _AgnesKeyDialogState();
}

class _AgnesKeyDialogState extends State<_AgnesKeyDialog> {
  final _field = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _close({String? pref}) {
    if (pref != null) AppSettings.instance.update(agnesPrompt: pref);
    Navigator.of(context).pop();
  }

  Future<void> _save() async {
    final key = _field.text.trim();
    if (key.isEmpty) {
      setState(() => _error = tr('Paste your key first.'));
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await AgnesClient().verify(key);
    if (!mounted) return;
    if (ok == false) {
      setState(() {
        _checking = false;
        _error = tr('Agnes rejected that key. Check it and try again.');
      });
      return;
    }
    await AgnesKeyStore.instance.save(key);
    if (!mounted) return;
    _close(pref: 'never');
  }

  @override
  Widget build(BuildContext context) {
    final keys = AgnesKeyStore.instance;
    final dim = AppType.bodySecondary(size: AppType.minBody, height: 1.25);
    return PxDialogFrame(
      title: widget.firstTime
          ? tr('Smarter coach dialogue?')
          : tr('Coach dialogue key'),
      accent: AppColors.accentGreen,
      actions: [
        if (widget.firstTime) ...[
          PxButton(
            title: tr('No thanks'),
            dense: true,
            expand: false,
            onPressed: () => _close(pref: 'never'),
          ),
          PxButton(
            title: tr('Later'),
            dense: true,
            expand: false,
            onPressed: () => _close(pref: 'later'),
          ),
        ] else ...[
          if (keys.hasKey)
            PxButton(
              title: tr('Remove key'),
              dense: true,
              expand: false,
              onPressed: () async {
                await keys.clear();
                if (context.mounted) _close();
              },
            ),
          PxButton(
            title: tr('Cancel'),
            dense: true,
            expand: false,
            onPressed: _close,
          ),
        ],
        PxButton(
          title: _checking ? tr('Checking') : tr('Save'),
          primary: true,
          dense: true,
          expand: false,
          onPressed: _checking ? null : _save,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              'With an Agnes AI key, your coach\'s dialogue is written about the '
              'actual position, in their own words: a handful of lines a game, '
              'plus three thoughts you can ask for with the light bulb. They '
              'talk about the board and never give you moves.',
            ),
            style: AppType.bodyPrimary(size: AppType.minBody, height: 1.25),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'No key? Everything still works. Coaches use their own lines and '
              'read the board themselves. You can add a key any time in '
              'Settings.',
            ),
            style: dim,
          ),
          if (keys.hasKey) ...[
            const SizedBox(height: 8),
            Text(tr('Current key: {key}', {'key': keys.masked}), style: dim),
          ],
          const SizedBox(height: 12),
          PxTextField(
            key: const ValueKey('agnes-key-field'),
            controller: _field,
            label: tr('Agnes API key'),
            obscureText: true,
            autofocus: true,
            onSubmitted: (_) => _save(),
          ),
          if (_checking) ...[
            const SizedBox(height: 10),
            PxLoader(label: tr('Checking the key'), block: 6),
          ],
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: AppType.bodySecondary(
                size: AppType.minBody,
                color: AppColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            tr('Stored in your system keychain, like your platform login.'),
            style: AppType.bodySecondary(size: AppType.minCaption),
          ),
        ],
      ),
    );
  }
}
