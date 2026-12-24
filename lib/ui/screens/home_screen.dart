import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/ui/widgets/settings_dialog.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/screens/town_screen.dart';
import 'package:chessdex/ui/widgets/main_menu.dart';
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

  Future<void> _open(MenuPlace place) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await openMenuPlace(context, ref, place);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.instance,
    builder: (context, _) =>
        AppSettings.instance.townMap ? const TownScreen() : _menu(context),
  );

  Widget _menu(BuildContext context) {
    final entries = menuEntries();

    return PxScaffold(
      dex: DexSize.full,
      corner: const SettingsButton(),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final menu = FocusTraversalGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      PxButton(
                            key: ValueKey('menu-${entries[i].place.name}'),
                            title: entries[i].title,
                            subtitle: entries[i].subtitle,
                            accent: entries[i].accent,
                            enabled: !_busy,
                            autofocus: i == 0,
                            focusOnHover: true,
                            onPressed: () => _open(entries[i].place),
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
              );
              final brand = Column(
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
                ],
              );
              if (!wide) {
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [brand, const SizedBox(height: 24), menu],
                  ),
                );
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: brand),
                    const SizedBox(width: 32),
                    Expanded(child: menu),
                  ],
                ),
              );
            },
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
