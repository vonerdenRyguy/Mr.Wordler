// spec-25 commit 4: Tug of Words between two players of one phone.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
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
    await phone.update(tugRules.newLetters(t.game, FixedRandom(0))!);
    expect(phone.byId('tf1')!.waitingOn('p2'), isTrue);
    expect(phone.byId('tf1')!.waitingOn('p1'), isFalse);

    final again = FairPhoneTugController();
    await again.ready;
    expect(again.byId('tf1')!.game.moves, hasLength(1));
    expect(again.byId('tf1')!.game.seats[1].level, WordLevel.sprout);

    await phone.update(phone.byId('tf1')!.game.copyWith(marker: 4));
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

  testWidgets('Start a match offers the other player; each keeps their own level', (tester) async {
    final container = await pump(tester);
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-start-p2')));
    await tester.pumpAndSettle();
    expect(find.text('You pull first'), findsOneWidget);
    final tug = container.read(fairPhoneTugProvider).single;
    expect(tug.game.seats.map((s) => s.level), [WordLevel.wordsmith, WordLevel.sprout]);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Tug with Leo · turn 1 of 12'), findsOneWidget);
    // Leo already has a match with Ana.
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tug-start-p2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ana pulls, passes to Leo, Leo wins; both get 10 coins once', (tester) async {
    final game = tugGame('tf1', seats: _seats, marker: -2);
    final container = await pump(tester, tugs: [PhoneTug(game: game)]);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    await tapWord(tester, game.hands[0], 'AT');
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await tester.pumpAndSettle();
    expect(find.text('You played AT: 1 step'), findsOneWidget);
    expect(find.text("Leo's turn now"), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-hand-0')), findsNothing, reason: "no letters on the other's turn");
    expect(find.text('Later'), findsOneWidget);
    fitsOneScreen(tester, 'their turn on one phone');

    await tester.tap(find.byKey(const ValueKey('tug-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Leo"));
    await tester.pumpAndSettle();
    expect(container.read(currentPlayerIdProvider), 'p2');
    expect(container.read(fairWaitingProvider), 1);
    final leoBefore = await _coins(container);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(find.text('Ana played AT: 1 step'), findsOneWidget);
    expect(find.text('Your pull: 2 letters 1 step · 3 letters 2 · 4 or more 3'), findsOneWidget);
    // Leo's end is the other one: the marker is 1 step toward him (-2 + 1).
    expect(find.byKey(const ValueKey('tug-marker-1')), findsOneWidget);
    await tapWord(tester, game.hands[1], 'CAT');
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await tester.pumpAndSettle();
    // From 1, a normal word pulls 2: not yet 4. Ana's turn.
    expect(find.text('You played CAT: 2 steps'), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-marker-3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-later')));
    await tester.pumpAndSettle();

    // Finish it from where it stands.
    final phone = container.read(fairPhoneTugProvider.notifier);
    await phone.update(phone.byId('tf1')!.game.copyWith(marker: -4));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(FairScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => const FairScreen()));
    await tester.pumpAndSettle();
    expect(find.text('You won this one!'), findsOneWidget);
    expect(find.text('+10 coins for you, +10 for Ana.'), findsOneWidget);
    expect(await _coins(container), leoBefore + kBridgeCoins);
    fitsOneScreen(tester, 'the end on one phone');
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await tester.pumpAndSettle();
    expect(container.read(fairWaitingProvider), 0);

    // Ana takes the phone back and opens the fair: the end and her coins.
    await container.read(playersProvider.notifier).select('p1');
    await tester.pumpAndSettle();
    final anaBefore = await _coins(container);
    expect(container.read(fairWaitingProvider), 1);
    Navigator.of(tester.element(find.byType(FairScreen).first))
        .push(MaterialPageRoute<void>(builder: (_) => const FairScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Leo won this one!'), findsOneWidget);
    expect(await _coins(container), anaBefore + kBridgeCoins);
    expect(container.read(fairPhoneTugProvider), isEmpty);

    // Play again: Leo pulls first.
    await tester.tap(find.byKey(const ValueKey('tug-again')));
    await tester.pumpAndSettle();
    expect(find.text('Leo pulls first'), findsOneWidget);
    final next = container.read(fairPhoneTugProvider).single;
    expect(next.game.turn, 1);
    expect(next.waitingOn('p2'), isTrue);
    expect(tester.takeException(), isNull);
  });
}
