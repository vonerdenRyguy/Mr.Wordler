// Coins for real money: hidden until there is a store, behind a grown-up's
// question, and every paid order pays out once.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/decor_sheet.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/shop_screen.dart';
import 'package:namer_app/shop/gold_store.dart';
import 'package:namer_app/ui/grown_up_gate.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store implements GoldStore {
  GoldResult next = const GoldResult.paid('A1');
  @override
  Future<List<GoldOffer>> offers() async => [for (final p in kGoldPacks) GoldOffer(p, '€${p.coins}')];
  @override
  Future<GoldResult> buy(GoldPack pack) async => next;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        'seenFirstTips': ['shop'],
      }));

  Future<ProviderContainer> open(WidgetTester tester, GoldStore? store) async {
    tester.view.physicalSize = const Size(411, 891) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer(overrides: [goldStoreProvider.overrideWithValue(store)]);
    addTearDown(scope.dispose);
    await scope.read(portfolioProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope, child: MaterialApp(theme: buildWordlerTheme(), home: const ShopScreen())));
    await tester.pumpAndSettle();
    return scope;
  }

  Future<void> answer(WidgetTester tester, {bool right = true}) async {
    final gate = tester.state<GrownUpGateState>(find.byType(GrownUpGate));
    for (final d in (right ? '${gate.a * gate.b}' : '11').split('')) {
      await tester.tap(find.byKey(ValueKey('gate-$d')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  test('every pack has its picture, and a bigger one has more coins', () {
    for (final p in kGoldPacks) {
      expect(kDecorSheet, contains('d_${p.picture}'));
    }
    expect(kGoldPacks.map((p) => p.coins).toList(), [500, 1200, 3500]);
  });

  test('friends\' builds have no store', () {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    expect(scope.read(goldStoreProvider), isNull);
  });

  test('one order pays once, also after the app starts again', () async {
    for (var i = 0; i < 2; i++) {
      final scope = ProviderContainer();
      final portfolio = scope.read(portfolioProvider.notifier);
      await scope.read(goldOrdersProvider.notifier).payOut('A1', kGoldPacks.first, portfolio);
      await scope.read(goldOrdersProvider.notifier).payOut('A1', kGoldPacks.first, portfolio);
      expect(scope.read(portfolioProvider).currency, 500);
      scope.dispose();
    }
  });

  testWidgets('no store: nothing about buying shows', (tester) async {
    await open(tester, null);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
    await tester.tap(find.byKey(const ValueKey('shop-clothes_dino')));
    await tester.pumpAndSettle();
    expect(find.text('300 more coins to go'), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-get-coins')), findsNothing);
  });

  testWidgets('three wrong answers close the question; a right one opens the page', (tester) async {
    await open(tester, _Store());
    await tester.tap(find.byKey(const ValueKey('shop-coins')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await answer(tester, right: false);
    }
    expect(find.byType(GrownUpGate), findsNothing);
    expect(find.text('Get coins'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('shop-coins')));
    await tester.pumpAndSettle();
    await answer(tester);
    expect(find.text('€500'), findsOneWidget);
  });

  testWidgets('buying: paid gives the coins, closing the store or an error does not', (tester) async {
    final store = _Store(), scope = await open(tester, store);
    await tester.tap(find.byKey(const ValueKey('shop-coins')));
    await tester.pumpAndSettle();
    await answer(tester);
    store.next = const GoldResult.cancelled();
    await tester.tap(find.byKey(const ValueKey('gold-coins_1200')));
    await tester.pumpAndSettle();
    expect(scope.read(portfolioProvider).currency, 0);
    expect(find.textContaining('did not work'), findsNothing);
    store.next = const GoldResult.failed();
    await tester.tap(find.byKey(const ValueKey('gold-coins_1200')));
    await tester.pumpAndSettle();
    expect(scope.read(portfolioProvider).currency, 0);
    expect(find.textContaining('did not work'), findsOneWidget);
    store.next = const GoldResult.paid('B2');
    await tester.tap(find.byKey(const ValueKey('gold-coins_1200')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(scope.read(portfolioProvider).currency, 1200);
    expect(find.text('Thank you!'), findsOneWidget);
  });
}
