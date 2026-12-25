// What the game says it does, it does: shrines give their gift and say so,
// a new level pays coins, a word that clears no fog says why, and every font
// the code asks for is one the app ships.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/sound/sound_service.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_rewards.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart' show skipHomeIntro;
import 'sound_test.dart' show FakeSoundBackend;
import 'widget_test.dart' show loadAppFonts;

final _map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed, slot: 0);
int _shrineCell(ShrineKind k) => _map.specials.firstWhere((s) => s.shrine == k).cell;

/// A village with [word] starting on [cell], its rewards not worked out yet.
Map<String, dynamic> _save(String word, int cell, {List<String> shrines = const [], List<int> levelTreats = const []}) {
  final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
  for (var i = 0; i < word.length; i++) {
    board[cell + i] = word[i];
  }
  return {
    'boardCells': board,
    'rackCells': List<String>.filled(10, 'E'),
    'pool': List<String>.filled(50, 'E'),
    'dealtLetters': [...word.split(''), ...List<String>.filled(10, 'E')],
    'lastCashedOutScore': 0,
    'discoveredWords': <String>[],
    'everUsed': <int>[],
    'cleared': '',
    'shrines': shrines,
    'levelTreats': levelTreats,
    'saveVersion': 7,
    'planet': {'slot': 0},
    'tidiedLoose': true,
  };
}

Future<FakeSoundBackend> _open(WidgetTester tester, Map<String, dynamic> save, {int xp = 0}) async {
  final sound = FakeSoundBackend();
  SharedPreferences.setMockInitialValues({
    'infiniteEstateVillageSave': jsonEncode(save),
    'portfolioData': jsonEncode({'totalXp': xp, 'currency': 0}),
  });
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await skipHomeIntro();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      soundBackendProvider.overrideWithValue(sound),
      wordCheckProvider.overrideWithValue((w) async => const {'CAT', 'PLANTER'}.contains(w.toUpperCase())),
      wordsOfTheDayProvider.overrideWith((ref) async => const []),
    ],
    child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('home-my-village')));
  return sound;
}

/// Every reward moment's text, closing each one.
Future<List<String>> _moments(WidgetTester tester) async {
  final seen = <String>[];
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    for (final label in ['Hooray!', 'Collect']) {
      final button = find.text(label);
      if (button.evaluate().isEmpty) continue;
      await tester.pump(const Duration(seconds: 1));
      seen.add(tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('|'));
      await tester.tap(button.last, warnIfMissed: false);
      for (var k = 0; k < 30; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }
  return seen;
}

ProviderContainer _game(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(GridRackView)), listen: false);

