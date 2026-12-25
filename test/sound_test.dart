import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/sound/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what the game asked to play instead of playing it.
class FakeSoundBackend implements SoundBackend {
  final sfx = <Sfx>[];
  final volumes = <double>[];
  MusicTrack? playing;
  double? musicVolume;
  bool paused = false;

  @override
  void playSfx(Sfx s, double volume) {
    sfx.add(s);
    volumes.add(volume);
  }

  @override
  void playMusic(MusicTrack track, double volume) {
    playing = track;
    musicVolume = volume;
    paused = false;
  }

  @override
  void setMusicVolume(double volume) => musicVolume = volume;
  @override
  void stopMusic() => playing = null;
  @override
  void pauseMusic() => paused = true;
  @override
  void resumeMusic() => paused = false;
}

void main() {
  Future<(ProviderContainer, FakeSoundBackend)> setUp(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final fake = FakeSoundBackend();
    final c = ProviderContainer(overrides: [soundBackendProvider.overrideWithValue(fake)]);
    addTearDown(c.dispose);
    await c.read(settingsProvider.notifier).ready;
    return (c, fake);
  }

  test('nothing starts while the app is out of sight; the right song is back after', () async {
    final (c, fake) = await setUp({});
    final sound = c.read(soundProvider);
    // The app is left before its first song has even been asked for.
    sound.pause();
    sound.enterMusic(MusicTrack.village);
    sound.play(Sfx.tap);
    expect(fake.playing, isNull);
    expect(fake.sfx, isEmpty);

    // A setting that changes meanwhile starts nothing either.
    await c.read(settingsProvider.notifier).setMusicVolume(0.7);
    expect(fake.playing, isNull);

    sound.enterMusic(MusicTrack.daily);
    sound.resume();
    expect(fake.playing, MusicTrack.daily);
    expect(fake.paused, isFalse);
    expect(fake.musicVolume, 0.7);
  });

  test('music and sounds start on, fairly quiet', () async {
    final (c, _) = await setUp({});
    final s = c.read(settingsProvider);
    expect(s.musicOn, isTrue);
    expect(s.soundsOn, isTrue);
    expect(s.musicVolume, SettingsData.defaultMusicVolume);
    expect(s.soundsVolume, SettingsData.defaultSoundsVolume);
  });

  test('music and sounds settings are saved and read back', () async {
    final (c, _) = await setUp({});
    final n = c.read(settingsProvider.notifier);
    await n.setMusicOn(false);
    await n.setMusicVolume(0.25);
    await n.setSoundsOn(false);
    await n.setSoundsVolume(1.5); // clamped
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('musicOn'), isFalse);
    expect(prefs.getDouble('musicVolume'), 0.25);
    expect(prefs.getBool('soundsOn'), isFalse);
    expect(prefs.getDouble('soundsVolume'), 1.0);

    final again = SettingsController();
    await again.ready;
    expect(again.state.musicOn, isFalse);
    expect(again.state.musicVolume, 0.25);
    expect(again.state.soundsOn, isFalse);
    expect(again.state.soundsVolume, 1.0);
    again.dispose();
  });

  test('sounds play at the chosen volume, and not at all when off', () async {
    final (c, fake) = await setUp({'soundsVolume': 0.5});
    final sound = c.read(soundProvider);
    sound.play(Sfx.clack);
    expect(fake.sfx, [Sfx.clack]);
    expect(fake.volumes, [0.5]);
    await c.read(settingsProvider.notifier).setSoundsOn(false);
    sound.play(Sfx.coin);
    expect(fake.sfx, [Sfx.clack]);
  });

  test('a screen\'s music plays over the one underneath and gives it back', () async {
    final (c, fake) = await setUp({});
    final sound = c.read(soundProvider);
    sound.enterMusic(MusicTrack.village);
    expect(fake.playing, MusicTrack.village);
    sound.enterMusic(MusicTrack.daily);
    expect(fake.playing, MusicTrack.daily);
    sound.leaveMusic(MusicTrack.daily);
    expect(fake.playing, MusicTrack.village);
    sound.leaveMusic(MusicTrack.village);
    expect(fake.playing, isNull);
  });

  test('turning music off stops it; turning it on starts it again', () async {
    final (c, fake) = await setUp({});
    final sound = c.read(soundProvider);
    sound.enterMusic(MusicTrack.village);
    await c.read(settingsProvider.notifier).setMusicOn(false);
    expect(fake.playing, isNull);
    await c.read(settingsProvider.notifier).setMusicOn(true);
    expect(fake.playing, MusicTrack.village);
    await c.read(settingsProvider.notifier).setMusicVolume(0.8);
    expect(fake.musicVolume, 0.8);
  });

  Future<FakeSoundBackend> spell(WidgetTester tester, String word) async {
    SharedPreferences.setMockInitialValues({});
    final fake = FakeSoundBackend();
    final letters = word.split('');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        soundBackendProvider.overrideWithValue(fake),
        gridConfigProvider.overrideWithValue(GridConfig(boardWidth: letters.length, boardHeight: 1, rackSize: letters.length)),
        wordCheckProvider.overrideWithValue((w) async => w == word),
      ],
      child: const MaterialApp(home: Scaffold(body: GridBoardView())),
    ));
    final container = ProviderScope.containerOf(tester.element(find.byType(GridBoardView)));
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: List.filled(letters.length, null),
      rackCells: letters,
      pool: const [],
      dealtLetters: letters,
    );
    await tester.pump();
    for (int i = 0; i < letters.length; i++) {
      controller.moveTile(TileLocation(TileZone.rack, i), TileLocation(TileZone.board, i));
      await tester.pump();
      await tester.pump();
    }
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('each tile clacks; a word chimes', (tester) async {
    final fake = await spell(tester, 'CAT');
    expect(fake.sfx, [Sfx.clack, Sfx.clack, Sfx.clack, Sfx.word]);
  });

  testWidgets('a magic word chimes brighter', (tester) async {
    final fake = await spell(tester, 'WELL');
    expect(fake.sfx.last, Sfx.magic);
    expect(fake.sfx.where((s) => s == Sfx.clack), hasLength(4));
  });

  test('music stays off when it was saved off', () async {
    final (c, fake) = await setUp({'musicOn': false});
    c.read(soundProvider).enterMusic(MusicTrack.timeAttack);
    expect(fake.playing, isNull);
  });
}
