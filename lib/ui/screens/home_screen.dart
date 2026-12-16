import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/ui/widgets/settings_dialog.dart';
import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/stockfish_install_dialog.dart';
import 'package:chessdex/ui/widgets/update_dialog.dart';

/// Title screen: logo + arcade menu (mouse or arrows + Enter).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !kReleaseMode) return;
      unawaited(checkForAppUpdate(context));
    });
  }

  Future<void> _choose(
    ChessPlatform platform, {
    required String nextRoute,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final controller = ref.read(appControllerProvider);
    try {
      if (platform.isPractice) {
        final ready = await ensureStockfishInstalled(context);
        if (!ready) return;
        if (!mounted) return;
      }
      await controller.selectPlatform(platform);
      if (!mounted) return;
      context.go(nextRoute);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Could not open {platform}: {error}', {
              'platform': platform.displayName,
              'error': e,
            }),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = [
      (
        title: 'Lichess',
        subtitle: tr('Open-source arena'),
        accent: AppColors.accentGreen,
        onPressed: () => _choose(ChessPlatform.lichess, nextRoute: '/sign-in'),
      ),
      (
        title: 'Chess.com',
        subtitle: tr('Online play lobby'),
        accent: AppColors.accent,
        onPressed: () => _choose(ChessPlatform.chesscom, nextRoute: '/sign-in'),
      ),
      (
        title: tr('Practice'),
        subtitle: tr('Offline vs Stockfish'),
        accent: AppColors.accentBlue,
        onPressed: () => _choose(ChessPlatform.practice, nextRoute: '/lobby'),
      ),
      (
        title: tr('Playback'),
        subtitle: tr('Your games, shared links, famous games'),
        accent: PixelPalette.cyan,
        onPressed: () => context.go('/replay'),
      ),
      (
        title: tr('Database'),
        subtitle: tr('Openings, keywords, objectives, coaches'),
        accent: AppColors.accentHot,
        onPressed: () => context.go('/database'),
      ),
    ];

    return PxScaffold(
      dex: DexSize.full,
      corner: const SettingsButton(),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: FocusTraversalGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _PieceParade(),
                  const SizedBox(height: 16),
                  const Center(
                    child: _Bob(
                      child: PxLogo(text: 'Chess', tail: 'Dex', size: 64),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      tr('PIXEL CHESS ARCADE'),
                      style: AppType.label(color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 24),
                  for (var i = 0; i < entries.length; i++) ...[
                    PxButton(
                          title: entries[i].title,
                          subtitle: entries[i].subtitle,
                          accent: entries[i].accent,
                          enabled: !_busy,
                          autofocus: i == 0,
                          focusOnHover: true,
                          onPressed: entries[i].onPressed,
                        )
                        .animate()
                        .fadeIn(
                          delay: (120 + 80 * i).ms,
                          duration: AppMotion.fast,
                        )
                        .slideX(begin: -0.06, curve: AppMotion.snappy),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: _busy
                        ? const PxLoader(center: false)
                        : PxKeyHints([
                            tr('WASD / ARROWS SELECT'),
                            tr('ENTER START'),
                            tr('M MUSIC'),
                            tr('V SOUND'),
                          ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slow stepped idle float.
class _Bob extends StatefulWidget {
  const _Bob({required this.child});
  final Widget child;

  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -4 * const StepCurve(2).transform(_c.value)),
        child: child,
      ),
    );
  }
}

/// A row of pixel pieces that hop in sequence.
class _PieceParade extends StatefulWidget {
  const _PieceParade();

  @override
  State<_PieceParade> createState() => _PieceParadeState();
}

class _PieceParadeState extends State<_PieceParade>
    with SingleTickerProviderStateMixin {
  static const _keys = [
    'wP',
    'wN',
    'wB',
    'wR',
    'wQ',
    'wK',
    'bK',
    'bQ',
    'bR',
    'bB',
    'bN',
    'bP',
  ];

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final hop = (_c.value * _keys.length).floor();
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _keys.length; i++)
                  Transform.translate(
                    offset: Offset(0, i == hop ? -6 : 0),
                    child: PxSprite(_keys[i], size: 32),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
