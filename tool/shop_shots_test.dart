import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/people/person_view.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/shop_screen.dart';
import 'package:namer_app/shop/gold_store.dart';
import 'package:namer_app/ui/grown_up_gate.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/big_test_village.dart';
import '../test/home_test_helpers.dart';
import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Mr. W's Shop, shelf by shelf: build/shots/shop-*.png
//   flutter test tool/shop_shots_test.dart

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    PeopleArt.enabled = true;
  });

  for (final (name, size, text, tab, taps, coins) in <(String, Size, double, String, List<String>, int)>[
    ('open', const Size(411, 891), 1.15, 'clothes', [], 260),
    ('dear', const Size(411, 891), 1.15, 'clothes', ['shop-clothes_space'], 260),
    ('dino', const Size(411, 891), 1.15, 'clothes', ['shop-clothes_dino'], 260),
    ('bought', const Size(411, 891), 1.15, 'clothes', ['shop-clothes_bee', 'shop-buy'], 260),
    ('penguin', const Size(411, 891), 1.15, 'clothes', ['shop-clothes_penguin'], 900),
    ('wizard', const Size(411, 891), 1.15, 'clothes', ['shop-clothes_wizard'], 260),
    ('duck', const Size(411, 891), 1.15, 'hats', ['shop-hat_duck'], 260),
    ('propeller', const Size(411, 891), 1.15, 'hats', ['shop-hat_propeller'], 260),
    ('viking', const Size(411, 891), 1.15, 'hats', ['shop-hat_viking'], 460),
    ('treehouse', const Size(411, 891), 1.15, 'village', ['shop-decor_treehouse'], 460),
    ('hats', const Size(411, 891), 1.15, 'hats', ['shop-hat_unicorn'], 460),
    ('village', const Size(411, 891), 1.15, 'village', ['shop-decor_fountain'], 460),
    ('place', const Size(411, 891), 1.15, 'village', ['shop-decor_bench', 'shop-buy'], 460),
    ('more', const Size(411, 891), 1.15, 'more', ['shop-tile_mint'], 460),
    ('freeze', const Size(411, 891), 1.15, 'more', ['shop-streak_freeze'], 460),
    ('little', const Size(360, 640), 1.7, 'village', ['shop-decor_bench', 'shop-buy'], 460),
  ]) {
    testWidgets('shop $name', (tester) async {
      SharedPreferences.setMockInitialValues({
        'seenFirstTips': ['shop'],
        'familyPlayers': jsonEncode({}),
      });
      tester.view.physicalSize = size * 2.5;
      tester.view.devicePixelRatio = 2.5;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(GlobeArt.load);
      final key = GlobalKey();
      final scope = ProviderContainer();
      addTearDown(scope.dispose);
      await tester.runAsync(() => scope.read(portfolioProvider.notifier).ready);
      scope.read(portfolioProvider.notifier).addCurrency(coins);
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: const ShopScreen()),
        ),
      ));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
          await tester.pump(const Duration(milliseconds: 120));
        }
      }

      await settle();
      await tester.tap(find.byKey(ValueKey('shop-tab-$tab')), warnIfMissed: false);
      await settle();
      for (final t in taps) {
        if (!t.endsWith('buy')) {
          await tester.scrollUntilVisible(find.byKey(ValueKey(t)), 60, scrollable: find.byType(Scrollable).last);
          await settle();
        }
        await tester.tap(find.byKey(ValueKey(t)));
        await settle();
        // ("It's yours!" stays in the picture of the bee costume.)
        if (t == 'shop-buy' && name != 'bought') await settle();
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/shop-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }

  // Get coins (gold_screen.dart): the grown-ups' question, and the page.
  for (final (name, size, text) in const [('gold', Size(411, 891), 1.15), ('gold-little', Size(360, 640), 1.7)]) {
    testWidgets('shop $name', (tester) async {
      SharedPreferences.setMockInitialValues({'seenFirstTips': ['shop']});
      tester.view.physicalSize = size * 2.5;
      tester.view.devicePixelRatio = 2.5;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(GlobeArt.load);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [goldStoreProvider.overrideWithValue(PretendGoldStore())],
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: const ShopScreen()),
        ),
      ));
      await tester.pumpAndSettle();
      Future<void> save(String as) async {
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/shop-$as.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      }

      await tester.tap(find.byKey(const ValueKey('shop-clothes_dino')));
      await tester.pumpAndSettle();
      await save('$name-0');
      await tester.tap(find.byKey(const ValueKey('shop-coins')));
      await tester.pumpAndSettle();
      await save('$name-1');
      final gate = tester.state<GrownUpGateState>(find.byType(GrownUpGate));
      for (final d in '${gate.a * gate.b}'.split('')) {
        await tester.tap(find.byKey(ValueKey('gate-$d')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await save('$name-2');
      await tester.tap(find.byKey(const ValueKey('gold-coins_500')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await save('$name-3');
    });
  }

  // From the shop onto the grass: build/shots/shop-put*.png
  testWidgets('shop putting out', (tester) async {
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
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final scope = ProviderContainer(overrides: [wordCheckProvider.overrideWithValue((w) async => true)]);
    addTearDown(scope.dispose);
    await tester.runAsync(() => scope.read(portfolioProvider.notifier).ready);
    scope.read(portfolioProvider.notifier).addCurrency(600);
    final key = GlobalKey();
    Future<void> settle([int n = 30]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    var n = 0;
    Future<void> shot() => tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/shop-put${n++}.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
    Future<void> tap(String key) async {
      if (find.byKey(ValueKey(key)).evaluate().isEmpty) return debugPrint('NOT THERE: $key');
      await tester.tap(find.byKey(ValueKey(key)));
      await settle();
    }

    await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: UncontrolledProviderScope(
            container: scope,
            child: MaterialApp(
                debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: const ShopScreen()))));
    await settle(5);
    await tap('shop-tab-village');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('shop-decor_fountain')), 60,
        scrollable: find.byType(Scrollable).last);
    await settle(5);
    await tap('shop-decor_fountain');
    await tap('shop-buy');
    await tap('shop-place');
    for (var i = 0; i < 9; i++) {
      final ok = find.text('Hooray!').evaluate().isNotEmpty ? find.text('Hooray!') : find.text('Collect');
      if (ok.evaluate().isEmpty) break;
      await tester.tap(ok.last);
      await settle(40);
    }
    await shot();
    await settle(40);
    await shot();
    await tester.tapAt(const Offset(120, 560));
    await settle(10);
    await shot();
    await tester.tapAt(const Offset(30, 700));
    await settle(10);
    await shot();
    await tap('place-here');
    await shot();
    await tester.tapAt(const Offset(40, 650));
    await settle(10);
    await shot();
    if (find.text('Put away').evaluate().isEmpty) return;
    await tester.tap(find.text('Put away'));
    await settle(60);
    await shot();
  });
}
