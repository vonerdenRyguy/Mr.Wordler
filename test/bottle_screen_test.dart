// spec-26: Bottle Words on its own: the card, the guess page, the opened page.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/bottle_save.dart';
import 'package:namer_app/fair/bottle_screen.dart';
import 'package:namer_app/fair/bottle_words.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

final _list = BottleWords(
  answers: {
    5: [const BottleEntry('SHORE', 'The land along the edge of the sea.')],
    4: [const BottleEntry('BOAT', 'It floats on water.')],
  },
  guesses: ['SHORE', 'CRANE', 'STONE', 'PLANT', 'BOAT', 'BEAT', 'BOLT', 'BAIT', 'COAT'],
);

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pumpFair(WidgetTester tester, Map<String, Object> saved,
      {Size size = const Size(411, 891)}) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [bottleWordsProvider.overrideWith((ref) async => _list)],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<void> openIt(WidgetTester tester) async {
    await openTent(tester, 'bottle', 'bottle-open');
    await tester.tap(find.byKey(const ValueKey('bottle-open')));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String word) async {
    for (final c in word.split('')) {
      await tester.tap(find.byKey(ValueKey('bottle-key-$c')));
      await tester.pump();
    }
  }

  Future<void> tryWord(WidgetTester tester, String word) async {
    await type(tester, word);
    await tester.tap(find.byKey(const ValueKey('bottle-try')));
    await tester.pumpAndSettle();
  }

  String today() => utcDayKey(DateTime.now());

  testWidgets('the fair card and red number, then a non-word costs nothing, then solving pays', (tester) async {
    final container = await pumpFair(tester, {});
    expect(find.text('Bottle Words'), findsOneWidget);
    await lookAt(tester, 'bottle');
    expect(onSheet("Gulp brought today's bottle."), findsOneWidget);
    expect(container.read(bottleWaitingProvider), 1);
    await openIt(tester);
    expect(find.byType(BottleScreen), findsOneWidget);
    expect(find.text('6 tries left'), findsOneWidget);

    // Not a word: the letters stay and no try is lost.
    await type(tester, 'ZZZZZ');
    await tester.tap(find.byKey(const ValueKey('bottle-try')));
    await tester.pumpAndSettle();
    expect(find.text("That isn't a word we know. Try other letters."), findsOneWidget);
    expect(find.text('6 tries left'), findsNothing);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('bottle-takeback')));
      await tester.pump();
    }

    await tryWord(tester, 'CRANE');
    expect(find.text('5 tries left'), findsOneWidget);
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await tryWord(tester, 'SHORE');
    expect(find.text('You opened the bottle!'), findsOneWidget);
    expect(find.text('The land along the edge of the sea.'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottle-hear')), findsNothing, reason: 'Hear the word is for a Sprout');
    expect(container.read(portfolioProvider).currency, before + 10);
    final fair = container.read(fairProvider);
    expect(fair.bottlesOpened, 1);
    expect(fair.bottle!.found, isTrue);
    expect(container.read(bottleWaitingProvider), 0);

    // Back at the fair: how it went, and the same page again, paid once.
    await tester.tap(find.byKey(const ValueKey('bottle-back')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'bottle');
    expect(onSheet('Opened in 2. Next one tomorrow.'), findsOneWidget);
    expect(find.textContaining('Bottles opened: 1'), findsOneWidget);
    await openIt(tester);
    expect(find.text('You opened the bottle!'), findsOneWidget);
    expect(find.text('+10 coins'), findsNothing);
    expect(container.read(portfolioProvider).currency, before + 10);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving halfway keeps the guesses', (tester) async {
    await pumpFair(tester, {
      'fairData': jsonEncode(FairData(
        bottle: BottleSave(day: today(), letters: 5, guesses: const ['CRANE', 'STONE']),
      ).toJson()),
    });
    await lookAt(tester, 'bottle');
    expect(find.text('Keep going'), findsOneWidget);
    await openIt(tester);
    expect(find.text('4 tries left'), findsOneWidget);
    expect(find.text('C'), findsWidgets);
  });

  testWidgets('out of tries: the bottle opens itself and pays 5', (tester) async {
    final container = await pumpFair(tester, {
      'fairData': jsonEncode(FairData(
        bottle: BottleSave(day: today(), letters: 5, guesses: const ['CRANE', 'STONE', 'PLANT', 'CRANE', 'STONE']),
      ).toJson()),
    });
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await openIt(tester);
    await tryWord(tester, 'PLANT');
    expect(find.text('The bottle opened itself. The word was:'), findsOneWidget);
    expect(find.text('+5 coins'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + 5);
    await tester.tap(find.byKey(const ValueKey('bottle-back')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'bottle');
    expect(onSheet('The bottle opened itself. Next one tomorrow.'), findsOneWidget);
  });

  testWidgets('a Sprout: 4 letters, the first one shown and fixed, Hear the word', (tester) async {
    final container = await pumpFair(tester, {'wordLevel': 'sprout'});
    await openIt(tester);
    expect(find.text('7 tries left'), findsOneWidget);
    // B is already in place; Take back has nothing to take.
    expect(find.text('B'), findsWidgets);
    expect(tester.widget<ChunkyIconButton>(find.byKey(const ValueKey('bottle-takeback'))).onPressed, isNull);
    await type(tester, 'OA');
    await tester.tap(find.byKey(const ValueKey('bottle-try')));
    await tester.pumpAndSettle();
    expect(find.text('7 tries left'), findsOneWidget, reason: 'not yet 4 letters');
    expect(container.read(fairProvider).bottle!.letters, 4);
  });

  testWidgets('a Sprout solves it and can hear the word', (tester) async {
    await pumpFair(tester, {'wordLevel': 'sprout'});
    await openIt(tester);
    await type(tester, 'OAT');
    await tester.tap(find.byKey(const ValueKey('bottle-try')));
    await tester.pumpAndSettle();
    expect(find.text('You opened the bottle!'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottle-hear')), findsOneWidget);
  });

  testWidgets('an old fairData without bottle keys still loads', (tester) async {
    final container = await pumpFair(tester, {
      'fairData': jsonEncode({'claimed': ['x'], 'coinsDay': '2026-01-01', 'coinsCount': 2, 'bridgesBuilt': 3}),
    });
    final fair = container.read(fairProvider);
    expect(fair.bridgesBuilt, 3);
    expect(fair.bottle, isNull);
    expect(fair.bottlesOpened, 0);
    expect(fair.fromFamily, isEmpty);
  });

  testWidgets('a new day starts a fresh bottle', (tester) async {
    final container = await pumpFair(tester, {
      'fairData': jsonEncode(FairData(
        bottle: const BottleSave(day: '2020-01-01', letters: 5, guesses: ['CRANE'], done: true, found: false),
      ).toJson()),
    });
    await lookAt(tester, 'bottle');
    expect(onSheet("Gulp brought today's bottle."), findsOneWidget);
    expect(container.read(bottleWaitingProvider), 1);
    await openIt(tester);
    expect(find.text('6 tries left'), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    for (final level in ['wordsmith', 'explorer', 'sprout']) {
      testWidgets('fits one screen at ${size.width.toInt()}x${size.height.toInt()}, text 1.15, $level', (tester) async {
        await pumpFair(tester, {'wordLevel': level}, size: size);
        await openIt(tester);
        final scroll = tester.state<ScrollableState>(find.descendant(
            of: find.byKey(const ValueKey('bottle-scroll')), matching: find.byType(Scrollable)));
        expect(scroll.position.maxScrollExtent, 0, reason: 'everything shows without scrolling');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('at Extra large text it scrolls cleanly', (tester) async {
    await pumpFair(tester, {}, size: const Size(390, 844));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    await tester.pumpAndSettle();
    await openIt(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byKey(const ValueKey('bottle-scroll')), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
