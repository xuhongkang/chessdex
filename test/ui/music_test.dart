import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/ui/feedback/feedback_settings.dart';
import 'package:chessdex/ui/feedback/music_system.dart';

void main() {
  test('each kind of screen has its own loop', () {
    expect(MusicTrack.forPath('/'), MusicTrack.menu);
    expect(MusicTrack.forPath('/lobby'), MusicTrack.menu);
    expect(MusicTrack.forPath('/game'), MusicTrack.board);
    expect(MusicTrack.forPath('/replay'), MusicTrack.replay);
    expect(MusicTrack.forPath('/database'), MusicTrack.database);
    for (final t in MusicTrack.values) {
      for (final s in t.songs) {
        expect(File('assets/${s.asset}').existsSync(), isTrue, reason: s.asset);
        expect(s.gain, inInclusiveRange(0.05, 1));
        expect(s.title, isNotEmpty);
      }
    }
    expect(MusicTrack.board.songs.length, greaterThan(1));
  });

  test('board music never repeats the song that just played', () {
    final music = MusicSystem.instance;
    final seen = <Song>{};
    var last = music.pickSong(MusicTrack.board);
    for (var i = 0; i < 200; i++) {
      final next = music.pickSong(MusicTrack.board);
      expect(next, isNot(same(last)));
      seen.add(next);
      last = next;
    }
    expect(seen, hasLength(MusicTrack.board.songs.length));
    expect(music.pickSong(MusicTrack.menu), same(MusicTrack.menu.songs.single));
    expect(music.pickSong(MusicTrack.menu), same(MusicTrack.menu.songs.single));
  });

  test('music and sound effects toggle separately', () {
    final s = FeedbackSettings();
    expect(s.musicEnabled, isTrue);
    s.toggleMusic();
    expect(s.musicEnabled, isFalse);
    expect(s.sfxEnabled, isTrue);
    s.toggleMute();
    expect(s.sfxEnabled, isFalse);
    expect(s.musicEnabled, isFalse);
  });
}
