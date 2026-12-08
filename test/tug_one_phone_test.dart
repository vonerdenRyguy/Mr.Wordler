// spec-25b: Tug of Words between two players of one phone. Ana plays her
// round, passes the phone, Leo races her pulls; each collects 10 coins once.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _seats = [('p1', 'Ana', WordLevel.wordsmith), ('p2', 'Leo', WordLevel.sprout)];

final _players = jsonEncode({
  'players': [
    {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
    {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
  ],
  'currentId': 'p1',
  'nextNumber': 3,
});

Future<int> _coins(ProviderContainer container) async {
  await container.read(portfolioProvider.notifier).ready;
  return container.read(portfolioProvider).currency;
}

void main() {
  setUpAll(loadAppFonts);

  test('a phone match waits on whoever is next, goes once both collected, and survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final phone = FairPhoneTugController();
    final t = await phone.start(tugGame('tf1', seats: _seats));
    expect(t.waitingOn('p1'), isFalse, reason: 'you started it and have not played yet');
    expect(t.waitingOn('p2'), isFalse);
    expect((await phone.start(tugGame('tf2', seats: _seats))).id, 'tf1', reason: 'one per pair');
    await phone.update(t.game.withRound(0, const [TugPlay(4, 'TRAIN', 2)]));
    expect(phone.byId('tf1')!.waitingOn('p2'), isTrue);
    expect(phone.byId('tf1')!.waitingOn('p1'), isFalse);

    final again = FairPhoneTugController();
    await again.ready;
    expect(again.byId('tf1')!.game.plays[0], const [TugPlay(4, 'TRAIN', 2)]);
    expect(again.byId('tf1')!.game.seats[1].level, WordLevel.sprout);

    await phone.update(phone.byId('tf1')!.game.withRound(1, const [TugPlay(8, 'TEA', 2)]));
    expect(phone.byId('tf1')!.waitingOn('p1'), isTrue, reason: 'finished, not collected');
    await phone.markPaid('tf1', 'p2');
    await phone.markPaid('tf1', 'p2');
    expect(phone.byId('tf1')!.paid, ['p2']);
    await phone.markPaid('tf1', 'p1');
    expect(phone.state, isEmpty);
    // The bridges' own save is left alone.
    expect((await SharedPreferences.getInstance()).getString(FairPhoneController.prefsKey), isNull);
  });

  Future<ProviderContainer> pump(WidgetTester tester, {List<PhoneTug> tugs = const []}) async {
    tugPhone(tester);
    SharedPreferences.setMockInitialValues({
      'playersData': _players,
      'wordLevel': 'wordsmith',
      'p2_wordLevel': 'sprout',
      if (tugs.isNotEmpty) FairPhoneTugController.prefsKey: jsonEncode([for (final t in tugs) t.toJson()]),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        definitionServiceProvider.overrideWithValue(tugMeanings),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('Start a match offers the other player; each keeps their own level and clock', (tester) async {
    final container = await pump(tester);
    await openTent(tester, 'tug', 'tug-start');
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start')));
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start-p2')));
    await tester.tap(find.byKey(const ValueKey('tug-start-p2')));
    await tester.pumpAndSettle();
    expect(find.text('Your round: 60 seconds'), findsOneWidget);
    expect(find.text("Leo hasn't played yet. You pull the rope alone."), findsOneWidget);
    final tug = container.read(fairPhoneTugProvider).single;
    expect(tug.game.seats.map((s) => s.level), [WordLevel.wordsmith, WordLevel.sprout]);
    expect(tug.game.clockFor(1), 90);
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await tester.pumpAndSettle();
    expect(find.text('Tug with Leo · your round'), findsOneWidget);
    // Leo already has a match with Ana.
    await openTent(tester, 'tug', 'tug-start');
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start')));
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tug-start-p2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ana plays, passes to Leo, Leo races her pulls and wins; both get 10 coins once', (tester) async {
    final game = tugGame('tf1', seats: _seats);
    final container = await pump(tester, tugs: [PhoneTug(game: game)]);
    await tester.ensureVisible(find.text('Play').first);
    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    await openTent(tester, 'tug', 'tug-start');
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start')));
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(milliseconds: 200));
    await pullWord(tester, 'TRAIN'); // Ana, wordsmith: 2 pulls
    await pullWord(tester, 'AT'); // 1
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text("Time's up! 3 pulls"), findsOneWidget);
    expect(find.text('You spelled 2 words.'), findsOneWidget);
    expect(find.text('Leo is next'), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-hand-0')), findsNothing, reason: "Leo's round isn't Ana's to see");
    expect(find.text('Later'), findsOneWidget);
    fitsOneScreen(tester, 'round over on one phone');
    expect(container.read(fairWaitingGamesProvider).length, 0);

    // Pass the phone to Leo: he lands back on the fair, with his round.
    await tester.tap(find.byKey(const ValueKey('tug-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Leo"));
    await tester.pumpAndSettle();
    expect(container.read(currentPlayerIdProvider), 'p2');
    expect(container.read(fairWaitingGamesProvider).length, 1);
    expect(find.text('Tug with Ana · Ana has played'), findsOneWidget);
    final leoBefore = await _coins(container);

    await tester.ensureVisible(find.text('Play').first);

    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.text('Your round: 90 seconds'), findsOneWidget);
    expect(find.text("Ana has played. You'll see Ana's pulls on the rope as you play."), findsOneWidget);
    await openTent(tester, 'tug', 'tug-start');
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start')));
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(milliseconds: 200));
    // Ana pulled TRAIN and AT in her first second, so they are on the rope at once.
    expect(find.text('Ana 3'), findsOneWidget);
    await pullWord(tester, 'RAT'); // Leo, sprout: a 3-letter word pulls 2
    await pullWord(tester, 'ART'); // 2
    await pullWord(tester, 'STAIN'); // 3
    expect(find.text('You 7'), findsOneWidget);
    await tester.pump(const Duration(seconds: 91));
    await tester.pumpAndSettle();
    expect(find.text('You won this one!'), findsOneWidget);
    expect(find.text('You 7'), findsOneWidget);
    expect(find.text('Ana 3'), findsOneWidget);
    expect(find.text('+10 coins for you, +10 for Ana.'), findsOneWidget);
    expect(await _coins(container), leoBefore + kBridgeCoins);
    fitsOneScreen(tester, 'the end on one phone');
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await tester.pumpAndSettle();
    expect(container.read(fairWaitingGamesProvider).length, 0);

    // Ana takes the phone back and opens the fair: the end and her coins.
    await container.read(playersProvider.notifier).select('p1');
    await tester.pumpAndSettle();
    final anaBefore = await _coins(container);
    expect(container.read(fairWaitingGamesProvider).length, 1);
    Navigator.of(tester.element(find.byType(FairScreen).first))
        .push(MaterialPageRoute<void>(builder: (_) => const FairScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Leo won this one!'), findsOneWidget);
    expect(await _coins(container), anaBefore + kBridgeCoins);
    expect(container.read(fairPhoneTugProvider), isEmpty);

    // Play again: Leo plays first, so Ana waits.
    await tester.tap(find.byKey(const ValueKey('tug-again')));
    await tester.pumpAndSettle();
    expect(find.text('Leo plays first'), findsOneWidget);
    final next = container.read(fairPhoneTugProvider).single;
    expect(next.game.first, 1);
    expect(next.waitingOn('p2'), isTrue);
    expect(next.waitingOn('p1'), isFalse);
    expect(find.byKey(const ValueKey('tug-pass')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
