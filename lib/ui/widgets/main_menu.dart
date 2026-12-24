import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/stockfish_install_dialog.dart';

/// Where the title menu (and the town) can take you.
enum MenuPlace { practice, puzzles, online, playback, database }

typedef MenuEntry = ({
  MenuPlace place,
  String title,
  String subtitle,
  Color accent,
});

/// The title menu, in order. Online play is one entry; the site is picked
/// after.
List<MenuEntry> menuEntries() => [
  (
    place: MenuPlace.practice,
    title: tr('Practice'),
    subtitle: tr('Club opponents, ghosts and Stockfish'),
    accent: AppColors.accentBlue,
  ),
  (
    place: MenuPlace.puzzles,
    title: tr('Puzzles'),
    subtitle: tr('Rated tactics and themes, offline'),
    accent: AppColors.accentGreen,
  ),
  (
    place: MenuPlace.online,
    title: tr('Online Play'),
    subtitle: tr('Lichess or Chess.com, with your coach'),
    accent: AppColors.accent,
  ),
  (
    place: MenuPlace.playback,
    title: tr('Playback'),
    subtitle: tr('Your games, shared links, famous games'),
    accent: PixelPalette.cyan,
  ),
  (
    place: MenuPlace.database,
    title: tr('Database'),
    subtitle: tr('Openings, keywords, objectives, coaches'),
    accent: AppColors.accentHot,
  ),
];

/// Goes to [place]; returns once navigation (or a cancelled picker) is done.
Future<void> openMenuPlace(
  BuildContext context,
  WidgetRef ref,
  MenuPlace place,
) async {
  switch (place) {
    case MenuPlace.practice:
      await openPlatform(context, ref, ChessPlatform.practice);
    case MenuPlace.puzzles:
      context.go('/puzzles');
    case MenuPlace.online:
      final site = await showOnlinePlayPicker(context);
      if (site != null && context.mounted) {
        await openPlatform(context, ref, site);
      }
    case MenuPlace.playback:
      context.go('/replay');
    case MenuPlace.database:
      context.go('/database');
  }
}

/// Sets up [platform] and goes to its first screen (sign-in or the lobby).
Future<void> openPlatform(
  BuildContext context,
  WidgetRef ref,
  ChessPlatform platform,
) async {
  final controller = ref.read(appControllerProvider);
  try {
    if (platform.isPractice) {
      final ready = await ensureStockfishInstalled(context);
      if (!ready || !context.mounted) return;
    }
    await controller.selectPlatform(platform);
    if (!context.mounted) return;
    context.go(platform.isPractice ? '/lobby' : '/sign-in');
  } catch (e) {
    if (!context.mounted) return;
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
  }
}

/// Which site to play on.
Future<ChessPlatform?> showOnlinePlayPicker(BuildContext context) =>
    showPxDialog<ChessPlatform>(
      context: context,
      builder: (context) => PxDialogFrame(
        title: tr('Online Play'),
        accent: AppColors.accent,
        actions: [
          PxButton(
            title: tr('Cancel'),
            dense: true,
            expand: false,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(
                'Play real people on your own account. The coach watches '
                'and talks you through it; the site plays as usual.',
              ),
              style: AppType.bodySecondary(size: AppType.minBody),
            ),
            const SizedBox(height: 14),
            PxButton(
              key: const ValueKey('online-lichess'),
              title: 'Lichess',
              subtitle: tr('Open-source arena'),
              accent: AppColors.accentGreen,
              autofocus: true,
              focusOnHover: true,
              onPressed: () => Navigator.of(context).pop(ChessPlatform.lichess),
            ),
            const SizedBox(height: 10),
            PxButton(
              key: const ValueKey('online-chesscom'),
              title: 'Chess.com',
              subtitle: tr('Online play lobby'),
              accent: AppColors.accent,
              focusOnHover: true,
              onPressed: () =>
                  Navigator.of(context).pop(ChessPlatform.chesscom),
            ),
          ],
        ),
      ),
    );
