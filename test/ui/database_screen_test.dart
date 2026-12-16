import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/bridge/webview_bridge.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/screens/database_screen.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

import '../support/fake_session.dart';

void main() {
  setUp(() => FeedbackSystem.instance.debugSink = (_) {});

  Future<void> pumpDb(
    WidgetTester tester,
    Size size, {
    DbSection section = DbSection.openings,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final openings = OpeningRepository();
    await tester.runAsync(openings.initFromAssets);
    final controller = AppController(
      bridge: WebViewBridge(),
      credentials: CredentialStore(),
      openings: openings,
      objectivesStore: MemObjectivesStore(),
    )..openingsReady = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith((_) => controller)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: DatabaseScreen(initial: section),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(1440, 900)),
  ]) {
    testWidgets('every section renders on $name', (tester) async {
      await pumpDb(tester, size);
      for (final s in DbSection.values) {
        await tester.tap(find.byKey(ValueKey('db-${s.name}')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull, reason: s.name);
      }
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('objectives document every branch and task', (tester) async {
    await pumpDb(tester, const Size(1440, 900), section: DbSection.objectives);
    for (final c in Objective.values) {
      final card = find.byKey(
        ValueKey('db-objective-${c.name}'),
        skipOffstage: false,
      );
      await tester.scrollUntilVisible(
        card,
        300,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('db-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(card, findsOneWidget, reason: c.name);
      for (final l in c.allLenses) {
        expect(
          find.byKey(
            ValueKey('db-lens-${c.name}-${l.name}'),
            skipOffstage: false,
          ),
          findsOneWidget,
          reason: '${c.name}/${l.name}',
        );
        final pins = {
          for (final p in GamePhase.values)
            for (final u in c.lenses(p))
              if (u.lens == l && u.pin != null) u.pin!,
        };
        for (final b in l.def.branches) {
          if (pins.isNotEmpty && !pins.contains(b.id)) continue;
          expect(
            find.byKey(
              ValueKey('db-branch-${c.name}-${l.name}-${b.id}'),
              skipOffstage: false,
            ),
            findsOneWidget,
            reason: '${c.name}/${l.name}/${b.id}',
          );
          for (final t in b.tasks) {
            expect(
              find.byKey(
                ValueKey('db-task-${l.name}-${b.id}-${t.name}'),
                skipOffstage: false,
              ),
              findsOneWidget,
            );
          }
        }
      }
      expect(find.text(c.credited, skipOffstage: false), findsWidgets);
    }
    expect(find.textContaining('lower-rated'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('people and keywords link to each other', (tester) async {
    await pumpDb(tester, const Size(1440, 900), section: DbSection.keywords);
    await tester.tap(find.byKey(const ValueKey('kw-passed')));
    await tester.pump(const Duration(milliseconds: 100));
    // The dex frame leaves one of these below the fold; both are still built.
    expect(find.text('PEOPLE', skipOffstage: false), findsNWidgets(2));
    final tarrasch = find.byKey(
      const ValueKey('kw-person-Tarrasch'),
      skipOffstage: false,
    );
    expect(tarrasch, findsNWidgets(2), reason: 'on the card and in the list');

    await tester.ensureVisible(tarrasch.first);
    await tester.tap(tarrasch.first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('kw-person-card-Tarrasch')), findsOne);
    expect(find.text('SIEGBERT TARRASCH'), findsOne);
    expect(find.text('ABOUT'), findsOne);
    expect(
      find.textContaining('He turned Steinitz\'s theory into rules'),
      findsOne,
    );
    await tester.tap(find.byKey(const ValueKey('kw-link-rook')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('kw-board-rook')), findsOne);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('coaches show their objectives and quick checks', (tester) async {
    await pumpDb(tester, const Size(1440, 900), section: DbSection.coaches);
    final c = CoachId.values.first;
    expect(find.byKey(ValueKey('db-coach-checks-${c.name}')), findsOneWidget);
    for (final t in c.objectives) {
      expect(find.text(t.chip), findsWidgets);
    }
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the explorer hops from position to position', (tester) async {
    await pumpDb(tester, const Size(1440, 900));
    expect(find.text('STARTING POSITION'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('db-move-e2e4')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('db-move-e7e5')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('db-move-e7e5')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('1.e4'), findsOneWidget);
    expect(find.byKey(const ValueKey('db-move-g1f3')), findsOneWidget);

    // Jump back to the start from the move trail.
    await tester.tap(find.text('START'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('STARTING POSITION'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('search jumps straight to a named line', (tester) async {
    await pumpDb(tester, const Size(1440, 900));
    await tester.enterText(find.byType(TextField), 'najdorf');
    await tester.pump(const Duration(milliseconds: 200));
    final hit = find.textContaining('Najdorf').first;
    await tester.tap(hit);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('db-position')),
        matching: find.textContaining('Najdorf'),
      ),
      findsWidgets,
    );
    await tester.pump(const Duration(seconds: 2));
  });
}
