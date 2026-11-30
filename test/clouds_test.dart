// spec-19 commit 6: the Cloud Cap: shut to a family until everyone who is
// playing is joined, open for good after, and its four buildings.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/letterra/band_info.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/family_planet.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/planet_moments.dart' show kCloudCoins;
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/discovery_journal_view.dart';
import 'package:namer_app/village/structures.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _bw = kPlanetBoard;

/// The square [distance] from the Lantern, straight down towards harbor 0.
int _south(int distance, [int col = 0]) => (kLanternRow + distance) * _bw + kLanternCol + col;

void main() {
  setUpAll(loadAppFonts);

  test('everyone who is playing must be joined, any way round; those away are not waited for', () {
    const family = ['a', 'b', 'c'];
    final ab = Road.made(by: 'a', other: 'b', word: 'AT');
    final bc = Road.made(by: 'c', other: 'b', word: 'ON');
    expect(everyoneJoined(family, const [], family.toSet()), isFalse);
    expect(everyoneJoined(family, [ab], family.toSet()), isFalse);
    expect(everyoneJoined(family, [ab, bc], family.toSet()), isTrue, reason: 'a chain of two roads');
    expect(everyoneJoined(family, [ab], {'a', 'b'}), isTrue, reason: 'c is away');
    // The one in the middle being away doesn't break the chain.
    expect(everyoneJoined(family, [ab, bc], {'a', 'c'}), isTrue);
    // Alone this week: still needs a road.
    expect(everyoneJoined(family, const [], {'a'}), isFalse);
    expect(everyoneJoined(family, [bc], {'a'}), isFalse);
    expect(everyoneJoined(family, [ab], {'a'}), isTrue);
    expect(everyoneJoined(const ['a'], const [], {'a'}), isFalse, reason: 'on your own is the solo rule');
    final now = DateTime.utc(2026, 11, 30, 23);
    expect(daysSince('2026-11-30', now), 0);
    expect(daysSince('2026-11-23', now), 7);
    expect(daysSince(null, now), isNull);
  });

  test('the server opens the clouds when the active ones are joined, and never shuts them', () async {
    final f = await fakeFamily(3);
    final now = DateTime.utc(2026, 11, 30, 12);
    final me = f.members[0];
    SharedPreferences.setMockInitialValues(savedMember(f, me));
    final c = FamilyOnlineController(backend: Future.value(me), prefix: '', clock: () => now);
    addTearDown(c.dispose);
    await settle();
    await me.setSeen(f.id, '2026-11-30');
    await f.members[1].setSeen(f.id, '2026-11-29');
    // The third last played 8 days ago.
    await f.members[2].setSeen(f.id, '2026-11-22');
    await settle();
    expect(me.planetOf(f.id).wallOpen, isFalse);
    expect(cloudsClosedFor(c.state, wallSeen: false), isTrue);

    await f.members[1].createRoad(f.id, Road.made(by: f.uid(1), other: f.uid(0), word: 'FOREST', at: 5));
    await settle();
    final planet = me.planetOf(f.id);
    expect(planet.wallOpen, isTrue);
    expect(planet.openedBy, f.uid(1));
    expect(planet.openedWord, 'FOREST');
    expect(cloudsClosedFor(c.state, wallSeen: false), isFalse);

    // A newcomer doesn't shut them.
    await joined(f, 'Zed');
    await f.members.last.setSeen(f.id, '2026-11-30');
    await settle();
    expect(me.planetOf(f.id).wallOpen, isTrue);
    await expectLater(me.changePlanet(f.id, (p) => const PlanetState()), throwsStateError);
  });

  test('a family member away for 7 days keeps nothing shut', () async {
    final f = await fakeFamily(3);
    final me = f.members[0];
    SharedPreferences.setMockInitialValues(savedMember(f, me));
    await me.createRoad(f.id, Road.made(by: f.uid(0), other: f.uid(1), word: 'AT'));
    final c = FamilyOnlineController(
        backend: Future.value(me), prefix: '', clock: () => DateTime.utc(2026, 11, 30, 12));
    addTearDown(c.dispose);
    await me.setSeen(f.id, '2026-11-30');
    await f.members[1].setPlayedDay(f.id, '2026-11-26');
    await f.members[2].setSeen(f.id, '2026-11-23');
    await settle();
    expect(me.planetOf(f.id).wallOpen, isTrue);
  });

  test('on your own, or alone in a family, the clouds never refuse you', () {
    expect(cloudsClosedFor(const FamilyOnlineState(stage: OnlineStage.signedOut), wallSeen: false), isFalse);
    const alone = FamilyOnlineState(
        stage: OnlineStage.member,
        family: OnlineFamily(id: 'f', name: 'x', code: 'c', members: [
          OnlineMember(uid: 'a', name: 'A', colorIndex: 0, level: WordLevel.sprout, adult: true)
        ]));
    expect(cloudsClosedFor(alone, wallSeen: false), isFalse);
  });

  test('up in the clouds words ask for the Mountains length; specials stay where they were', () {
    final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
    expect(map.climbRingAt(_south(20)), Ring.mountains);
    expect(map.climbRingAt(_south(5)), Ring.mountains);
    expect(map.ringAtIndex(_south(20)), Ring.coast);
    expect(bandMinLength(Band.cloudCap, WordLevel.wordsmith), 7);
    expect(bandMinLength(Band.cloudCap, WordLevel.sprout), 4);
    expect(bandChipText(Band.cloudCap, WordLevel.wordsmith), 'Cloud Cap · 7+ letters');
    expect(bandChipText(Band.cloudCap, WordLevel.wordsmith, clouds: true),
        'Cloud Cap · opens when everyone is joined');
  });

  test('BELL, KITE, BALLOON and WINDMILL build only in the Cloud Cap', () {
    for (final word in ['BELL', 'KITE', 'BALLOON', 'WINDMILL']) {
      WordRun at(int distance) =>
          WordRun(word, [for (var i = 0; i < word.length; i++) _south(distance, i - 3)], true);
      expect(computeStructures([at(24)]).single.def.word, word);
      expect(computeStructures([at(60)]), isEmpty);
    }
  });

  testWidgets('the Journal shows the Cloud Cap once the clouds are open', (tester) async {
    tester.view.physicalSize = const Size(411, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget journal(bool open) => MaterialApp(
        home: Scaffold(
            body: DiscoveryJournalView(rackCells: const [], discoveredWords: const {'BELL'}, cloudsOpen: open)));
    await tester.pumpWidget(journal(false));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('not-reached-cloudCap')), 600);
    expect(find.text('Reach the Cloud Cap to see 4 new buildings'), findsOneWidget);
    await tester.pumpWidget(journal(true));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('clue-KITE')), 600);
    expect(find.text('The clouds are open! Spell these up there.'), findsOneWidget);
    expect(find.text('Bell'), findsOneWidget);
  });

  /// A village just below the clouds, with KITE's letters in the rack.
  Map<String, Object> climber({int slot = 0}) {
    final board = List<String?>.filled(_bw * _bw, null);
    return {
      'reduceMotion': true,
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: board..[_south(34)] = 'K'
          ..[_south(34, 1)] = 'I'
          ..[_south(34, 2)] = 'T',
        rackCells: ['E', ...List<String>.filled(9, 'Z')],
        pool: List<String>.filled(30, 'Z'),
        dealtLetters: const ['K', 'I', 'T', 'E'],
        lastCashedOutScore: 0,
        planetSlot: slot,
        cleared: FogMap.empty().clearAround([_south(34, 2)], radius: 3).toBase64(),
        bandsReached: const {0, 1, 6},
        tidiedLoose: true,
      ).toJson()),
    };
  }

  Future<void> openVillage(WidgetTester tester, Map<String, Object> prefs, {List<Override> more = const []}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) async => w == 'KITE' || w == 'KIT'), ...more],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle();
  }

  Future<void> dropE(WidgetTester tester) async {
    final tile = find.byWidgetPredicate(
        (w) => w is GridTileWidget && w.location.zone == TileZone.rack && w.location.index == 0);
    final target = find.byWidgetPredicate(
        (w) => w is GridTileWidget && w.location.zone == TileZone.board && w.location.index == _south(34, 3));
    final gesture = await tester.startGesture(tester.getCenter(tile));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('on your own, a word reaching the clouds opens them: 50 coins, once', (tester) async {
    await openVillage(tester, climber());
    // KIT already stands in the clouds, so they open straight away.
    expect(find.text('The clouds opened!'), findsOneWidget);
    expect(find.textContaining('Your word KIT reached the clouds'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(container.read(portfolioProvider).currency, kCloudCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    // And KITE builds up there.
    await dropE(tester);
    expect(find.text('You built a Kite!'), findsOneWidget);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect((await VillageSaveController().load())!.wallSeen, isTrue);
    expect(find.text('The clouds opened!'), findsNothing);
  });

  testWidgets('in a family the closed clouds refuse a tile; once open it lands and the moment plays',
      (tester) async {
    late FakeFamily f;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      await f.members[0].claimSlot(f.id);
    });
    // One letter just under the clouds, nothing up in them yet.
    final prefs = climber();
    final saved = VillageSaveData.fromJson(
        jsonDecode(prefs['infiniteEstateVillageSave']! as String) as Map<String, dynamic>);
    final board = List<String?>.filled(_bw * _bw, null)..[_south(38, 3)] = 'Z';
    prefs['infiniteEstateVillageSave'] = jsonEncode(saved.copyWith(boardCells: board).toJson());
    await openVillage(
      tester,
      {...prefs, ...savedMember(f, f.members[0], neighboursSeen: true)},
      more: [familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0])],
    );
    await dropE(tester);
    expect((await VillageSaveController().load())!.boardCells[_south(34, 3)], isNull, reason: 'shut');

    // Nana's phone joins the two of them: the clouds open for everyone.
    await tester.runAsync(() async {
      await f.members[1].setSeen(f.id, _today());
      await f.members[1].createRoad(f.id, Road.made(by: f.uid(1), other: f.uid(0), word: 'FOREST'));
      await settle();
    });
    await tester.pumpAndSettle();
    // The road's moment first, then the clouds'.
    expect(find.text('Your roads meet!'), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(find.text('The clouds opened!'), findsOneWidget);
    expect(find.textContaining("Ryan's word FOREST made the last road."), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(container.read(portfolioProvider).currency, kRoadCoins + kCloudCoins);
    await dropE(tester);
    expect((await VillageSaveController().load())!.boardCells[_south(34, 3)], 'E');
  });
}

String _today() {
  final now = DateTime.now().toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}
