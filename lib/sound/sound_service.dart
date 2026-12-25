import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';

// Sounds and music (spec-12). Every sound is a short file in assets/sounds/
// made by tool/make_sounds.dart. Sound is always extra: a sound that fails
// to play is silent, never an error, and nothing in the game is sound-only.

enum Sfx {
  tap('tap'),
  clack('clack'),
  word('word'),
  magic('magic'),
  coin('coin'),
  whoosh('whoosh'),
  reward('reward'),
  building('building');

  const Sfx(this.file);
  final String file;
}

enum MusicTrack {
  village('music_village'),
  songs('music_songs'), // the village, once the Shrine of Songs is found
  daily('music_daily'),
  timeAttack('music_time_attack');

  const MusicTrack(this.file);
  final String file;
}

/// What actually makes the noise. Tests use a fake that records instead.
abstract class SoundBackend {
  void playSfx(Sfx sfx, double volume);
  void playMusic(MusicTrack track, double volume);
  void setMusicVolume(double volume);
  void stopMusic();
  void pauseMusic();
  void resumeMusic();
}

/// Plays nothing: used under `flutter test`, where there's no audio plugin.
class SilentSoundBackend implements SoundBackend {
  const SilentSoundBackend();
  @override
  void playSfx(Sfx sfx, double volume) {}
  @override
  void playMusic(MusicTrack track, double volume) {}
  @override
  void setMusicVolume(double volume) {}
  @override
  void stopMusic() {}
  @override
  void pauseMusic() {}
  @override
  void resumeMusic() {}
}

/// The real thing, through audioplayers. Mixes with whatever else the
/// phone is playing (it never stops someone's podcast).
class AudioSoundBackend implements SoundBackend {
  AudioSoundBackend() {
    _quietly(() => AudioPlayer.global.setAudioContext(AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        )));
  }

  // A few players per sound so quick repeats (tiles!) overlap.
  static const _perSfx = 3;
  final _sfx = <Sfx, List<AudioPlayer>>{};
  final _next = <Sfx, int>{};
  AudioPlayer? _music;

  // What should be heard, and which song is in the player. Every change goes
  // through [_settle], one at a time, and the last word wins: a song still
  // loading when the app is left never starts (it used to play on, out of
  // sight).
  MusicTrack? _track, _loaded;
  double _volume = 0;
  bool _on = false;
  Future<void> _busy = Future.value();

  static void _quietly(Future<void> Function() f) {
    try {
      unawaited(f().catchError((Object _) {}));
    } catch (_) {
      // No sound this time.
    }
  }

  @override
  void playSfx(Sfx sfx, double volume) {
    final players = _sfx.putIfAbsent(sfx, () => [for (int i = 0; i < _perSfx; i++) AudioPlayer()]);
    final i = _next[sfx] ?? 0;
    _next[sfx] = (i + 1) % _perSfx;
    final p = players[i];
    // Stop first: Android's low-latency player otherwise "resumes" the last,
    // finished sound at its old volume instead of starting a new one, so a
    // volume change (or a 0 then back up) didn't take.
    _quietly(() async {
      await p.stop();
      await p.play(AssetSource('sounds/${sfx.file}.wav'), volume: volume, mode: PlayerMode.lowLatency);
    });
  }

  void _sync() => _busy = _busy.then((_) async {
        try {
          await _settle();
        } catch (_) {
          _loaded = null; // No music this time.
        }
      });

  Future<void> _settle() async {
    final track = _track;
    if (track == null || !_on) {
      await _music?.pause();
      return;
    }
    final player = _music ??= AudioPlayer();
    if (_loaded != track) {
      _loaded = null;
      await player.stop();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setSource(AssetSource('sounds/${track.file}.wav'));
      _loaded = track;
      // Left, or another song, while it loaded: the next [_settle] sees to it.
      if (!_on || _track != track) return;
    }
    await player.setVolume(_volume);
    if (!_on || _track != track) return;
    if (player.state != PlayerState.playing) await player.resume();
  }

  @override
  void playMusic(MusicTrack track, double volume) {
    _track = track;
    _volume = volume;
    _on = true;
    _sync();
  }

  @override
  void setMusicVolume(double volume) {
    _volume = volume;
    _sync();
  }

  @override
  void stopMusic() {
    _track = null;
    _sync();
  }

  @override
  void pauseMusic() {
    _on = false;
    _sync();
  }

  @override
  void resumeMusic() {
    _on = true;
    _sync();
  }
}

