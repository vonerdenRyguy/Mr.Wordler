import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/village/village_save.dart';
// spec-11: Home is three pages you swipe between (Me | Play | Family), with
// a first-time intro card and Mr. W's tips.

import 'dart:convert';
import 'dart:io';

import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/daily/today_list.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/home_tips.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart';
import 'package:namer_app/screens/me_map.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/tour/home_tour.dart';
import 'package:namer_app/ui/home_nav.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());

  Future<void> pumpHome(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordsOfTheDayProvider.overrideWith((ref) async => words)],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
  }

  // Both of today's things done, so Play has room for a tip.
  final todayDone = {
    'wordLevel': 'wordsmith',
    'dailyChallengeData': jsonEncode({'lastPlayedDateKey': dailyDateKey(DateTime.now()), 'streak': 1}),
    'todayListData': jsonEncode(TodayData(
      day: dailyDateKey(DateTime.now()),
      words: const ['CAT', 'DOG', 'HEN'],
      earned: true,
      daysDone: 1,
    ).toJson()),
  };
  const playTip = 'Visit your village and spell HUT or BOAT on the Sunny Shore to raise your first building.';

  testWidgets('the first time, a tour points at the real things; Skip hides it for good', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.text('Welcome to Letterra!'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeTour), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.homeIntroSeenKey), isTrue);
  });

  for (final (size, text) in [(const Size(390, 844), 1.0), (const Size(360, 640), 1.7)]) {
    testWidgets('the tour goes through every page, then the level, who you are, and the village ($size)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHome(tester, size: size);
      for (final title in [
        'Your village', 'Today', 'Your planet', 'Coins', 'This is you', 'Your climb', 'Family', "That's everything!" //
      ]) {
        await tester.tap(find.byKey(const ValueKey('tour-next')));
        await tester.pumpAndSettle();
        expect(find.text(title), findsWidgets);
        expect(tester.takeException(), isNull);
        // The card keeps off what it talks about, and stays on the screen.
        final card = tester.getRect(find.byKey(const ValueKey('tour-next')));
        expect((Offset.zero & size).contains(card.center), isTrue);
      }
      expect(find.text('Skip'), findsNothing);
      await tester.tap(find.text("Let's build!"));
      await tester.pumpAndSettle();

      expect(find.text('Pick your word level'), findsOneWidget);
      await tester.ensureVisible(find.text('Sprout'));
      await tester.tap(find.text('Sprout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use Sprout'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SettingsController.wordLevelKey), 'sprout');

      expect(find.text('Who are you?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('person-kind-girl')));
      await tester.pumpAndSettle();
      await tester.tap(find.text("That's me!"));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('me-name-field')), 'Ada');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final me = (jsonDecode(prefs.getString(PlayersController.prefsKey)!) as Map)['players'][0] as Map;
      expect(me['name'], 'Ada');
      expect(me['look'], endsWith(',g,0'));
      expect(find.byType(InfiniteEstateScreen), findsOneWidget);
    });
  }

  testWidgets('tapping the coins opens the Shop, and Me no longer has a Shop button', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await pumpHome(tester);
    await tester.tap(find.byKey(const ValueKey('home-coins')));
    await tester.pumpAndSettle();
    expect(find.text("Mr. W's Shop"), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Me');
    expect(find.byType(MeMap), findsOneWidget);
    expect(find.text('Shop'), findsNothing);
  });

  testWidgets('Me: Change name renames the player everywhere', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    expect(find.text('Me'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('me-look')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('person-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('me-name-field')), 'Ryan');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('me-name-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('person-done')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('You, Ryan. Change how you look'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Play has no goal banner or Today strip (they moved to Me)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await pumpHome(tester);
    expect(find.byKey(const ValueKey('home-journey-banner')), findsNothing);
    expect(find.byKey(const ValueKey('home-today')), findsNothing);
    expect(find.byKey(const ValueKey('home-build')), findsOneWidget);
  });

  testWidgets('Me > Villagers goes straight to the shelves, not into the village', (tester) async {
    final save = VillageSaveData(
      boardCells: List<String?>.filled(250000, null),
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      planetSlot: 0,
      villagers: const VillagerBook([Villager(id: 'v0', name: 'Pip', cell: 1000, hearts: 2)]),
    );
    SharedPreferences.setMockInitialValues({
      SettingsController.homeIntroSeenKey: true,
      'infiniteEstateVillageSave': jsonEncode(save.toJson()),
    });
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('me-villagers')));
    await tester.pumpAndSettle();
    expect(find.text('Your villagers'), findsOneWidget);
    expect(find.text('Pip'), findsWidgets);
    expect(find.byKey(const ValueKey('album-v0')), findsOneWidget);
  });

  testWidgets('swiping moves between Me, Play and Family; the tabs follow', (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    await pumpHome(tester);
    expect(find.byKey(const ValueKey('home-build')), findsOneWidget);

    // Swipe right: Me.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(MeMap), findsOneWidget);
    expect(find.byKey(const ValueKey('home-build')), findsNothing);

    // The islands turn with the arrows; a swipe over them goes back to Play.
    await tester.tap(find.byKey(const ValueKey('map-on')));
    await tester.pumpAndSettle();
    expect(find.text('Meadow'), findsOneWidget);
    await tester.flingFrom(tester.getCenter(find.byType(MeMap)), const Offset(-250, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-build')), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Play with your family'), findsOneWidget);
    expect(tester.getSemantics(find.text('Family').last).hasFlag(SemanticsFlag.isSelected), isTrue);
  });

  testWidgets("Mr. W's tip shows on Play; the X hides it for today", (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, ...todayDone});
    await pumpHome(tester);
    expect(find.text(playTip), findsOneWidget);

    await tester.tap(find.byTooltip('Hide tip'));
    await tester.pumpAndSettle();
    expect(find.text(playTip), findsNothing);
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString(HiddenTipsController.prefsKey)!);
    expect(saved['day'], dailyDateKey(DateTime.now()));
    expect(saved['ids'], ['first-building']);
  });

  testWidgets('a family on one phone: no tip and no squares on the Family tab', (tester) async {
    SharedPreferences.setMockInitialValues({
      SettingsController.homeIntroSeenKey: true,
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Nana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 3},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
    });
    await pumpHome(tester);
    await tester.tap(find.text('Nana'));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('family-next')), findsOneWidget);
    expect(find.text('Pass phone'), findsOneWidget);
    expect(find.byType(TipBar), findsNothing);
    for (final old in ['The family', 'Pass the phone', 'FROM YOUR FAMILY']) {
      expect(find.text(old), findsNothing, reason: old);
    }
  });

  testWidgets('a tip hidden yesterday comes back; Show tips off hides them all', (tester) async {
    SharedPreferences.setMockInitialValues({
      SettingsController.homeIntroSeenKey: true,
      ...todayDone,
      HiddenTipsController.prefsKey: jsonEncode({
        'day': dailyDateKey(DateTime.now().subtract(const Duration(days: 1))),
        'ids': ['first-building'],
      }),
    });
    await pumpHome(tester);
    expect(find.text(playTip), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.text(playTip)));
    await container.read(settingsProvider.notifier).setShowTips(false);
    await tester.pumpAndSettle();
    expect(find.text(playTip), findsNothing);
    expect(find.byTooltip('Hide tip'), findsNothing);
  });

  testWidgets("on the Samsung (text 1.15, with the Daily not played) Me still fits one screen", (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const size = Size(411, 891);
    await pumpHome(tester, size: size);
    await goToHomePage(tester, 'Me');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Today's things are on Play.
    expect(find.text('Daily puzzle'), findsNothing);
    expect(find.text('Word of the day'), findsNothing);
    // Put away for now (2026-12-24).
    expect(find.text('Word to learn'), findsNothing);
    expect(find.byType(TipBar), findsNothing);
    for (final label in ['Your first building', 'Villagers']) {
      final box = tester.getRect(find.text(label));
      expect(box.bottom, lessThan(tester.getRect(find.byType(HomeTabBar)).top), reason: label);
    }
  });

  testWidgets('at Extra large text every page still works without overflow', (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, 'textSizeStep': 2});
    await pumpHome(tester);
    expect(tester.takeException(), isNull);
    for (final tab in ['Me', 'Family', 'Play']) {
      await goToHomePage(tester, tab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    // Play's button is on screen.
    for (final label in ['Build']) {
      expect(const Rect.fromLTWH(0, 0, 390, 844).contains(tester.getRect(find.text(label)).bottomRight), isTrue,
          reason: label);
    }
  });

  testWidgets("Me: Build goes to the village, and so does the island's own card", (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, 'wordLevel': 'sprout'});
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('map-build')));
    await tester.pumpAndSettle();
    expect(find.byType(InfiniteEstateScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('island-sunnyShore'))) + const Offset(-40, -30));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stop-sunnyShore')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('build-HUT')));
    await tester.pumpAndSettle();
    expect(find.byType(InfiniteEstateScreen), findsOneWidget);
  });

  group('Play page (spec-12)', () {
    Map<String, Object> prefs({bool played = false}) => {
          SettingsController.homeIntroSeenKey: true,
          'wordLevel': 'wordsmith',
          if (played) 'dailyChallengeData': jsonEncode({'lastPlayedDateKey': dailyDateKey(DateTime.now()), 'streak': 1}),
        };

    // Everything on Play sits above the tab bar and below the top bar.
    void fitsBetweenBars(WidgetTester tester, List<String> labels) {
      final tabsTop = tester.getRect(find.byType(HomeTabBar)).top;
      for (final label in labels) {
        final box = tester.getRect(find.text(label));
        expect(box.bottom, lessThanOrEqualTo(tabsTop), reason: label);
        expect(box.top, greaterThan(40), reason: label);
      }
    }

    testWidgets("today's two things are on the screen, and Play opens the Daily", (tester) async {
      SharedPreferences.setMockInitialValues(prefs());
      await pumpHome(tester);
      expect(find.text('!'), findsNothing);
      expect(find.text('Do both for a present'), findsOneWidget);
      expect(find.text('Daily puzzle'), findsOneWidget);
      expect(find.text('3 new words'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-build')), findsOneWidget);
      expect(find.text('Build'), findsOneWidget);
      expect(find.text('PLAY'), findsNothing);
      fitsBetweenBars(tester, ['Do both for a present', 'Daily puzzle', 'Build']);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('play-daily')), matching: find.text('Play')));
      await tester.pumpAndSettle();
      expect(find.text('16 letters, 3 minutes'), findsOneWidget); // the Daily's start page
    });

    testWidgets('tapping your village on the globe goes in', (tester) async {
      SharedPreferences.setMockInitialValues(prefs(played: true));
      await pumpHome(tester);
      expect(find.text('!'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home-build')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 20));
      expect(find.text('Swap'), findsOneWidget); // the village
    });

    testWidgets('Time Attack is gone from Home; a played Daily is ticked in the list', (tester) async {
      SharedPreferences.setMockInitialValues(prefs(played: true));
      await pumpHome(tester);
      expect(find.text('Time Attack'), findsNothing);
      // Done: a tick, and no button to press.
      final daily = find.byKey(const ValueKey('play-daily'));
      expect(find.descendant(of: daily, matching: find.text('Done!')), findsOneWidget);
      expect(find.descendant(of: daily, matching: find.text('Play')), findsNothing);
      await openDailyFromToday(tester);
      await tester.pumpAndSettle();
      expect(find.text("You've already played today!"), findsOneWidget);
    });

    testWidgets('fits the Samsung at text 1.15, tip showing', (tester) async {
      SharedPreferences.setMockInitialValues({...prefs(), ...todayDone});
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHome(tester, size: const Size(411, 891));
      expect(tester.takeException(), isNull);
      expect(find.text(playTip), findsOneWidget);
      fitsBetweenBars(tester, ['Build']);
      expect(tester.getRect(find.text('Build')).bottom,
          lessThan(tester.getRect(find.byType(TipBar)).top));
    });
  });

  group('homeTipFor', () {
    TipFacts facts({
      int? buildings = 1,
      int waiting = 0,
    }) =>
        TipFacts(
          buildings: buildings,
          waitingFromFamily: waiting,
        );

    test('Play: family first, then a first building; never the Daily', () {
      expect(homeTipFor(HomePage.play, facts(waiting: 2))!.id, 'family-waiting');
      expect(homeTipFor(HomePage.play, facts()), isNull);
      expect(homeTipFor(HomePage.play, facts(buildings: 0))!.id, 'first-building');
      // Today's things come before any tip.
      expect(homeTipFor(HomePage.play, const TipFacts(buildings: 0, waitingFromFamily: 2, todayDone: false)), isNull);
      // Still loading the village: say nothing yet.
      expect(homeTipFor(HomePage.play, facts(buildings: null)), isNull);
    });

    test('Family: no tip, whatever is going on (spec-24)', () {
      expect(homeTipFor(HomePage.family, facts()), isNull);
      expect(homeTipFor(HomePage.family, facts(waiting: 3)), isNull);
    });

    test('Me: no tip', () {
      expect(homeTipFor(HomePage.me, facts()), isNull);
    });
  });
}
