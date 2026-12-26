// spec-21 commit 4: a bridge between two players of one phone. Ana lays, passes
// the phone, Leo finishes; each collects 10 coins once, Leo at the finish and
// Ana the next time she opens the fair.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/fair/word_bridge_screen.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

final _rules = BridgeRules(
  BridgeWords(['CATS', 'COAT', 'CAST', 'COST', 'TACO']),
  bundled: const [BridgeWord('CATS', 'Furry pets that purr, more than one.')],
);

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  test('a phone bridge waits on whoever is next, and goes once both collected', () async {
    SharedPreferences.setMockInitialValues({});
    const game = BridgeGame(length: 4, hands: [
      ['C', 'A', 'X', 'Q', 'Z'],
      ['T', 'S', 'O', 'E', 'R'],
    ]);
    final phone = FairPhoneController();
    final b = await phone.start('p1', 'p2', game, DateTime.utc(2026, 11, 27));
    expect(b.waitingOn('p1'), isFalse, reason: 'you started it and have not played yet');
    expect(b.waitingOn('p2'), isFalse);
    expect((await phone.start('p2', 'p1', game, DateTime.utc(2026, 11, 28))).id, b.id, reason: 'one per pair');
    final laid = _rules.lay(game, ['C', 'A']).game!;
    await phone.update(b.id, laid);
    expect(phone.byId(b.id)!.waitingOn('p2'), isTrue);
    expect(phone.byId(b.id)!.waitingOn('p1'), isFalse);
    await phone.update(b.id, _rules.lay(laid, ['T', 'S']).game!);
    expect(phone.byId(b.id)!.waitingOn('p1'), isTrue, reason: 'finished, not collected');
    await phone.markPaid(b.id, 'p2');
    await phone.markPaid(b.id, 'p2'); // twice changes nothing
    expect(phone.byId(b.id)!.paid, ['p2']);
    await phone.markPaid(b.id, 'p1');
    expect(phone.state, isEmpty);
    // And it was saved for the phone, not a player.
    final again = FairPhoneController();
    await again.ready;
    expect(again.state, isEmpty);
  });

  testWidgets('Ana lays, passes to Leo, Leo finishes; both get 10 coins once', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const game = BridgeGame(length: 4, hands: [
      ['C', 'A', 'X', 'Q', 'Z'],
      ['T', 'S', 'O', 'E', 'R'],
    ]);
    SharedPreferences.setMockInitialValues({
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
      'wordLevel': 'sprout',
      'p2_wordLevel': 'sprout',
      FairPhoneController.prefsKey: jsonEncode([
        const PhoneBridge(id: 'f1', seats: ['p1', 'p2'], game: game).toJson(),
      ]),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [bridgeRulesProvider.overrideWith((ref) async => _rules)],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();

    // Ana: her turn, Play, lay C A.
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Bridge with Leo · _ _ _ _'), findsOneWidget);
    await tester.ensureVisible(find.text('Play').first);
    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
    expect(find.text('Leo has'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bridge-hand-0')));
    await tester.tap(find.byKey(const ValueKey('bridge-hand-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-lay')));
    await tester.pumpAndSettle();
    expect(find.text("Leo's turn now"), findsOneWidget);
    expect(container.read(fairWaitingGamesProvider).length, 0);

    // Pass the phone to Leo: he lands back on the fair, with his turn.
    await tester.tap(find.byKey(const ValueKey('bridge-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Leo"));
    await tester.pumpAndSettle();
    expect(container.read(currentPlayerIdProvider), 'p2');
    expect(container.read(fairWaitingGamesProvider).length, 1);
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Bridge with Ana · CA _ _'), findsOneWidget);
    final leoBefore = await _coins(container);

    await tester.ensureVisible(find.text('Play').first);

    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.text('Ana has'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bridge-hand-0'))); // T
    await tester.tap(find.byKey(const ValueKey('bridge-hand-1'))); // S
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-lay')));
    await tester.pumpAndSettle();
    expect(find.text('You built it together!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, leoBefore + kBridgeCoins);
    expect(container.read(fairProvider).bridgesBuilt, 1);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to fair'));
    await tester.pumpAndSettle();
    expect(find.text('You built it together!'), findsNothing, reason: 'Leo has collected already');

    // Ana takes the phone back and opens the fair: her coins and the moment.
    await container.read(playersProvider.notifier).select('p1');
    await tester.pumpAndSettle();
    final anaBefore = await _coins(container);
    expect(container.read(fairWaitingGamesProvider).length, 1);
    Navigator.of(tester.element(find.byType(FairScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => const FairScreen()));
    await tester.pumpAndSettle();
    expect(find.text('You built it together!'), findsOneWidget);
    expect(find.textContaining('With Leo.'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, anaBefore + kBridgeCoins);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(container.read(fairPhoneProvider), isEmpty);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with two players, Start a bridge offers the other player and Mr. W', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 0},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
      'wordLevel': 'sprout',
      'p2_wordLevel': 'wordsmith', // the lower level sets the length
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [bridgeRulesProvider.overrideWith((ref) async => _rules)],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    await openTent(tester, 'bridge', 'fair-start');
    await tester.ensureVisible(find.byKey(const ValueKey('fair-start')));
    await tester.tap(find.byKey(const ValueKey('fair-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fair-start-mrw')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('fair-start-p2')));
    await tester.tap(find.byKey(const ValueKey('fair-start-p2')));
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
    expect(find.text('Your turn: lay 1, 2 or 3 letters.'), findsOneWidget);
    final b = container.read(fairPhoneProvider).single;
    expect(b.seats, ['p1', 'p2']);
    expect(b.game.length, 4);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    // The open bridge is listed; Leo is no longer offered.
    expect(find.text('Bridge with Leo · _ _ _ _'), findsOneWidget);
    await openTent(tester, 'bridge', 'fair-start');
    await tester.ensureVisible(find.byKey(const ValueKey('fair-start')));
    await tester.tap(find.byKey(const ValueKey('fair-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fair-start-p2')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<int> _coins(ProviderContainer container) async {
  await container.read(portfolioProvider.notifier).ready;
  return container.read(portfolioProvider).currency;
}