bool get _underTest => Platform.environment.containsKey('FLUTTER_TEST');

final soundBackendProvider = Provider<SoundBackend>(
  (ref) => _underTest ? const SilentSoundBackend() : AudioSoundBackend(),
);

/// What the game calls: plays sounds and music as the settings allow.
class SoundController {
  SoundController(this._ref) {
    // A change in Settings applies straight away.
    _ref.listen<SettingsData>(settingsProvider, (prev, next) {
      if (prev?.musicOn != next.musicOn || prev?.musicVolume != next.musicVolume) _applyMusic();
    });
  }

  final Ref _ref;
  final _stack = <MusicTrack>[];

  SoundBackend get _backend => _ref.read(soundBackendProvider);
  SettingsData get _settings => _ref.read(settingsProvider);

  void play(Sfx sfx) {
    final s = _settings;
    if (_away || !s.soundsOn || s.soundsVolume <= 0) return;
    _backend.playSfx(sfx, s.soundsVolume);
  }

  /// Starts [track] (a screen calls this when it opens) until [leaveMusic].
  void enterMusic(MusicTrack track) {
    _stack.add(track);
    _applyMusic();
  }

  void leaveMusic(MusicTrack track) {
    final i = _stack.lastIndexOf(track);
    if (i >= 0) _stack.removeAt(i);
    _applyMusic();
  }

  MusicTrack? get currentTrack => _stack.isEmpty ? null : _stack.last;

  void _applyMusic() {
    final s = _settings;
    final track = currentTrack;
    if (track == null || !s.musicOn || s.musicVolume <= 0) {
      _backend.stopMusic();
    } else if (!_away) {
      _backend.playMusic(track, s.musicVolume);
    }
  }

  // The app is out of sight: silent, whatever asks for a song or a sound.
  bool _away = false;

  void pause() {
    _away = true;
    _backend.pauseMusic();
  }

  void resume() {
    if (!_away) return;
    _away = false;
    _applyMusic();
  }
}

final soundProvider = Provider<SoundController>((ref) => SoundController(ref));

/// Plays [sfx] from a plain widget. Does nothing outside a ProviderScope
/// (a few widget tests build buttons on their own).
void playSfx(BuildContext context, Sfx sfx) {
  try {
    ProviderScope.containerOf(context, listen: false).read(soundProvider).play(sfx);
  } catch (_) {
    // No scope, no sound.
  }
}

/// Plays [track] while this widget is on screen; the screen underneath gets
/// its music back when this one closes.
class MusicScope extends ConsumerStatefulWidget {
  const MusicScope({super.key, required this.track, required this.child});

  final MusicTrack track;
  final Widget child;

  @override
  ConsumerState<MusicScope> createState() => _MusicScopeState();
}

class _MusicScopeState extends ConsumerState<MusicScope> {
  late final SoundController _sound;

  @override
  void initState() {
    super.initState();
    _sound = ref.read(soundProvider);
    _sound.enterMusic(widget.track);
  }

  @override
  void dispose() {
    _sound.leaveMusic(widget.track);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Pauses the music while the app is in the background.
class SoundLifecycle extends ConsumerStatefulWidget {
  const SoundLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SoundLifecycle> createState() => _SoundLifecycleState();
}

class _SoundLifecycleState extends ConsumerState<SoundLifecycle> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The app can start up behind a locked screen.
    final now = WidgetsBinding.instance.lifecycleState;
    if (now != null) didChangeAppLifecycleState(now);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final sound = ref.read(soundProvider);
    if (state == AppLifecycleState.resumed) {
      sound.resume();
    } else {
      // Already at the first sign of leaving: Android can take many seconds to
      // say the app is really gone.
      sound.pause();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
