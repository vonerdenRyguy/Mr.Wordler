// A save made before the village has read its words must not say that nothing
// is built (seen on the A53, 2026-12-24: Me showed 0 of 4 on the Shore).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;
import 'package:namer_app/portfolio/portfolio_controller.dart';

const _key = 'infiniteEstateVillageSave';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('saving before the words are read keeps what stood', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
    final home = harborCell(0);
    for (var i = 0; i < 3; i++) {
      board[home + i] = 'HUT'[i];
    }
    final save = VillageSaveData(
      boardCells: board,
      rackCells: 'ABCDEFGHIL'.split(''),
      pool: List.filled(200, 'A'),
      dealtLetters: const [],
      lastCashedOutScore: 0,
      discoveredWords: const {'HUT'},
      standing: const {'HUT'},
      cleared: FogMap.empty().clearAround([home], radius: 10).toBase64(),
      tidiedLoose: true,
      joinRule: true,
      starDone: true,
    );
    SharedPreferences.setMockInitialValues({_key: jsonEncode(save.toJson())});
    await skipHomeIntro();

    // The word list never answers, like a slow phone just after opening.
    final never = Completer<bool>();
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) => never.future)],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My village'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.getString(_key);
    await tester.tap(find.byKey(const ValueKey('swap-letters')));
    await tester.pumpAndSettle();
    final after = prefs.getString(_key)!;
    expect(after, isNot(before), reason: 'a swap saves');
    expect((jsonDecode(after) as Map)['standing'], ['HUT']);

    // Saved, so leaving and coming back doesn't bring it back early.
    expect((jsonDecode(after) as Map)['swapUses'], hasLength(1));

    // The free Swap is used: the next one costs coins, with no question first.
    List<dynamic> rack() => (jsonDecode(prefs.getString(_key)!) as Map)['rackCells'] as List;
    final app = ProviderScope.containerOf(tester.element(find.byType(MyApp)));
    app.read(portfolioProvider.notifier).addCurrency(20);
    await tester.pumpAndSettle();
    final coins = app.read(portfolioProvider).currency;
    final letters = rack();
    await tester.tap(find.byKey(const ValueKey('swap-letters')));
    await tester.pumpAndSettle();
    expect(app.read(portfolioProvider).currency, coins - 5);
    expect(rack(), isNot(letters));

    // Short of coins: nothing changes, and it says why.
    app.read(portfolioProvider.notifier).spendCurrency(coins - 5 - 3);
    await tester.pumpAndSettle();
    final kept = rack();
    await tester.tap(find.byKey(const ValueKey('swap-letters')));
    await tester.pumpAndSettle();
    expect(find.text("You can't swap yet. It costs 5 coins and you have 3."), findsOneWidget);
    expect(app.read(portfolioProvider).currency, 3);
    expect(rack(), kept);
  });
}
