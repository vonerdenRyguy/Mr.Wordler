// spec-21 commit 2: a bridge with Mr. W, start to finish, coins once.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/fair/word_bridge_screen.dart';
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

  Future<ProviderContainer> pump(WidgetTester tester) async {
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
      'fairData': jsonEncode(const FairData(mrW: [FairBridge(id: 'w1', game: game)]).toJson()),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [bridgeRulesProvider.overrideWith((ref) async => _rules)],
      child: const MaterialApp(home: WordBridgeScreen(bridgeId: 'w1')),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(WordBridgeScreen)));
  }

  testWidgets('letters that cannot cross come back; a hint; then CATS with Mr. W pays 5 once', (tester) async {
    final container = await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Your turn: lay 1, 2 or 3 letters.'), findsOneWidget);

    // X can't start any word: it comes back, nothing changes.
    await tester.tap(find.byKey(const ValueKey('bridge-hand-2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-lay')));
    await tester.pumpAndSettle();
    expect(find.text("The bridge can't get across that way. Try other letters."), findsOneWidget);
    expect(container.read(fairProvider).mrW.single.game.planks, isEmpty);

    // A hint, twice: the meaning, then a letter from your own hand.
    await tester.tap(find.byKey(const ValueKey('bridge-hint')));
    await tester.pump();
    expect(find.textContaining('Furry pets'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bridge-hint')));
    await tester.pump();
    expect(find.textContaining('Try C next.'), findsOneWidget);

    // Set C and A, take A back, set it again, lay.
    await tester.tap(find.byKey(const ValueKey('bridge-hand-0')));
    await tester.tap(find.byKey(const ValueKey('bridge-hand-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-pending-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-hand-1')));
    await tester.pump();
    final before = container.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('bridge-lay')));
    await tester.pump();
    expect(find.text("Mr. W's turn now"), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('You built it together!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kBridgeCoinsMrW);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(find.text('Play again'), findsOneWidget);
    expect(container.read(fairProvider).mrW, isEmpty);
    expect(container.read(fairProvider).claimed, ['w1']);
    expect(container.read(fairProvider).bridgesBuilt, 0); // Mr. W bridges build no footbridge
    // Paying again for the same bridge gives nothing.
    expect(await container.read(fairProvider.notifier).claim('w1', withMrW: true, now: DateTime.now()), 0);
  });

  test('only the first three finished bridges of a UTC day pay', () async {
    SharedPreferences.setMockInitialValues({});
    final fair = FairController();
    final day = DateTime.utc(2026, 11, 27, 10);
    expect([for (var i = 0; i < 4; i++) await fair.claim('b$i', withMrW: false, now: day)], [10, 10, 10, 0]);
    expect(await fair.claim('b9', withMrW: true, now: day.add(const Duration(days: 1))), kBridgeCoinsMrW);
    expect(fair.state.bridgesBuilt, 4);
  });

  testWidgets('the fair starts a bridge with Mr. W, and lists it with your turn', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'wordLevel': 'sprout'}); // 4 letters, as the test words
    await tester.pumpWidget(ProviderScope(
      overrides: [bridgeRulesProvider.overrideWith((ref) async => _rules)],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Letter Fair'), findsOneWidget);
    await openTent(tester, 'bridge', 'fair-start-mrw');
    await tester.ensureVisible(find.byKey(const ValueKey('fair-start-mrw')));
    await tester.tap(find.byKey(const ValueKey('fair-start-mrw')));
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
    expect(find.text('Your turn: lay 1, 2 or 3 letters.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.byKey(const ValueKey('fair-start-mrw')), findsNothing); // one bridge with Mr. W at a time
    expect(tester.takeException(), isNull);
  });
}
