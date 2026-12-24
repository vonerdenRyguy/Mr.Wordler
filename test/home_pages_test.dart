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
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/screens/home_tips.dart';
import 'package:namer_app/settings/settings_controller.dart';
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

  const playTip = 'Visit your village and spell HUT or BOAT on the Sunny Shore to raise your first building.';

  testWidgets('the first time, a welcome walks through the game; Skip hides it for good', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.text('Welcome to Mr. Wordler!'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Mr. Wordler!'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.homeIntroSeenKey), isTrue);
  });

  testWidgets('the welcome ends on how to swipe around; Got it hides it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    for (final title in ['Make words', 'Building words', 'Buildings have jobs', 'Villagers', 'Explore', 'Come back every day', 'Swipe to look around']) {
      await tester.tap(find.text('Next').evaluate().isNotEmpty ? find.text('Next') : find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Skip'), findsNothing);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Swipe to look around'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.homeIntroSeenKey), isTrue);

    // A new player picks a word level straight after the story.
    expect(find.text('Pick your word level'), findsOneWidget);
    await tester.tap(find.text('Sprout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use Sprout'));
    await tester.pumpAndSettle();
    expect(find.text('Pick your word level'), findsNothing);
    expect(prefs.getString(SettingsController.wordLevelKey), 'sprout');
  });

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
    expect(find.text('Journey'), findsOneWidget);
    expect(find.text('Shop'), findsNothing);
  });

  testWidgets('Me: Change name renames the player everywhere', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    expect(find.text('Me'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('me-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('me-name-field')), 'Ryan');
    await tester.tap(find.byKey(const ValueKey('me-name-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ryan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Play has no goal banner or Today strip (they moved to Me)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await pumpHome(tester);
    expect(find.byKey(const ValueKey('home-journey-banner')), findsNothing);
    expect(find.byKey(const ValueKey('home-today')), findsNothing);
    expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);
  });

  testWidgets('Me > Villagers goes straight to the Villager Album, not into the village', (tester) async {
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
    await tester.tap(find.text('Villagers'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('album-green')), findsOneWidget);
    expect(find.text('Pip'), findsWidgets);
    expect(find.byKey(const ValueKey('album-v0')), findsOneWidget);
  });

  testWidgets('swiping moves between Me, Play and Family; the tabs follow', (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    await pumpHome(tester);
    expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);

    // Swipe right: Me.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Journey'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-my-village')), findsNothing);

    // Swipe left twice: Play, then Family.
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Play with your family'), findsOneWidget);
    expect(tester.getSemantics(find.text('Family').last).hasFlag(SemanticsFlag.isSelected), isTrue);
  });

  testWidgets("Mr. W's tip shows on Play; the X hides it for today", (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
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
    expect(find.text("TODAY'S FAMILY WORD"), findsOneWidget);
    expect(find.byType(TipBar), findsNothing);
    for (final old in ['The family', 'Pass the phone', 'FROM YOUR FAMILY']) {
      expect(find.text(old), findsNothing, reason: old);
    }
  });

  testWidgets('a tip hidden yesterday comes back; Show tips off hides them all', (tester) async {
    SharedPreferences.setMockInitialValues({
      SettingsController.homeIntroSeenKey: true,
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
    expect(find.byKey(const ValueKey('daily-card')), findsOneWidget);
    // The same red "!" as the Me tab sits on the Daily puzzle.
    expect(find.descendant(of: find.byKey(const ValueKey('daily-card')), matching: find.byKey(const ValueKey('daily-alert'))),
        findsOneWidget);
    expect(find.byType(TipBar), findsNothing);
    for (final label in ['Journey', 'Villagers']) {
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
    for (final label in ['My village']) {
      expect(const Rect.fromLTWH(0, 0, 390, 844).contains(tester.getRect(find.text(label)).bottomRight), isTrue,
          reason: label);
    }
  });

  testWidgets('Me (spec-12b): one hero, one strip, a row of round buttons that open their pages', (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, 'wordLevel': 'sprout'});
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    await tester.pumpAndSettle();
    expect(find.text('Word of the day'), findsOneWidget);
    expect(find.text('WORD OF THE DAY'), findsNothing);
    await tester.tap(find.text('Journey'));
    await tester.pumpAndSettle();
    expect(find.text('The Journey'), findsOneWidget);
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

    testWidgets('before the Daily is played, the Me tab wears a red ! and its card opens it', (tester) async {
      SharedPreferences.setMockInitialValues(prefs());
      await pumpHome(tester);
      expect(find.text('!'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);
      expect(find.text('My village'), findsOneWidget);
      expect(find.text('PLAY'), findsNothing);
      expect(find.text('Daily puzzle'), findsNothing); // Play is the planet's
      fitsBetweenBars(tester, ['My village']);
      await goToHomePage(tester, 'Me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      expect(find.text('16 letters, 3 minutes'), findsOneWidget); // the Daily's start page
    });

    testWidgets('tapping your village on the globe goes in', (tester) async {
      SharedPreferences.setMockInitialValues(prefs(played: true));
      await pumpHome(tester);
      expect(find.text('!'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home-my-village')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 20));
      expect(find.text('Swap'), findsOneWidget); // the village
    });

    testWidgets('Time Attack is gone from Home; a played Daily is one quiet line on Me', (tester) async {
      SharedPreferences.setMockInitialValues(prefs(played: true));
      await pumpHome(tester);
      expect(find.text('Time Attack'), findsNothing);
      await goToHomePage(tester, 'Me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      expect(find.text("You've already played today!"), findsOneWidget);
    });

    testWidgets('fits the Samsung at text 1.15, tip showing', (tester) async {
      SharedPreferences.setMockInitialValues(prefs());
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHome(tester, size: const Size(411, 891));
      expect(tester.takeException(), isNull);
      expect(find.text(playTip), findsOneWidget);
      fitsBetweenBars(tester, ['My village']);
      expect(tester.getRect(find.text('My village')).bottom,
          lessThan(tester.getRect(find.byType(TipBar)).top));
    });
  });

  group('homeTipFor', () {
    TipFacts facts({
      bool played = false,
      int? buildings = 1,
      int waiting = 0,
      bool claimed = true,
    }) =>
        TipFacts(
          playedToday: played,
          buildings: buildings,
          waitingFromFamily: waiting,
          wordOfDayClaimed: claimed,
        );

    test('Play: family first, then a first building; never the Daily', () {
      expect(homeTipFor(HomePage.play, facts(waiting: 2))!.id, 'family-waiting');
      expect(homeTipFor(HomePage.play, facts()), isNull);
      expect(homeTipFor(HomePage.play, facts(played: true, buildings: 0))!.id, 'first-building');
      expect(homeTipFor(HomePage.play, facts(played: true)), isNull);
      // Still loading the village: say nothing yet.
      expect(homeTipFor(HomePage.play, facts(played: true, buildings: null)), isNull);
    });

    test('Family: no tip, whatever is going on (spec-24)', () {
      expect(homeTipFor(HomePage.family, facts()), isNull);
      expect(homeTipFor(HomePage.family, facts(waiting: 3)), isNull);
      expect(homeTipFor(HomePage.family, facts(played: true, claimed: false)), isNull);
    });

    test('Me: after the Daily, the word of the day until it is claimed', () {
      expect(homeTipFor(HomePage.me, facts(claimed: false)), isNull);
      expect(homeTipFor(HomePage.me, facts(played: true, claimed: false))!.id, 'word-of-day');
      expect(homeTipFor(HomePage.me, facts()), isNull);
    });
  });
}
