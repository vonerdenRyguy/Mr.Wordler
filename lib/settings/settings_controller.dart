import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/board_grid.dart';
import '../players/players.dart';
import 'word_level.dart';

// Player settings: text size, reduce motion and word level. Saved in
// shared_preferences under their own keys. (Dark mode stays in
// ThemeNotifier, untouched.)

const kAppVersion = '0.1.0'; // keep in step with pubspec.yaml

class SettingsData {
  const SettingsData({
    this.textSizeStep = 0,
    this.reduceMotion = false,
    this.chosenWordLevel,
    this.showTips = true,
    this.homeIntroSeen = true,
    this.storySeen = true,
    this.loaded = false,
    this.musicOn = true,
    this.musicVolume = defaultMusicVolume,
    this.soundsOn = true,
    this.soundsVolume = defaultSoundsVolume,
    this.boardGrid = BoardGridStyle.soft,
  });

  /// How the Words board's squares are marked out (Sprint 1). Per phone.
  final BoardGridStyle boardGrid;

  /// 0 = Normal, 1 = Large, 2 = Extra large.
  final int textSizeStep;
  final bool reduceMotion;

  /// Mr. W's tips on Home (spec-11). Per phone.
  final bool showTips;

  /// Whether this phone has seen the "swipe to look around" card
  /// (spec-11). True until the saved value is read, so it never flashes.
  final bool homeIntroSeen;

  /// Whether this phone has played the opening story (Sprint 1). A phone
  /// that saw the welcome before there was a story counts as having seen it.
  final bool storySeen;

  /// True once the saved settings have been read.
  final bool loaded;

  /// Music and sounds (spec-12). Per phone; on, and fairly quiet, to start.
  final bool musicOn;
  final double musicVolume;
  final bool soundsOn;
  final double soundsVolume;

  static const defaultMusicVolume = 0.4;
  static const defaultSoundsVolume = 0.7;

  /// The word level the player picked (spec-06); null until they pick one.
  final WordLevel? chosenWordLevel;

  /// The level in use: Wordsmith (the puzzle as it always was) until the
  /// player picks another.
  WordLevel get wordLevel => chosenWordLevel ?? WordLevel.wordsmith;

  static const textSizeLabels = ['Normal', 'Large', 'Extra large'];
  static const _textScales = [1.0, 1.15, 1.3];

  /// What the phone's text scale is multiplied by.
  double get textScale => _textScales[textSizeStep];

  SettingsData copyWith({
    int? textSizeStep,
    bool? reduceMotion,
    WordLevel? chosenWordLevel,
    bool? showTips,
    bool? homeIntroSeen,
    bool? storySeen,
    bool? musicOn,
    double? musicVolume,
    bool? soundsOn,
    double? soundsVolume,
    BoardGridStyle? boardGrid,
  }) =>
      SettingsData(
        textSizeStep: textSizeStep ?? this.textSizeStep,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        chosenWordLevel: chosenWordLevel ?? this.chosenWordLevel,
        showTips: showTips ?? this.showTips,
        homeIntroSeen: homeIntroSeen ?? this.homeIntroSeen,
        storySeen: storySeen ?? this.storySeen,
        loaded: loaded,
        musicOn: musicOn ?? this.musicOn,
        musicVolume: musicVolume ?? this.musicVolume,
        soundsOn: soundsOn ?? this.soundsOn,
        soundsVolume: soundsVolume ?? this.soundsVolume,
        boardGrid: boardGrid ?? this.boardGrid,
      );
}

class SettingsController extends StateNotifier<SettingsData> {
  SettingsController() : super(const SettingsData()) {
    _ready = _load();
  }

  static const textSizeKey = 'textSizeStep';
  static const reduceMotionKey = 'reduceMotion';
  static const wordLevelKey = 'wordLevel';
  static const showTipsKey = 'showTips';
  static const homeIntroSeenKey = 'homeIntroSeen';
  static const storySeenKey = 'openingStorySeen';
  static const musicOnKey = 'musicOn';
  static const musicVolumeKey = 'musicVolume';
  static const soundsOnKey = 'soundsOn';
  static const soundsVolumeKey = 'soundsVolume';
  static const boardGridKey = 'boardGrid';

