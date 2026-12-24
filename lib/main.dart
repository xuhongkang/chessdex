import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:chessdex/puzzles/puzzle_progress.dart';
import 'package:chessdex/app_router.dart';
import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/history/famous_dialogue.dart';
import 'package:chessdex/history/game_history.dart';
import 'package:chessdex/history/share_links.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/feedback/music_system.dart';
import 'package:chessdex/openings/book_stars.dart';
import 'package:chessdex/practice/practice_progress.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final container = ProviderContainer();
  await container.read(appControllerProvider).bootstrap();
  await AppSettings.instance.load();
  await I18n.instance.use(AppSettings.instance.appLanguage);
  await PracticeProgress.instance.load();
  unawaited(PuzzleProgress.instance.load());
  unawaited(AgnesKeyStore.instance.load());
  await BookStars.instance.load();
  await GameHistory.instance.load();
  unawaited(FamousDialogue.instance.load());
  // ignore: unawaited_futures
  FeedbackSystem.instance.preload();

  runApp(
    UncontrolledProviderScope(container: container, child: const ChessDexApp()),
  );
  final router = container.read(appRouterProvider);
  unawaited(listenForShareLinks(router));
  void cueMusic() => unawaited(
    MusicSystem.instance.cue(
      MusicTrack.forPath(router.routerDelegate.currentConfiguration.uri.path),
    ),
  );
  router.routerDelegate.addListener(cueMusic);
  cueMusic();
}

class ChessDexApp extends ConsumerWidget {
  const ChessDexApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return ListenableBuilder(
      listenable: I18n.instance,
      builder: (context, _) {
        final language = I18n.instance.language;
        return MaterialApp.router(
          title: 'ChessDex',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          locale: language.locale,
          supportedLocales: [for (final l in AppLanguage.values) l.locale],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
          // Most text is translated outside the widget tree, so a language
          // change rebuilds every screen.
          builder: (context, child) => KeyedSubtree(
            key: ValueKey(language),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
