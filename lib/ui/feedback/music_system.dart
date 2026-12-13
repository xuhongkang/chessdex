import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'package:chessdex/ui/feedback/feedback_settings.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

/// One piece of music. Sources and licenses are in `assets/music/SOURCES.md`
/// (all CC0 / public domain, no vocals).
@immutable
class Song {
  const Song(this.asset, this.title, this.artist, this.gain);

  final String asset;
  final String title;
  final String artist;

  /// Evens out the songs: each one lands near -24 dB average loudness at
  /// full music volume, well under the sound effects.
  final double gain;
}

/// What plays on each kind of screen.
enum MusicTrack {
  menu([Song('music/menu.m4a', 'Apple Cider', 'Zane Little Music', 0.41)]),
  board([
    Song(
      'music/board_flowerbed_fields.m4a',
      'Flowerbed Fields',
      'Zane Little Music',
      0.65,
    ),
    Song('music/board_sunny_day.m4a', 'Sunny Day', 'Zane Little Music', 0.35),
    Song(
      'music/board_stumble_around.m4a',
      'Stumble Around',
      'Zane Little Music',
      0.44,
    ),
    Song(
      'music/board_tea_party.m4a',
      'Post-Adventure Tea Party',
      'Zane Little Music',
      0.26,
    ),
    Song(
      'music/board_cool_factor.m4a',
      'The Cool Factor',
      'Zane Little Music',
      0.29,
    ),
  ]),
  replay([Song('music/replay.m4a', 'Forget Me Not', 'Kistol', 1)]),
  database([Song('music/database.m4a', 'Bluebonnet', 'Kistol', 0.85)]);

  const MusicTrack(this.songs);

  /// A single song loops; several play one after another in random order.
  final List<Song> songs;

  /// Which music plays on a route.
  static MusicTrack forPath(String path) => switch (path) {
    '/game' => board,
    '/replay' => replay,
    '/database' => database,
    _ => menu,
  };
}

/// Plays one song at a time, quietly, and crossfades between screens.
/// Follows [FeedbackSettings.musicEnabled] and [FeedbackSettings.musicVolume];
/// independent of the sound-effects mute.
class MusicSystem {
  MusicSystem._();
  static final MusicSystem instance = MusicSystem._();

  static const _fade = Duration(milliseconds: 600);
  static const _steps = 12;

  FeedbackSettings get _settings => FeedbackSystem.instance.settings;

  AudioPlayer? _player;
  MusicTrack? _track;
  MusicTrack? _playingTrack;
  bool _listening = false;
  Timer? _fader;
  Completer<void>? _fading;
  double _level = 0;
  final _random = math.Random();
  final _lastPlayed = <MusicTrack, Song>{};

  /// The song playing now, or null while music is off.
  final nowPlaying = ValueNotifier<Song?>(null);

  MusicTrack? get track => _track;

  double get _target => _settings.musicEnabled
      ? _settings.musicVolume * (nowPlaying.value?.gain ?? 1)
      : 0;

  /// The next song for [track]: any of its songs except the one it played
  /// last.
  @visibleForTesting
  Song pickSong(MusicTrack track) {
    final last = _lastPlayed[track];
    final pool = track.songs.where((s) => s != last).toList();
    final song = pool.isEmpty
        ? track.songs.first
        : pool[_random.nextInt(pool.length)];
    _lastPlayed[track] = song;
    return song;
  }

  /// Switch to [track] (no-op if it is already playing).
  Future<void> cue(MusicTrack track) async {
    if (!_listening) {
      _listening = true;
      _settings.addListener(_onSettings);
    }
    if (_track == track && _player != null) return;
    _track = track;
    if (!_settings.musicEnabled) return;
    await _start(track);
  }

  Future<void> _start(MusicTrack track) async {
    final song = pickSong(track);
    try {
      final old = _player;
      if (old != null) {
        await _fadeTo(0);
        await old.stop();
      } else {
        _player = AudioPlayer();
        _player!.onPlayerComplete.listen((_) => _onSongEnd());
      }
      final p = _player!;
      await p.setReleaseMode(
        track.songs.length == 1 ? ReleaseMode.loop : ReleaseMode.stop,
      );
      _level = 0;
      _playingTrack = track;
      nowPlaying.value = song;
      await p.setVolume(0);
      await p.play(AssetSource(song.asset), volume: 0);
      await _fadeTo(_target);
    } catch (e) {
      debugPrint('MusicSystem ${song.title} failed: $e');
    }
  }

  void _onSongEnd() {
    final track = _track;
    if (track == null || track.songs.length == 1) return;
    if (!_settings.musicEnabled) return;
    unawaited(_start(track));
  }

  void _onSettings() {
    final p = _player;
    final track = _track;
    if (!_settings.musicEnabled) {
      nowPlaying.value = null;
      if (p != null) {
        unawaited(_fadeTo(0).then((_) => p.pause()));
      }
      return;
    }
    if (p == null || p.state != PlayerState.playing) {
      if (track != null) {
        if (p != null &&
            p.state == PlayerState.paused &&
            _playingTrack == track) {
          nowPlaying.value = _lastPlayed[track];
          unawaited(p.resume().then((_) => _fadeTo(_target)));
        } else {
          unawaited(_start(track));
        }
      }
      return;
    }
    unawaited(_fadeTo(_target));
  }

  Future<void> _fadeTo(double target) {
    _fader?.cancel();
    if (_fading case final f? when !f.isCompleted) f.complete();
    final p = _player;
    if (p == null) return Future.value();
    final from = _level;
    final done = _fading = Completer<void>();
    var i = 0;
    _fader = Timer.periodic(_fade ~/ _steps, (t) {
      i++;
      _level = from + (target - from) * (i / _steps);
      unawaited(p.setVolume(_level.clamp(0.0, 1.0)));
      if (i >= _steps) {
        t.cancel();
        if (!done.isCompleted) done.complete();
      }
    });
    return done.future;
  }
}