void main() {
  setUpAll(loadAppFonts);

  test('levels pay 10 coins, every fifth 25, and only once', () {
    expect([for (var l = 2; l <= 6; l++) levelCoins(l)], [10, 10, 10, 25, 10]);
    expect(unpaidLevels(1, {}), isEmpty);
    expect(unpaidLevels(5, {2, 4}), [3, 5]);
  });

  test('the Shrine of Wind adds a free Swap, with or without a Farm', () {
    expect(freeSwapsLeft(used: 0, hasFarm: false, hasWind: true), 2);
    expect(freeSwapsLeft(used: 0, hasFarm: true, hasWind: true), 3);
    expect(nextSwapCost(used: 2, hasFarm: true, hasWind: true), 0);
    expect(freeSwapsLeft(used: 9, hasFarm: true, hasWind: true), 0);
  });

  test('every font the code names is in pubspec.yaml', () {
    final shipped = RegExp(r'- family: (\S+)').allMatches(File('pubspec.yaml').readAsStringSync()).map((m) => m[1]).toSet();
    expect(shipped, isNotEmpty);
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in RegExp(r"fontFamily: '([^']+)'").allMatches(f.readAsStringSync())) {
        expect(shipped, contains(m[1]), reason: f.path);
      }
    }
  });

  test('every sound and song is a real file', () {
    for (final f in [...Sfx.values.map((s) => s.file), ...MusicTrack.values.map((t) => t.file)]) {
      expect(File('assets/sounds/$f.wav').existsSync(), isTrue, reason: f);
    }
  });

  test('from every harbor, alone or in any family, you can build on every shrine', () {
    for (var slot = 0; slot < kHarborSlots; slot++) {
      final cells = <int>{};
      for (final family in [
        {slot},
        {slot, 0, 1},
        {for (var s = 0; s < kHarborSlots; s++) s},
      ]) {
        final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed, slot: slot, familySlots: family);
        final shrines = map.specials.where((s) => s.shrine != null).toList();
        expect(shrines, hasLength(4));
        expect({for (final s in map.specials) s.cell}, hasLength(map.specials.length), reason: 'no two on one square');
        for (final s in shrines) {
          final why = 'slot $slot, family $family, ${s.shrine}';
          expect(map.isSeaIndex(s.cell) || map.isReservedIndex(s.cell), isFalse, reason: why);
          expect(landOwner(s.cell ~/ kPlanetBoard, s.cell % kPlanetBoard, slot, family), isNull, reason: why);
          final ring = switch (s.shrine!) {
            ShrineKind.sight => Ring.forest,
            ShrineKind.plenty => Ring.mountains,
            _ => Ring.hills,
          };
          expect(map.ringAtIndex(s.cell), ring, reason: why);
          cells.add(s.cell);
        }
      }
      expect(cells, hasLength(4), reason: 'a friend joining never moves them');
    }
  });

  testWidgets('finding the Shrine of Songs says so and starts the new song', (tester) async {
    final sound = await _open(tester, _save('PLANTER', _shrineCell(ShrineKind.songs)));
    final seen = await _moments(tester);
    expect(seen.where((t) => t.contains('Shrine of Songs') && t.contains('new song')), hasLength(1));
    expect(sound.playing, MusicTrack.songs);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byType(GridRackView))).popUntil((r) => r.isFirst);
    await _moments(tester);
    expect(sound.playing, MusicTrack.village);
  });

  testWidgets('Wind and Plenty work on every visit: a second free Swap, a letter in the bag', (tester) async {
    await _open(tester, _save('CAT', harborCell(0) - 8 * kPlanetBoard, shrines: ['wind', 'plenty']));
    await _moments(tester);
    final game = _game(tester).read(gridGameControllerProvider);
    expect(game.bag, hasLength(1));
    expect(game.rackCells, hasLength(10));
    expect(game.pool, hasLength(49));
    expect(_game(tester).read(gridGameControllerProvider.notifier).addPlentyLetter(), isFalse, reason: 'never piles up');
    expect(find.text('Free x2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The letter is saved with the village: the same one next time.
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('infiniteEstateVillageSave')!) as Map<String, dynamic>;
    expect(saved['bag'], game.bag);
    expect(saved['pool'], hasLength(49));
  });

  testWidgets('a short word in the Woods says why the fog stayed', (tester) async {
    final woods = _shrineCell(ShrineKind.sight) - 5 * kPlanetBoard;
    expect(_map.climbRingAt(woods), Ring.forest);
    // CA stands there; the T is laid as a player would.
    await _open(tester, _save('CA', woods)..['rackCells'] = ['T', ...List<String>.filled(9, 'E')]);
    await _moments(tester);
    _game(tester)
        .read(gridGameControllerProvider.notifier)
        .moveTile(const TileLocation(TileZone.rack, 0), TileLocation(TileZone.board, woods + 2));
    var said = false;
    for (var i = 0; i < 60 && !said; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      said = find.byKey(const ValueKey('landing-hint')).evaluate().isNotEmpty;
    }
    expect(find.text('Words of 4 or more letters clear the fog here.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('landing-hint')), findsOneWidget, reason: 'time to read it');
    await _moments(tester);
    expect(find.byKey(const ValueKey('landing-hint')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a level pays its coins once, with levels won elsewhere caught up', (tester) async {
    // 260 XP is level 3 (100 + 150): the word is worth 14 more.
    await _open(tester, _save('CAT', harborCell(0) - 8 * kPlanetBoard, levelTreats: [2]), xp: 260);
    final seen = await _moments(tester);
    expect(seen.where((t) => t.contains('Level 3!')), hasLength(1));
    expect(_game(tester).read(portfolioProvider).currency, 10);
  });
}
