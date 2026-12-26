// Bridge jumps to found landmarks and shrines; the chip row (with the
// villagers chip) still fits two rows at text size 1.15 on the Samsung.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/ui/letter_bag.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart' show skipHomeIntro;
import 'widget_test.dart' show loadAppFonts;

const _size = 500;
const _mid = _size ~/ 2;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('Bridge lists found shrines and landmarks; the top bar is one row at 1.15', (tester) async {
    final map = IslandMap(seed: VillageSaveData.kDefaultMapSeed, homes: const [InfiniteEstateScreen.homeIndex]);
    final shrine = map.specials.firstWhere((s) => s.kind == SpecialKind.shrine);
    final oak = map.specials.firstWhere((s) => s.landmark == LandmarkKind.giantOak);
    final board = List<String?>.filled(_size * _size, null);
    'BRIDGE'.split('').asMap().forEach((i, l) => board[(_mid + 3) * _size + _mid - 3 + i] = l);
    'TOWER'.split('').asMap().forEach((i, l) => board[(_mid + 8) * _size + _mid - 3 + i] = l);
    'WELL'.split('').asMap().forEach((i, l) => board[(_mid - 3) * _size + _mid - 3 + i] = l);
    SharedPreferences.setMockInitialValues({
      'infiniteEstateVillageSave': jsonEncode({
        'boardCells': board,
        'rackCells': List<String>.filled(10, 'E'),
        'pool': List<String>.filled(50, 'E'),
        'dealtLetters': List<String>.filled(30, 'E'),
        // Well under what these three words score: there is growth to pay for.
        'lastCashedOutScore': -100,
        'discoveredWords': ['BRIDGE', 'WELL', 'TOWER'],
        'saveVersion': 4,
        'cleared': '',
        'foundSpecials': [shrine.id, oak.id],
        'villagers': [
          {'id': 'v0', 'name': 'Pip', 'cell': map.villagers.first.cell, 'hearts': 1, 'granted': 1, 'movedInWord': 'WELL', 'nextWishOn': '2999-01-01'},
        ],
      }),
    });
    tester.view.physicalSize = const Size(384, 854);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => {'BRIDGE', 'WELL', 'TOWER'}.contains(w.toUpperCase())),
        wordsOfTheDayProvider.overrideWith((ref) async => const []),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    // Building moments (Well, Bridge) may be open; close them.
    for (var i = 0; i < 5 && find.text('Hooray!').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Hooray!'));
      await tester.pumpAndSettle();
    }

    // One row of buttons (Ryan, 2026-12-25), and the board right under it.
    final row = [
      for (final k in ['words-planet', 'swap-letters', 'letter-bag']) find.byKey(ValueKey(k)),
    ];
    for (final b in row) {
      expect(tester.getCenter(b).dy, closeTo(tester.getCenter(row.last).dy, 6));
    }
    expect(tester.getTopLeft(find.byType(GridBoardView)).dy, lessThan(tester.getBottomLeft(row.last).dy + 16));
    // No back arrow; the buttons share the row evenly (Ryan, 2026-12-26).
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    for (final b in row) {
      expect(tester.getSize(b).width, closeTo(tester.getSize(row.last).width, 1));
    }
    expect(find.text('1/20'), findsNothing);
    expect(tester.takeException(), isNull);

    // The Bridge's own card -> found places.
    await tester.tap(find.byWidgetPredicate((w) => w is LetterTile && w.isBoard && w.letter == 'G'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jump to a place'));
    await tester.pumpAndSettle();
    expect(find.text('Bridge: jump to...'), findsOneWidget);
    expect(find.text(shrine.shrine!.displayName), findsOneWidget);
    expect(find.text('Giant Oak'), findsOneWidget);
    await tester.tap(find.text('Giant Oak'));
    await tester.pumpAndSettle();
    expect(find.text('Bridge: jump to...'), findsNothing);
    expect(tester.takeException(), isNull);

    // The phone's own Back closes an open bag first and stays here.
    await tester.tap(find.byKey(const ValueKey('letter-bag')));
    await tester.pumpAndSettle();
    expect(find.byType(LetterBagTray), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LetterBagTray), findsNothing);
    expect(find.byKey(const ValueKey('letter-bag')), findsOneWidget);

    // The next one leaves, and pays for growth just like the arrow does.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('letter-bag')), findsNothing);
    expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString('infiniteEstateVillageSave')!) as Map;
    expect(saved['lastCashedOutScore'], greaterThan(-100));
    expect(saved['lastCashedOutScore'] % 20, 0, reason: 'points short of a whole coin count next time');
  });
}
