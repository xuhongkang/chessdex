import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _remember = true;
  bool _loadingCached = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadCached();
  }

  Future<void> _loadCached() async {
    final controller = ref.read(appControllerProvider);
    final cached = await controller.cachedCredentials();
    if (cached != null) {
      _userCtrl.text = cached.username;
      _passCtrl.text = cached.password;
    }
    if (mounted) setState(() => _loadingCached = false);
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final user = _userCtrl.text.trim();
    final pass = _passCtrl.text;
    if (user.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Enter username and password'))),
      );
      return;
    }

    setState(() => _submitting = true);
    final controller = ref.read(appControllerProvider);

    try {
      var session = controller.session;
      if (session == null && controller.platform != null) {
        await controller.selectPlatform(controller.platform!);
        session = controller.session;
      }
      if (session == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr('Select a platform first'))));
        context.go('/');
        return;
      }

      try {
        if (_remember) {
          await controller.saveCredentials(user, pass);
        } else {
          await controller.clearCredentials();
        }
      } catch (e) {
        debugPrint('Credential persist skipped: $e');
      }

      // Stay on this screen until the site session is confirmed. Cloudflare
      // / captcha appears in the web-view overlay; navigation waits for it.
      final result = await session.authenticateForLobby(user, pass);
      if (!mounted) return;
      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  session.errorMessage ??
                  tr('Sign-in did not finish'),
            ),
          ),
        );
        return;
      }
      context.go('/lobby');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Sign-in failed: {error}', {'error': e}))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(appControllerProvider);
    final platformName = controller.platform?.displayName ?? tr('Platform');
    final session = controller.session;
    final status = session?.authStatus;
    final signingIn = _submitting || session?.phase == SessionPhase.signingIn;

    return PxScaffold(
      dex: DexSize.full,
      top: PxTopBar(
        title: tr('Sign in'),
        onBack: signingIn ? null : () => context.go('/'),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _loadingCached
                ? PxLoader(label: tr('Loading saved sign-in'))
                : PxPanel(
                    title: tr('Player 1 · {platform}', {
                      'platform': platformName,
                    }),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PxTextField(
                          controller: _userCtrl,
                          label: tr('Username'),
                          enabled: !signingIn,
                          autofocus: _userCtrl.text.isEmpty,
                          autofillHints: const [AutofillHints.username],
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) =>
                              FocusScope.of(context).nextFocus(),
                        ),
                        const SizedBox(height: 16),
                        PxTextField(
                          controller: _passCtrl,
                          label: tr('Password'),
                          enabled: !signingIn,
                          obscureText: _obscure,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          suffix: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: PxPressable(
                              tooltip: _obscure ? tr('Show') : tr('Hide'),
                              enabled: !signingIn,
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              builder: (context, s) => Padding(
                                padding: const EdgeInsets.all(8),
                                child: PxIcon(
                                  _obscure ? PxIcons.eye : PxIcons.eyeOff,
                                  size: 16,
                                  color: s.active
                                      ? AppColors.accent
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PxToggle(
                          value: _remember,
                          enabled: !signingIn,
                          label: tr('Remember on this device'),
                          onChanged: (v) => setState(() => _remember = v),
                        ),
                        const SizedBox(height: 20),
                        PxButton(
                          title: signingIn ? tr('Signing in') : tr('Continue'),
                          primary: true,
                          enabled: !signingIn,
                          autofocus: _userCtrl.text.isNotEmpty,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 12),
                        if (signingIn) ...[
                          const PxLoader(label: null),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          signingIn
                              ? (status ??
                                    tr(
                                      'Waiting for {platform}. If a security '
                                      'check appears, finish it in the panel — '
                                      'ChessDex stays here until you are signed in.',
                                      {'platform': platformName},
                                    ))
                              : tr(
                                  'ChessDex waits until {platform} confirms the '
                                  'session before opening the lobby.',
                                  {'platform': platformName},
                                ),
                          textAlign: TextAlign.center,
                          style: AppType.bodySecondary(size: AppType.minBody),
                        ),
                        if (session?.errorMessage != null && !signingIn) ...[
                          const SizedBox(height: 12),
                          Text(
                            session!.errorMessage!,
                            textAlign: TextAlign.center,
                            style: AppType.bodySecondary(
                              size: AppType.minBody,
                              color: AppColors.danger,
                            ),
                          ),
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
