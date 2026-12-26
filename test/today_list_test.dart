// The slim Today bar on Play, its list and the present (2026-12-24).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/daily/today_list.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/today_view.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  final day = DateTime(2026, 12, 24, 10);
  final next = DateTime(2026, 12, 25, 0, 5);
  final key = dailyDateKey(day);

  group('the list', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('counts each new word once a day, up to three', () async {
      final c = TodayListController();
      expect(await c.addWords(['CAT'], day), 1);
      expect(await c.addWords(['cat'], day), isNull);
      expect(await c.addWords(['DOG', 'HEN', 'OWL'], day), 3);
      expect(await c.addWords(['FOX'], day), isNull);
    });

    test('both things put out one present, saved, and count the day once', () async {
      final c = TodayListController();
      await c.addWords(['CAT', 'DOG', 'HEN'], day);
      await c.settle(null);
      expect(c.state.waiting, isFalse); // no Daily yet
      await c.settle(key);
      await c.settle(key);
      expect(c.state.waiting, isTrue);
      expect(c.state.daysDone, 1);

      final again = TodayListController();
      await again.loaded;
      expect(again.state.waiting, isTrue);
      expect(await again.openPresent(), isTrue);
      expect(await again.openPresent(), isFalse);
      await again.settle(key);
      expect(again.state.waiting, isFalse);
    });

    test('two words are not enough, and a new day starts empty', () async {
      final c = TodayListController();
      await c.addWords(['CAT', 'DOG'], day);
      await c.settle(key);
      expect(c.state.earned, isFalse);
      expect(await c.addWords(['HEN'], next), 1);
      expect(c.state.words, ['HEN']);
    });

    test('a day finished just before midnight still gives its present, and it waits', () async {
      final c = TodayListController();
      await c.addWords(['CAT', 'DOG', 'HEN'], day);
      await c.settle(key); // seen again only the next morning
      expect(await c.addWords(['OWL'], next), 1);
      expect(c.state.waiting, isTrue);
      expect(c.state.daysDone, 1);
    });

    test('the extra game pays once a day', () async {
      final c = TodayListController();
      expect(await c.claimExtra(day), isTrue);
      expect(await c.claimExtra(day), isFalse);
      expect(await c.claimExtra(next), isTrue);
    });

    test('unreadable data starts empty', () async {
      SharedPreferences.setMockInitialValues({'todayListData': 'nonsense'});
      final c = TodayListController();
      await c.loaded;
      expect(c.state.words, isEmpty);
    });

    test('the extra game changes every day and comes round again', () {
      final two = [for (var i = 0; i < 2; i++) todayGame(DateTime(2026, 12, 24 + i))];
      expect(two.toSet(), {FairGame.tug, FairGame.slide});
      expect(todayGame(DateTime(2026, 12, 26)), two.first);
      expect(todayGame(DateTime(2026, 12, 24, 23, 59)), two.first);
      // Waiting for someone else's step: the Tug instead, never nothing.
      for (var i = 0; i < 2; i++) {
        expect(todayGame(DateTime(2026, 12, 24 + i), slideReady: false), FairGame.tug);
      }
    });
  });

  test('what the bar says', () {
    String text({bool daily = false, int words = 0, bool present = false, bool extra = false}) => TodayFacts(
            dailyDone: daily, words: words, present: present, extraDone: extra, game: FairGame.tug)
        .barText;
    expect(text(), 'Next: Daily puzzle');
    expect(text(words: 3), 'Next: Daily puzzle');
    expect(text(daily: true), 'Next: 3 new village words');
    expect(text(daily: true, words: 2), 'Next: 1 new village word');
    expect(text(daily: true, words: 4), 'All done! Extra: Tug of Words');
    expect(text(daily: true, words: 3, extra: true), 'All done for today!');
    expect(text(present: true), 'Your present is here!');
  });

  group('on Home', () {
    final now = DateTime.now();
    final today = dailyDateKey(now);
    final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());

    Future<ProviderContainer> pumpHome(WidgetTester tester, Map<String, Object> prefs,
        {Size size = const Size(411, 891), double text = 1.15}) async {
      SharedPreferences.setMockInitialValues(
          {SettingsController.homeIntroSeenKey: true, 'wordLevel': 'wordsmith', ...prefs});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ProviderScope(
        overrides: [wordsOfTheDayProvider.overrideWith((ref) async => words)],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byKey(const ValueKey('today-bar'))));
    }

    final played = {
      'dailyChallengeData': jsonEncode({'lastPlayedDateKey': today, 'streak': 1}),
    };
    String list(List<String> w) => jsonEncode(TodayData(day: today, words: w).toJson());

    testWidgets('the list: Daily, village, bonus word and the extra game', (tester) async {
      await pumpHome(tester, {'todayListData': list(['CAT'])});
      await openToday(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Do both for a present.'), findsOneWidget);
      expect(find.text('1 of 3 new words'), findsOneWidget);
      expect(find.text(todayGame(now).title), findsOneWidget);
      expect(find.byKey(const ValueKey('today-bonus')), findsOneWidget);
      // Build goes to the village.
      await tester.tap(find.text('Build'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 20));
      expect(find.text('Swap'), findsOneWidget);
    });

    testWidgets('both done: the present opens once, with its coins', (tester) async {
      final c = await pumpHome(tester, {...played, 'todayListData': list(['CAT', 'DOG', 'HEN'])});
      expect(find.text('Today is done!'), findsOneWidget);
      expect(c.read(portfolioProvider).currency, kTodayCoins); // paid before it opens
      await tester.tap(find.text('Open it'));
      await tester.pumpAndSettle();
      expect(find.text('Today is done!'), findsNothing);
      expect(find.text('All done! Extra: ${todayGame(now).title}'), findsOneWidget);
      expect(c.read(portfolioProvider).currency, kTodayCoins);
      expect(c.read(todayListProvider).daysDone, 1);
    });

    testWidgets('the extra game played: its coins once, and a quiet bar', (tester) async {
      final c = await pumpHome(tester, {
        ...played,
        'todayListData':
            jsonEncode(TodayData(day: today, words: const ['CAT', 'DOG', 'HEN'], earned: true, daysDone: 1).toJson()),
        'fairHomesData': jsonEncode({'played': {todayGame(now).name: today}, 'paid': <String, String>{}}),
      });
      expect(find.text('Extra prize!'), findsOneWidget);
      await tester.tap(find.text('Collect'));
      await tester.pumpAndSettle();
      expect(c.read(portfolioProvider).currency, kTodayExtraCoins);
      expect(find.text('All done for today!'), findsOneWidget);
    });

    testWidgets('the extra game opens from the list', (tester) async {
      await pumpHome(tester, played);
      await openToday(tester);
      await tester.tap(find.byKey(const ValueKey('today-extra')));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('today-bar')), findsNothing); // away from Home
    });

    for (final (size, text) in [(const Size(360, 640), 1.0), (const Size(360, 640), 1.7), (const Size(411, 891), 2.0)]) {
      testWidgets('fits at ${size.width}x${size.height}, text $text', (tester) async {
        await pumpHome(tester, {'todayListData': list(['CAT'])}, size: size, text: text);
        expect(tester.takeException(), isNull);
        final bar = tester.getRect(find.byKey(const ValueKey('today-bar')));
        expect(bar.bottom, lessThan(tester.getRect(find.byKey(const ValueKey('home-my-village'))).top + 1));
        expect(bar.top, greaterThan(60));
        await openToday(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
