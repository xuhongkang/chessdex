import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:chessdex/puzzles/puzzle_screen.dart';
import 'package:chessdex/ui/arcade/px_transitions.dart';
import 'package:chessdex/ui/screens/database_screen.dart';
import 'package:chessdex/ui/screens/game_screen.dart';
import 'package:chessdex/ui/screens/home_screen.dart';
import 'package:chessdex/ui/screens/lobby_screen.dart';
import 'package:chessdex/ui/screens/playback_screen.dart';
import 'package:chessdex/ui/screens/shell_screen.dart';
import 'package:chessdex/ui/screens/sign_in_screen.dart';

final _rootKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => ShellScreen(child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => pxPage(state, const HomeScreen()),
          ),
          GoRoute(
            path: '/sign-in',
            pageBuilder: (context, state) =>
                pxPage(state, const SignInScreen()),
          ),
          GoRoute(
            path: '/lobby',
            pageBuilder: (context, state) => pxPage(state, const LobbyScreen()),
          ),
          GoRoute(
            path: '/puzzles',
            pageBuilder: (context, state) =>
                pxPage(state, const PuzzleScreen()),
          ),
          GoRoute(
            path: '/database',
            pageBuilder: (context, state) {
              final section = DbSection.values
                  .where((s) => s.name == state.uri.queryParameters['section'])
                  .firstOrNull;
              return pxPage(
                state,
                DatabaseScreen(initial: section ?? DbSection.openings),
              );
            },
          ),
          GoRoute(
            path: '/replay',
            pageBuilder: (context, state) {
              final q = state.uri.queryParameters;
              return pxPage(
                state,
                PlaybackScreen(
                  link: q['link'],
                  id: q['id'],
                  famous: q['famous'],
                ),
              );
            },
          ),
          GoRoute(
            path: '/game',
            pageBuilder: (context, state) => pxPage(state, const GameScreen()),
          ),
        ],
      ),
    ],
  );
});
