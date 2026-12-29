import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/people_sheet.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/person_maker.dart';
import 'package:namer_app/screens/shop_screen.dart';
import 'package:namer_app/shop/shop_controller.dart';
import 'package:namer_app/shop/shop_items.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/village/decorations.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'big_test_village.dart';
import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

// Mr. W's Shop: clothes on your own character, and things to put out on the
// grass of your village.

GlobeVillage _road([List<Placed> decor = const []]) => GlobeVillage(slot: 0, name: 'A', letters: {
      for (final (i, l) in 'CATALOGUES'.split('').indexed) 440 * kPlanetBoard + 245 + i: l,
    }, decor: decor);

void main() {
  setUpAll(loadAppFonts);
  TestWidgetsFlutterBinding.ensureInitialized();

  test('everything on sale is something the game can draw', () {
    for (final i in kShopItems) {
      expect(i.cost, greaterThan(0), reason: i.id);
      switch (i.kind) {
        case ShopKind.decor:
          expect(kDecorKinds, contains(i.part));
          expect(decorId(i.part), i.id);
        case ShopKind.wear:
          final names = switch (i.spot!) {
            WearSpot.clothes => kShopClothes,
            WearSpot.hat => kShopHats,
            WearSpot.glasses => kShopGlasses,
          };
          expect(names, contains(i.part));
          expect(kPersonParts.keys.where((k) => k.startsWith('${i.spot!.name}_${i.part}')), isNotEmpty, reason: i.id);
        case ShopKind.stock || ShopKind.unlock:
          break;
      }
    }
    // Nothing that was free is sold now.
    for (final free in [...kClothes.keys]) {
      expect(kShopClothes, isNot(contains(free)));
    }
    expect({for (final i in kShopItems) i.id}, hasLength(kShopItems.length));
    for (final what in kDecorKinds.keys) {
      expect(shopItemById(decorId(what)), isNotNull);
    }
  });

  test('a look with shop clothes on is kept', () {
    final look = const PersonLook().copyWith(clothes: 'dino', hat: 'space', glasses: 'heart');
    expect(PersonLook.parse(look.code), look);
  });

  group('buying', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('clothes once, benches as often as you like', () async {
      final scope = ProviderContainer();
      addTearDown(scope.dispose);
      final wallet = scope.read(portfolioProvider.notifier), shop = scope.read(shopProvider.notifier);
      await wallet.ready;
      wallet.addCurrency(500);
      expect(shop.buy(shopItemById('clothes_bee')!, wallet), isNull);
      expect(shop.buy(shopItemById('clothes_bee')!, wallet), ShopRefusal.alreadyOwned);
      expect(scope.read(shopProvider).worn(WearSpot.clothes), {'bee'});
      expect(scope.read(shopProvider).tile, kClassicTile); // clothes change no tiles
      expect(shop.buy(shopItemById('decor_bench')!, wallet), isNull);
      expect(shop.buy(shopItemById('decor_bench')!, wallet), isNull);
      expect(scope.read(shopProvider).heldOf('decor_bench'), 2);
      expect(scope.read(portfolioProvider).currency, 500 - 150 - 160);
      expect(shop.buy(shopItemById('decor_carousel')!, wallet), ShopRefusal.cantAfford);
    });
  });

  group('on the grass', () {
    test('the box holds what is bought and not standing', () {
      const out = <Placed>[(what: 'bench', cell: 4), (what: 'lamp', cell: 9)];
      expect(inTheBox('bench', 3, out), 2);
      expect(inTheBox('lamp', 1, out), 0);
      expect(inTheBox('pond', 0, out), 0);
    });

    test('a village keeps them, and carries them along when it moves', () {
      const decor = <Placed>[(what: 'bench', cell: 443 * kPlanetBoard + 250)];
      expect(decorFromJson(jsonDecode(jsonEncode(decorToJson(decor)))), decor);
      expect(decorFromJson(null), isEmpty);
      expect(decorFromJson([
        ['nonsense', 4]
      ]), isEmpty);
    });

    test('never on a word, a road or each other', () {
      final town = TinyTown.of(_road());
      for (final what in kDecorKinds.keys) {
        expect(town.hasRoom(what, 440 * kPlanetBoard + 249), isFalse, reason: what);
        final cell = town.roomNear(what, TinyTown.spot(443 * kPlanetBoard + 250));
        expect(cell, isNotNull, reason: what);
        final after = TinyTown.of(_road([(what: what, cell: cell!)]));
        expect(after.placed.single.what, what);
        expect(after.hasRoom(what, cell), isFalse, reason: what);
        expect(after.hasRoom(what, cell, except: 0), isTrue, reason: what);
      }
    });

    test('a word built over a piece puts it back in the box', () {
      expect(TinyTown.of(_road([(what: 'pond', cell: 440 * kPlanetBoard + 249)])).placed, isEmpty);
    });

    test('villagers come to every kind of them, and go home again', () {
      for (final what in kDecorKinds.keys) {
        final cell = TinyTown.of(_road()).roomNear(what, TinyTown.spot(443 * kPlanetBoard + 250))!;
        final town = TinyTown.of(_road([(what: what, cell: cell)]));
        final life = TownLife(town, [const TownFolk(id: 'v3', name: 'A')]), w = life.walkers.single;
        var came = false, back = false, at = 0;
        for (var t = 0.0; t < 900 && !back; t += 1 / 30) {
          life.tick(1 / 30);
          expect(w.at.dx.isFinite && w.at.dy.isFinite, isTrue);
          if (w.going >= 10000 && w.bubble != null) {
            came = true;
            at = w.going;
          }
          if (came && w.going != at) back = true;
        }
        expect(came, isTrue, reason: '$what: nobody came');
        expect(back, isTrue, reason: '$what: they never left');
      }
    });
  });

  testWidgets('try on, buy and take off in the shop', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    await tester.runAsync(() => scope.read(portfolioProvider.notifier).ready);
    scope.read(portfolioProvider.notifier).addCurrency(100);
    final me = scope.read(playersProvider).current;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(theme: buildWordlerTheme(), home: PersonMaker(player: me))));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('person-tab-hat')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('person-shop')), 80, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const ValueKey('person-shop')));
    await tester.pumpAndSettle();
    // Trying it on costs nothing and changes nothing.
    await tester.tap(find.byKey(const ValueKey('shop-hat_cat')));
    await tester.pumpAndSettle();
    expect(scope.read(playersProvider).current.person.hat, isNot('cat'));
    await tester.tap(find.byKey(const ValueKey('shop-buy')));
    await tester.pump(const Duration(milliseconds: 200));
    // No button yet, for a second quick tap to land on.
    expect(find.text("It's yours!"), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-off')), findsNothing);
    await tester.pumpAndSettle();
    expect(scope.read(playersProvider).current.person.hat, 'cat');
    expect(scope.read(portfolioProvider).currency, 40);
    expect(find.text('Take it off'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('shop-hat_bunny')));
    await tester.pumpAndSettle();
    expect(find.text('40 more coins to go'), findsOneWidget);
    // Back in the character screen it is on, and among the hats.
    await tester.pageBack().catchError((_) async => tester.state<NavigatorState>(find.byType(Navigator)).pop());
    await tester.pumpAndSettle();
    expect(find.byType(ShopScreen), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('person-cat-Cat ears')), -80,
        scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const ValueKey('person-cat-Cat ears')), findsOneWidget);
  });

  testWidgets('from the shop onto the grass', (tester) async {
    final letters = closeUpTestLetters();
    final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
    letters.forEach((k, v) => board[k] = v);
    SharedPreferences.setMockInitialValues({
      'infiniteEstateVillageSave': jsonEncode({
        'boardCells': board,
        'rackCells': 'ABCDERTSIN'.split(''),
        'pool': List<String>.filled(50, 'E'),
        'dealtLetters': [...letters.values, ...'ABCDERTSIN'.split('')],
        'lastCashedOutScore': 0,
        'discoveredWords': ['HOUSE', 'TOWER', 'FARM', 'MILL', 'GARDEN', 'BRIDGE', 'WELL', 'BARN', 'BOAT', 'KITE', 'SHELL'],
        'saveVersion': 6,
        'planetSlot': 0,
        'tidiedLoose': true,
        'everUsed': letters.keys.toList(),
        'bandsReached': [0, 1, 2, 3],
        'cleared': FogMap.empty().clearAround(letters.keys.toList(), radius: 5).toBase64(),
      }),
    });
    await skipHomeIntro();
    await tester.runAsync(GlobeArt.load);
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ProviderContainer(overrides: [wordCheckProvider.overrideWithValue((w) async => true)]);
    addTearDown(scope.dispose);
    await tester.runAsync(() => scope.read(portfolioProvider.notifier).ready);
    scope.read(portfolioProvider.notifier).addCurrency(200);
    Future<void> settle([int n = 30]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await settle();
    }

    Future<List<Placed>> saved() async => (await tester.runAsync(() => VillageSaveController().load()))!.decor;

    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope, child: MaterialApp(theme: buildWordlerTheme(), home: const ShopScreen())));
    await settle(5);
    await tap('shop-tab-village');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('shop-decor_bench')), 60, scrollable: find.byType(Scrollable).last);
    await settle(5);
    await tap('shop-decor_bench');
    await tap('shop-buy');
    expect(find.byKey(const ValueKey('shop-buy')), findsNothing, reason: 'the first one goes out first');
    await tap('shop-place');
    for (var i = 0; i < 9; i++) {
      final ok = find.text('Hooray!').evaluate().isNotEmpty ? find.text('Hooray!') : find.text('Collect');
      if (ok.evaluate().isEmpty) break;
      await tester.tap(ok.last);
      await settle(40);
    }
    expect(find.byKey(const ValueKey('place-here')), findsOneWidget);
    expect(find.text('Tap where your garden bench should go'), findsOneWidget);
    await tap('place-here');
    expect(find.byKey(const ValueKey('place-here')), findsNothing);
    final first = await saved();
    expect(first.single.what, 'bench');
    expect(tester.takeException(), isNull);

    // Out of the box now, so the shop offers another one.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();
    expect(find.byKey(const ValueKey('shop-place')), findsNothing);
    expect(find.text('Get another for 80'), findsOneWidget);
  });
}
