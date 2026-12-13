import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/feedback/music_system.dart';
import 'package:chessdex/ui/theme/app_theme.dart';

void main() {
  tearDown(() => MusicSystem.instance.nowPlaying.value = null);

  Future<TestGesture> hover(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Align(alignment: Alignment.bottomRight, child: PxMusicButton()),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getCenter(find.byKey(const ValueKey('music-toggle'))),
    );
    await tester.pump();
    return mouse;
  }

  testWidgets('hovering the music key shows the song scrolling by', (
    tester,
  ) async {
    MusicSystem.instance.nowPlaying.value = MusicTrack.board.songs[3];
    final mouse = await hover(tester);
    expect(find.byKey(const ValueKey('now-playing')), findsOneWidget);
    final line = find.text('Post-Adventure Tea Party by Zane Little Music');
    expect(line, findsWidgets);
    final x0 = tester.getTopLeft(line.first).dx;
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(line.first).dx, lessThan(x0));

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.byKey(const ValueKey('now-playing')), findsNothing);
  });

  testWidgets('no song panel while music is off', (tester) async {
    await hover(tester);
    expect(find.byKey(const ValueKey('now-playing')), findsNothing);
  });
}
