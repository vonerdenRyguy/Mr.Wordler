// spec-19 commit 7: the Great Lantern: panes, light words, lighting one for
// someone away, and 100 coins once.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/letterra/light_words.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/family_planet.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/lantern_screens.dart';
import 'package:namer_app/screens/village_news.dart' show MovieScreen;
import 'package:namer_app/story/story_progress.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _bw = kPlanetBoard;

/// [word] across, ending on harbor [slot]'s pane.
WordRun _onPane(String word, int slot, {int shift = 0}) {
  final pane = paneCell(slot) + shift;
  return WordRun(word, [for (var i = 0; i < word.length; i++) pane - word.length + 1 + i], true);
}

void main() {
  setUpAll(loadAppFonts);

  test('every light word is in the word list; Sprouts and Explorers see short ones', () {
    final words = File('assets/words/words.txt').readAsLinesSync().map((w) => w.trim().toUpperCase()).toSet();
    for (final w in kLightWords) {
      expect(words, contains(w), reason: w);
    }
    expect(isLightWord('GLOW'), isTrue);
    expect(isLightWord('stars'), isTrue);
    expect(isLightWord('BARN'), isFalse);
    for (final level in [WordLevel.sprout, WordLevel.explorer]) {
      expect(lightIdeas(level).every((w) => w.length <= 4), isTrue);
      expect(lightIdeas(level).every(isLightWord), isTrue);
    }
    expect(lightIdeas(WordLevel.wordsmith), contains('CANDLE'));
  });

  test('eight panes, each on the North Peak facing its own harbor', () {
    final cells = {for (var s = 0; s < kHarborSlots; s++) paneCell(s)};
    expect(cells, hasLength(kHarborSlots));
    for (final c in cells) {
      expect(bandAt(c ~/ _bw, c % _bw), Band.northPeak);
    }
    expect(paneCell(0) ~/ _bw, kLanternRow + kPaneDistance);
  });

  test('only a light word touching your pane lights it', () {
    expect(touchesPane(_onPane('GLOW', 0), 0), isTrue);
    expect(touchesPane(_onPane('GLOW', 0, shift: 1), 0), isTrue, reason: 'beside it');
    expect(touchesPane(_onPane('GLOW', 0, shift: -2 * _bw), 0), isFalse);
    const slots = {'me': 0, 'sam': 1, 'nana': 7};
    List<String> lit(List<WordRun> runs, {Set<String> away = const {}, Set<String> dark = const {'me', 'sam', 'nana'}}) =>
        [for (final p in panesToLight(runs, me: 'me', slots: slots, dark: dark, away: away)) '${p.owner}:${p.run.word}'];
    expect(lit([_onPane('GLOW', 0)]), ['me:GLOW']);
    expect(lit([_onPane('BARN', 0)]), isEmpty, reason: 'not about light');
    expect(lit([_onPane('GLOW', 1)]), isEmpty, reason: "Sam is playing: that pane is Sam's to light");
    expect(lit([_onPane('GLOW', 1)], away: {'sam'}), ['sam:GLOW']);
    // Mine first, and one word lights one pane only.
    expect(lit([_onPane('GLOW', 0), _onPane('SUN', 1)], away: {'sam'}), ['me:GLOW', 'sam:SUN']);
    expect(
        panesToLight([_onPane('GLOW', 1)],
            me: 'me', slots: slots, dark: {'sam'}, away: {'sam'}, used: {runKey(_onPane('GLOW', 1))}),
        isEmpty);
  });

  test('light for someone only after 3 days away', () {
    final now = DateTime.utc(2026, 11, 30, 12);
    expect(awayEnoughToLightFor('2026-11-30', null, now), isFalse);
    expect(awayEnoughToLightFor('2026-11-28', null, now), isFalse);
    expect(awayEnoughToLightFor('2026-11-27', null, now), isTrue);
    expect(awayEnoughToLightFor('2026-11-20', '2026-11-29', now), isFalse);
    expect(awayEnoughToLightFor(null, null, now), isTrue);
  });

  test('the Lantern shines when every pane glows, for the server too', () async {
    final f = await fakeFamily(3);
    for (final m in f.members) {
      await m.claimSlot(f.id);
    }
    final now = DateTime.utc(2026, 11, 30, 12);
    final me = f.members[0];
    await me.changePlanet(f.id, (p) => p.opened(at: 1));
    await f.members[1].setSeen(f.id, '2026-11-30');
    await f.members[2].setSeen(f.id, '2026-11-25');
    SharedPreferences.setMockInitialValues(savedMember(f, me));
    final c = FamilyOnlineController(backend: Future.value(me), prefix: '', clock: () => now);
    addTearDown(c.dispose);
    await settle();
    // Harbors 0, 1 and 7. Sam (1) is playing; Ada... the third is away 5 days.
    var lit = await c.lightPanes([_onPane('GLOW', 1)]);
    expect(lit, isEmpty);
    lit = await c.lightPanes([_onPane('GLOW', 0), _onPane('LAMP', 7)]);
    expect(lit.map((p) => (p.owner, p.word)), [(f.uid(0), 'GLOW'), (f.uid(2), 'LAMP')]);
    expect(me.planetOf(f.id).lanternLit, isFalse);
    expect(c.state.lanternShinesForMe, isFalse);
    // Sam lights his own.
    await f.members[1].changePlanet(
        f.id,
        (p) => lightPane(p,
            owner: f.uid(1), by: f.uid(1), run: _onPane('SUN', 1), members: [for (var i = 0; i < 3; i++) f.uid(i)], at: 2));
    await settle();
    expect(me.planetOf(f.id).lanternLit, isTrue);
    expect(c.state.lanternShinesForMe, isTrue);
    // The rules: nobody lights as someone else, and a lit pane stays lit.
    await expectLater(me.changePlanet(f.id, (p) => p.copyWith(panes: {})), throwsStateError);

    // A newcomer's pane is dark, the Lantern still shines, and they can light it.
    await joined(f, 'Zed');
    await f.members.last.claimSlot(f.id);
    await settle();
    expect(me.planetOf(f.id).lanternLit, isTrue);
    expect(me.planetOf(f.id).panes.containsKey(f.uid(3)), isFalse);
  });

  Map<String, Object> village(WordRun run, {List<String>? rack, bool seen = false}) {
    final board = List<String?>.filled(_bw * _bw, null);
    // All but the last letter, which waits in the rack.
    for (var i = 0; i < run.word.length - 1; i++) {
      board[run.positions[i]] = run.word[i];
    }
    return {
      'reduceMotion': true,
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: board,
        rackCells: [run.word[run.word.length - 1], ...List<String>.filled(9, 'Z')],
        pool: List<String>.filled(30, 'Z'),
        dealtLetters: run.word.split(''),
        lastCashedOutScore: 0,
        planetSlot: 0,
        cleared: FogMap.empty().clearAround(run.positions, radius: 3).toBase64(),
        bandsReached: const {0, 1, 6, 7},
        wallSeen: true,
        lanternSeen: seen,
        tidiedLoose: true,
      ).toJson()),
    };
  }

  Future<void> openVillage(WidgetTester tester, Map<String, Object> prefs, {List<Override> more = const []}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) async => w == 'GLOW'), ...more],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await tester.pumpAndSettle();
  }

  Future<void> drop(WidgetTester tester, int cell) async {
    final tile = find.byWidgetPredicate(
        (w) => w is GridTileWidget && w.location.zone == TileZone.rack && w.location.index == 0);
    final target = find.byWidgetPredicate(
        (w) => w is GridTileWidget && w.location.zone == TileZone.board && w.location.index == cell);
    final gesture = await tester.startGesture(tester.getCenter(tile));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  // The movie's pictures load in real time; without them it opens anyway.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(seconds: 2));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('chapter movies: one you missed as you come in, and the end before the Lantern', (tester) async {
    final glow = _onPane('GLOW', 0);
    await openVillage(tester, {...village(glow), 'chapterMovies': '{"seen":[1,6,7],"day":"2027-01-01"}'},
        more: [chapterMoviesOnProvider.overrideWithValue(true)]);
    await wait(tester);
    expect(find.text('Chapter 1: Sunny Shore'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('news-close')));
    await wait(tester);
    // Nothing more for today, until the Lantern.
    expect(find.byType(MovieScreen), findsNothing);
    await drop(tester, glow.positions.last);
    await wait(tester);
    expect(find.text('The end'), findsOneWidget);
    expect(find.text('The Lantern shines!'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('news-close')));
    await wait(tester);
    expect(find.text('The Lantern shines!'), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('chapterMovies'), contains('[0,1,6,7,8]'));
  });

  testWidgets('on your own: the pane opens the Lantern; GLOW on it gives 100 coins and the badge', (tester) async {
    final glow = _onPane('GLOW', 0);
    await openVillage(tester, village(glow));
    expect(find.bySemanticsLabel('Your Lantern pane, dark'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Your Lantern pane, dark'));
    await tester.pumpAndSettle();
    expect(find.byType(LanternScreen), findsOneWidget);
    expect(find.text('Panes lit: 0 of 1'), findsOneWidget);
    expect(find.textContaining('Light words: SUN, GLOW'), findsOneWidget);
    await tester.tap(find.text('Go to my pane'));
    await tester.pumpAndSettle();
    expect(find.byType(LanternScreen), findsNothing);

    // The last letter goes right onto the pane.
    await drop(tester, glow.positions.last);
    expect(find.text('The Lantern shines!'), findsOneWidget);
    expect(find.textContaining('GLOW lit your pane.'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(container.read(portfolioProvider).currency, kLanternCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect((await VillageSaveController().load())!.lanternSeen, isTrue);
    // Leaving: the badge is on Me.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Me');
    expect(find.byKey(const ValueKey('lantern-badge')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in a family: your pane, then the one for someone away, then everyone is paid once', (tester) async {
    late FakeFamily f;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      for (final m in f.members) {
        await m.claimSlot(f.id);
      }
      await f.members[0].changePlanet(f.id, (p) => p.opened(at: 1));
      // Nana hasn't been seen for a long while.
      await f.members[1].setSeen(f.id, '2026-01-01');
    });
    final glow = _onPane('GLOW', 0);
    await openVillage(
      tester,
      {...village(glow), ...savedMember(f, f.members[0], neighboursSeen: true)},
      more: [familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0])],
    );
    await drop(tester, glow.positions.last);
    expect(find.text('GLOW lit your pane!'), findsOneWidget);
    expect(find.text('Panes lit: 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // Ryan's pane lights too: the Lantern shines, and Home pays and says so.
    await tester.runAsync(() async {
      await f.members[1].changePlanet(
          f.id,
          (p) => lightPane(p,
              owner: f.uid(1), by: f.uid(1), run: _onPane('SUN', 1), members: [f.uid(0), f.uid(1)], at: 2));
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.text('The Lantern shines!'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(container.read(portfolioProvider).currency, kLanternCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(await container.read(familyPlanetProvider).claimLantern(), isFalse);
    expect(container.read(portfolioProvider).currency, kLanternCoins);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
  });
}