  // The word level is per player (spec-07); text size and Reduce motion
  // belong to the phone.
  final String _wordLevelKey = PlayerKeys.of(wordLevelKey);

  late final Future<void> _ready;

  /// Completes once saved settings have been read.
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = SettingsData(
      textSizeStep: (prefs.getInt(textSizeKey) ?? 0).clamp(0, 2),
      reduceMotion: prefs.getBool(reduceMotionKey) ?? false,
      // Keep a level picked while this was loading.
      chosenWordLevel: state.chosenWordLevel ?? wordLevelFromName(prefs.getString(_wordLevelKey)),
      showTips: prefs.getBool(showTipsKey) ?? true,
      homeIntroSeen: prefs.getBool(homeIntroSeenKey) ?? false,
      storySeen: prefs.getBool(storySeenKey) ?? prefs.containsKey(homeIntroSeenKey),
      loaded: true,
      musicOn: prefs.getBool(musicOnKey) ?? true,
      musicVolume: (prefs.getDouble(musicVolumeKey) ?? SettingsData.defaultMusicVolume).clamp(0.0, 1.0),
      soundsOn: prefs.getBool(soundsOnKey) ?? true,
      soundsVolume: (prefs.getDouble(soundsVolumeKey) ?? SettingsData.defaultSoundsVolume).clamp(0.0, 1.0),
      boardGrid: BoardGridStyle.fromName(prefs.getString(boardGridKey)),
    );
  }

  /// Changes to [next] and saves the one [value] that is different.
  Future<void> _keep(String key, Object value, SettingsData next) async {
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await switch (value) {
      bool v => prefs.setBool(key, v),
      int v => prefs.setInt(key, v),
      double v => prefs.setDouble(key, v),
      _ => prefs.setString(key, '$value'),
    };
  }

  Future<void> setShowTips(bool value) => _keep(showTipsKey, value, state.copyWith(showTips: value));

  Future<void> markStorySeen() => _keep(storySeenKey, true, state.copyWith(storySeen: true));

  Future<void> markHomeIntroSeen() => _keep(homeIntroSeenKey, true, state.copyWith(homeIntroSeen: true));

  /// Shows the welcome again the next time Home is on top.
  Future<void> replayWelcome() => _keep(homeIntroSeenKey, false, state.copyWith(homeIntroSeen: false));

  Future<void> setMusicOn(bool value) => _keep(musicOnKey, value, state.copyWith(musicOn: value));

  Future<void> setMusicVolume(double value) => _keep(musicVolumeKey, value.clamp(0.0, 1.0), state.copyWith(musicVolume: value.clamp(0.0, 1.0)));

  Future<void> setSoundsOn(bool value) => _keep(soundsOnKey, value, state.copyWith(soundsOn: value));

  Future<void> setSoundsVolume(double value) => _keep(soundsVolumeKey, value.clamp(0.0, 1.0), state.copyWith(soundsVolume: value.clamp(0.0, 1.0)));

  Future<void> setWordLevel(WordLevel level) => _keep(_wordLevelKey, level.name, state.copyWith(chosenWordLevel: level));

  Future<void> setTextSizeStep(int step) => _keep(textSizeKey, step.clamp(0, 2), state.copyWith(textSizeStep: step.clamp(0, 2)));

  Future<void> setBoardGrid(BoardGridStyle style) => _keep(boardGridKey, style.name, state.copyWith(boardGrid: style));

  Future<void> setReduceMotion(bool value) => _keep(reduceMotionKey, value, state.copyWith(reduceMotion: value));
}

final settingsProvider = StateNotifierProvider<SettingsController, SettingsData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return SettingsController();
});
