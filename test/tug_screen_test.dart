// spec-25b: a round against Mr. W on the screen: Start, the countdown, words,
// the replay on the rope, pause, leaving, the end and the coins.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

// Mr. W's round is played already: AT at 6 seconds, RAIN at 14.
const _theirs = [TugPlay(6, 'AT', 1), TugPlay(14, 'RAIN', 1)];

TugGame _mine({WordLevel level = WordLevel.wordsmith}) => tugGame(
      'tw1',
      seats: [('p1', 'Me', level), ('', 'Mr. W', level)],
      two: _theirs,
      done1: true,
    );

void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, TugGame game, {Size size = const Size(411, 891)}) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues({
      'fairData': jsonEncode(FairData(mrWTugs: [game]).toJson()),
      'wordLevel': game.seats[0].level.name,
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        definitionServiceProvider.overrideWithValue(tugMeanings),
      ],
      child: MaterialApp(home: TugScreen(tugId: game.id, random: FixedRandom(0))),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('a whole round: refused words, a hint, the replay, pause, time up, won, 5 coins once ($size)',
        (tester) async {
      final container = await pump(tester, _mine(), size: size);
      expect(find.text('Your round: 60 seconds'), findsOneWidget);
      expect(find.text('up to 4 letters 1 pull · 5 letters 2 · 6 or more 3'), findsOneWidget);
      expect(find.text('Mr. W plays with you. You will see his pulls on the rope.'), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-hand-0')), findsNothing, reason: 'the letters wait for Start');
      fitsOneScreen(tester, 'ready');
      await container.read(portfolioProvider.notifier).ready;
      final coins = container.read(portfolioProvider).currency;

      await openTent(tester, 'tug', 'tug-start');
      await tester.tap(find.byKey(const ValueKey('tug-start')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('tug-clock')), findsOneWidget);
      expect(find.text('0:59'), findsOneWidget);
      expect(find.text('You 0'), findsOneWidget);
      expect(find.text('Mr. W 0'), findsOneWidget);
      expect(find.text('Mr. W wins here'), findsOneWidget);
      expect(find.text('You win here'), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-marker-0')), findsOneWidget);
      fitsOneScreen(tester, 'racing');

      // Not a word: the tiles come back and the clock keeps going.
      await tapWord(tester, 'ST');
      await tester.tap(find.byKey(const ValueKey('tug-pull')));
      await tester.pump();
      expect(find.text("That isn't a word we know. Try other letters."), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-hand-0')), findsOneWidget);

      // A hint, twice: the meaning, then the first letter, marked.
      await tester.tap(find.byKey(const ValueKey('tug-hint')));
      await tester.pump();
      expect(find.text('A word you can make: "It runs on rails."'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tug-hint')));
      await tester.pump();
      expect(find.textContaining('It starts with T.'), findsOneWidget);
      expect(find.bySemanticsLabel('T, the first letter'), findsOneWidget);
      fitsOneScreen(tester, 'a long hint');

      // Words: TRAIN pulls 2; the same word again is refused.
      await tapWord(tester, 'TRAIN');
      expect(find.text('Pull +2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tug-pull')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('TRAIN: 2 pulls.'), findsOneWidget);
      expect(find.text('You 2'), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-marker-1')), findsOneWidget, reason: 'a lead of 2 is one square');
      await pullWord(tester, 'TRAIN');
      expect(find.text('TRAIN was already played. Try another.'), findsOneWidget);

      // The replay: Mr. W's first pull lands at 6 seconds.
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Mr. W +1'), findsOneWidget);
      expect(find.text('Mr. W 1'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Mr. W +1'), findsNothing, reason: 'the +1 goes after a moment');

      // Pause: the clock and the replay stop.
      final clock = tester.widget<Text>(find.byKey(const ValueKey('tug-clock'))).data;
      await tester.tap(find.byKey(const ValueKey('tug-pause')));
      await tester.pump();
      expect(find.text('Paused'), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-hand-0')), findsNothing);
      await tester.pump(const Duration(seconds: 20));
      expect(tester.widget<Text>(find.byKey(const ValueKey('tug-clock'))).data, clock);
      expect(find.text('Mr. W 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tug-pause')));
      await tester.pump();
      expect(find.text('Paused'), findsNothing);

      // Shuffle moves the tiles and keeps all seven.
      await tester.tap(find.byKey(const ValueKey('tug-shuffle')));
      await tester.pump();
      expect(find.byWidgetPredicate((w) => w.key.toString().contains("'tug-hand-")), findsNWidgets(7));
      await pullWord(tester, 'TEA');
      expect(find.text('You 3'), findsOneWidget);
      fitsOneScreen(tester, 'after words');

      // Time's up.
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.text('You won this one!'), findsOneWidget);
      expect(find.text('You 3'), findsOneWidget);
      expect(find.text('Mr. W 2'), findsOneWidget);
      expect(find.text('+5 coins for you.'), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-word-TRAIN-You')), findsOneWidget);
      expect(find.byKey(const ValueKey('tug-word-RAIN-Mr. W')), findsOneWidget);
      fitsOneScreen(tester, 'the end');
      expect(container.read(portfolioProvider).currency, coins + kBridgeCoinsMrW);
      expect(container.read(fairProvider).mrWTugs, isEmpty);
      expect(container.read(fairProvider).claimed, ['tug:tw1']);
      expect(container.read(fairProvider).bridgesBuilt, 0);
      expect(
          await container.read(fairProvider.notifier).claim('tw1', withMrW: true, tug: true, now: DateTime.now()), 0);

      // A word's meaning.
      await tester.tap(find.byKey(const ValueKey('tug-word-TRAIN-You')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('It runs on rails.'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Play again: a new deal, ready to start.
      await tester.tap(find.byKey(const ValueKey('tug-again')));
      await tester.pumpAndSettle();
      final next = container.read(fairProvider).mrWTugs.single;
      expect(next.id, isNot('tw1'));
      expect(next.finished, [false, true], reason: "Mr. W's round is played; yours is next");
      expect(find.byKey(const ValueKey('tug-start')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dead even is a good match too', (tester) async {
    final g = tugGame('tw1',
        seats: const [('p1', 'Me', WordLevel.wordsmith), ('', 'Mr. W', WordLevel.wordsmith)],
        two: const [TugPlay(6, 'TRAIN', 2)],
        done1: true);
    await pump(tester, g);
    await openTent(tester, 'tug', 'tug-start');
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(milliseconds: 200));
    await pullWord(tester, 'STAIN');
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text('Dead even! What a match.'), findsOneWidget);
    expect(find.text('+5 coins for you.'), findsOneWidget);
  });

  testWidgets('leaving mid-round asks first; keep playing carries on; leave drops the round', (tester) async {
    final container = await pump(tester, _mine());
    await openTent(tester, 'tug', 'tug-start');
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(seconds: 3));
    await pullWord(tester, 'TRAIN');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this round?'), findsOneWidget);
    final held = tester.widget<Text>(find.byKey(const ValueKey('tug-clock'))).data;
    await tester.pump(const Duration(seconds: 5));
    expect(tester.widget<Text>(find.byKey(const ValueKey('tug-clock'))).data, held, reason: 'stopped while you decide');
    await tester.tap(find.text('Keep playing'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<Text>(find.byKey(const ValueKey('tug-clock'))).data, isNot(held), reason: 'going again');
    expect(find.text('TRAIN: 2 pulls.'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(TugScreen), findsNothing);
    final g = container.read(fairProvider).mrWTugs.single;
    expect(g.finished, [false, true], reason: "the round didn't count");
    expect(g.plays[0], isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Sprout gets 90 seconds, and a 3-letter word pulls 2 on big easy tiles', (tester) async {
    await pump(tester, _mine(level: WordLevel.sprout), size: const Size(390, 844));
    expect(find.text('Your round: 90 seconds'), findsOneWidget);
    expect(find.text('2 letters 1 pull · 3 letters 2 · 4 or more 3'), findsOneWidget);
    await openTent(tester, 'tug', 'tug-start');
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1:29'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('tug-hand-0'))).width, greaterThanOrEqualTo(44));
    await tapWord(tester, 'RAT');
    expect(find.text('Pull +2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await tester.pump();
    expect(find.text('RAT: 2 pulls.'), findsOneWidget);
    fitsOneScreen(tester, 'a Sprout round');
  });

  test('tugs share the three paid fair games a day with bridges', () async {
    SharedPreferences.setMockInitialValues({});
    final fair = FairController();
    final day = DateTime.utc(2026, 12, 1, 10);
    expect(await fair.claim('b1', withMrW: false, now: day), 10);
    expect(await fair.claim('b1', withMrW: false, tug: true, now: day), 10, reason: 'a tug is not that bridge');
    expect(await fair.claim('t2', withMrW: true, tug: true, now: day), 5);
    expect(await fair.claim('t3', withMrW: false, tug: true, now: day), 0);
    expect(await fair.claim('b4', withMrW: false, now: day), 0);
    expect(fair.state.bridgesBuilt, 2, reason: 'tugs build no footbridge');
  });

  test('a match with Mr. W survives a restart; a turn-based one from before is left out, nothing else is', () async {
    final oldMatch = {
      'id': 'tw0',
      'seats': [
        {'id': 'p1', 'name': 'Me', 'color': 0, 'level': 'wordsmith'},
        {'id': '', 'name': 'Mr. W', 'color': 1, 'level': 'wordsmith'},
      ],
      'hands': ['TRAINES', 'CATOXSU'],
      'marker': 2,
      'turn': 1,
      'moves': [],
    };
    SharedPreferences.setMockInitialValues({
      'fairData': jsonEncode({
        'mrW': [],
        'claimed': ['w1', 'tug:old'],
        'coinsDay': '2026-11-30',
        'coinsCount': 1,
        'bridgesBuilt': 2,
        'mrWTugs': [oldMatch],
      }),
      FairPhoneTugController.prefsKey: jsonEncode([
        {'game': oldMatch, 'paid': []},
      ]),
    });
    final fair = FairController();
    await fair.ready;
    expect(fair.state.bridgesBuilt, 2);
    expect(fair.state.claimed, ['w1', 'tug:old']);
    expect(fair.state.mrWTugs, isEmpty);
    final phone = FairPhoneTugController();
    await phone.ready;
    expect(phone.state, isEmpty);

    await fair.startTugWithMrW(_mine());
    expect((await fair.startTugWithMrW(tugGame('tw2', seats: const [('p1', 'Me', WordLevel.sprout)]))).id, 'tw1',
        reason: 'one at a time');
    final again = FairController();
    await again.ready;
    expect(again.mrWTug('tw1')!.letters.join(), tugLetters);
    expect(again.mrWTug('tw1')!.plays[1], _theirs);
    expect(again.state.claimed, ['w1', 'tug:old']);
  });
}
