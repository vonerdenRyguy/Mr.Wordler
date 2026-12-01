// spec-25 commit 2: a match with Mr. W on the screen, to the end and its coins.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

const _withMrW = [('', 'Me', WordLevel.wordsmith), ('', 'Mr. W', WordLevel.wordsmith)];

// Your seat has this phone's first player's id.
TugGame _mine({int marker = 0, List<String>? a, List<TugMove> moves = const []}) => tugGame(
      'tw1',
      seats: const [('p1', 'Me', WordLevel.wordsmith), ('', 'Mr. W', WordLevel.wordsmith)],
      a: a ?? const ['T', 'R', 'A', 'I', 'N', 'E', 'S'],
      marker: marker,
      moves: moves,
    );

void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, TugGame game, {Size size = const Size(411, 891)}) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues({
      'fairData': jsonEncode(FairData(mrWTugs: [game]).toJson()),
      'wordLevel': 'wordsmith',
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        definitionServiceProvider.overrideWithValue(tugMeanings),
      ],
      child: MaterialApp(home: TugScreen(tugId: game.id, random: FixedRandom(0))),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(TugScreen)));
  }

  testWidgets('refused words come back; a hint twice; a pull; Mr. W answers', (tester) async {
    final container = await pump(tester, _mine());
    expect(find.text('You pull first'), findsOneWidget);
    expect(find.text('Turn 1 of 12'), findsOneWidget);
    expect(find.text('← Mr. W wins here'), findsOneWidget);
    expect(find.text('You win here →'), findsOneWidget);
    expect(find.text('Your pull: up to 4 letters 1 step · 5 letters 2 · 6 or more 3'), findsOneWidget);
    expect(find.text('Pull!'), findsOneWidget);
    fitsOneScreen(tester, 'your turn');

    // Not a word: the tiles come back.
    await tapWord(tester, _mine().hands[0], 'SN');
    expect(find.text('Pull 1 step!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await tester.pumpAndSettle();
    expect(find.text("That isn't a word we know. Try other letters."), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-hand-6')), findsOneWidget);
    expect(container.read(fairProvider).mrWTugs.single.moves, isEmpty);
    fitsOneScreen(tester, 'a note');

    // Hint: the meaning, then the first letter, marked in the tiles.
    await tester.tap(find.byKey(const ValueKey('tug-hint')));
    await tester.pump();
    expect(find.text('A word you can make: "It runs on rails."'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-hint')));
    await tester.pump();
    expect(find.textContaining('It starts with T.'), findsOneWidget);
    expect(find.bySemanticsLabel('T, the first letter'), findsOneWidget);
    fitsOneScreen(tester, 'a long hint');

    // Take a letter back, then TRAIN.
    await tapWord(tester, _mine().hands[0], 'TR');
    await tester.tap(find.byKey(const ValueKey('tug-picked-1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('tug-hand-1')), findsOneWidget);
    for (final i in [1, 2, 3, 4]) {
      await tester.tap(find.byKey(ValueKey('tug-hand-$i')));
      await tester.pump();
    }
    expect(find.text('Pull 2 steps!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await tester.pump();
    expect(find.text('You played TRAIN: 2 steps'), findsOneWidget);
    expect(find.text("Mr. W's turn now"), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-marker-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-word-TRAIN')), findsOneWidget);
    fitsOneScreen(tester, 'their turn');

    // A word's meaning.
    await tester.tap(find.byKey(const ValueKey('tug-word-TRAIN')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('It runs on rails.'), findsOneWidget);
    await tester.tap(find.text('Close'));

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final g = container.read(fairProvider).mrWTugs.single;
    expect(g.moves, hasLength(2));
    expect(g.turn, 0);
    expect(find.textContaining('Mr. W '), findsWidgets);
    expect(find.text('Turn 3 of 12'), findsOneWidget);
    fitsOneScreen(tester, 'your turn again');
  });

  testWidgets('New letters passes the turn without a pull', (tester) async {
    final container = await pump(tester, _mine());
    await tester.tap(find.byKey(const ValueKey('tug-new')));
    await tester.pump();
    expect(find.text('You took new letters'), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-marker-0')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(container.read(fairProvider).mrWTugs.single.moves.first.newLetters, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('winning pays 5 once; the end fits; Play again has Mr. W start ($size)', (tester) async {
      // Five words each already, so the end card is at its fullest.
      const before = [
        TugMove(0, 'AT', 1), TugMove(1, 'CAT', 1), TugMove(0, 'RAT', 1), TugMove(1, 'OX', 1), //
        TugMove(0, 'TAN', 1), TugMove(1, 'SUN', 1), TugMove(0, 'ART', 1), TugMove(1, 'ANT', 1),
        TugMove(0, 'PLANET', 3), TugMove(1, 'IN', 1),
      ];
      final game = _mine(marker: 3, moves: before);
      final container = await pump(tester, game, size: size);
      await container.read(portfolioProvider.notifier).ready;
      final coins = container.read(portfolioProvider).currency;
      expect(find.text('Turn 11 of 12'), findsOneWidget);
      fitsOneScreen(tester, 'your turn, late');
      await tapWord(tester, game.hands[0], 'TRAIN');
      await tester.tap(find.byKey(const ValueKey('tug-pull')));
      await tester.pumpAndSettle();
      expect(find.text('You won this one!'), findsOneWidget);
      expect(find.text('A good match, both of you'), findsOneWidget);
      expect(find.text('+5 coins for you.'), findsOneWidget);
      expect(find.text('ALL THE WORDS'), findsOneWidget);
      expect(find.textContaining('Turn '), findsNothing);
      fitsOneScreen(tester, 'the end');
      expect(container.read(portfolioProvider).currency, coins + kBridgeCoinsMrW);
      expect(container.read(fairProvider).mrWTugs, isEmpty);
      expect(container.read(fairProvider).claimed, ['tug:tw1']);
      expect(container.read(fairProvider).bridgesBuilt, 0);
      expect(
          await container.read(fairProvider.notifier).claim('tw1', withMrW: true, tug: true, now: DateTime.now()), 0);

      await tester.tap(find.byKey(const ValueKey('tug-again')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final next = container.read(fairProvider).mrWTugs.single;
      expect(next.id, isNot('tw1'));
      expect(next.moves, hasLength(1), reason: 'Mr. W pulled first');
      expect(next.moves.single.seat, 1);
      expect(tester.takeException(), isNull);
    });
  }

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

  test('older fair saves still load, and a match with Mr. W survives a restart', () async {
    SharedPreferences.setMockInitialValues({
      'fairData': jsonEncode({'mrW': [], 'claimed': ['w1'], 'coinsDay': '2026-11-30', 'coinsCount': 1, 'bridgesBuilt': 2}),
    });
    final fair = FairController();
    await fair.ready;
    expect(fair.state.bridgesBuilt, 2);
    expect(fair.state.mrWTugs, isEmpty);
    await fair.startTugWithMrW(_mine());
    expect((await fair.startTugWithMrW(tugGame('tw2', seats: _withMrW))).id, 'tw1', reason: 'one at a time');
    final again = FairController();
    await again.ready;
    expect(again.mrWTug('tw1')!.hands[0].join(), 'TRAINES');
    expect(again.state.claimed, ['w1']);
  });
}
