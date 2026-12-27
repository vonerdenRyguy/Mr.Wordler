// The carnival raft is the menu.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/fair/fair_island.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/fair/word_bridge_screen.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/fair/big_balloon.dart';
import 'package:namer_app/fair/duck_pond.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  Future<void> tapCard(WidgetTester tester) => tester
      .tapAt(tester.getTopLeft(find.byKey(const ValueKey('fair-card-tug'))) + const Offset(24, 24));

  Future<void> pump(WidgetTester tester,
      [Map<String, Object> saved = const {}, Size size = const Size(411, 891)]) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        bridgeRulesProvider.overrideWith((ref) async => BridgeRules(BridgeWords(['CATS']))),
        definitionServiceProvider.overrideWithValue(tugMeanings),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('two cards, the three prize tickets, and nothing of the hidden games', (tester) async {
    await pump(tester);
    expect(find.byType(FairCard), findsNWidgets(2));
    for (final id in ['tug', 'skelter']) {
      expect(find.byKey(ValueKey('fair-card-$id')), findsOneWidget, reason: id);
    }
    for (final g in FairGame.values.where((g) => !g.isOpen)) {
      expect(find.text(g.title), findsNothing, reason: g.title);
    }
    expect(find.byKey(const ValueKey('fair-tickets')), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsNothing, reason: 'nothing to choose');
  });

  testWidgets('one tap plays: the button, the card, and the tent on the raft', (tester) async {
    for (final tap in <Future<void> Function()>[
      () => tester.tap(find.byKey(const ValueKey('fair-play-tug'))),
      () => tapCard(tester),
      () => tester.tapAt(tester.getBottomRight(find.byKey(const ValueKey('raft-tug'))) - const Offset(20, 20)),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await tap();
      await tester.pumpAndSettle();
      expect(find.byType(FairGameSheet), findsNothing);
      expect(find.byType(TugScreen), findsOneWidget);
    }
  });

  testWidgets('hidden games: only what is still going shows and counts', (tester) async {
    final now = DateTime.now();
    ProviderContainer box() => ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    await pump(tester);
    expect(box().read(fairLeftoversProvider), isEmpty);
    expect(box().read(fairWaitingProvider), 0, reason: 'nothing is waiting yet');

    // A pond begun today, a balloon with a link on it and an unopened bottle.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, {
      'fairData': jsonEncode({
        'pond': {'day': pondDayNumber(now), 'kept': ['CAT']},
        'mrWBalloon': {
          'id': 'b1',
          'number': 1,
          'weekKey': weekKeyOf(now),
          'theme': 'animals',
          'goal': 8,
          'links': [
            {'word': 'CAT', 'by': 'p1', 'bags': 1, 'day': '2026-01-01'},
          ],
        },
      }),
    });
    expect(box().read(fairLeftoversProvider), {FairGame.pond, FairGame.balloon});
    expect(find.byKey(const ValueKey('left-pond')), findsOneWidget);
    expect(find.byKey(const ValueKey('left-balloon')), findsOneWidget);
    expect(find.byKey(const ValueKey('left-bottle')), findsNothing);
    expect(box().read(fairWaitingProvider), 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new balloon nobody has added to stays hidden', (tester) async {
    await pump(tester, {
      'fairData': jsonEncode({
        'mrWBalloon': {
          'id': 'b2',
          'number': 2,
          'weekKey': weekKeyOf(DateTime.now()),
          'theme': 'animals',
          'goal': 8,
          'links': [
            {'word': 'CAT', 'by': 'p1', 'bags': 0, 'day': '2026-01-01'},
          ],
        },
      }),
    });
    expect(find.byKey(const ValueKey('left-balloon')), findsNothing);
  });

  testWidgets('a bridge already going can be finished', (tester) async {
    const game = BridgeGame(length: 4, hands: [
      ['C', 'A', 'X', 'Q', 'Z'],
      ['T', 'S', 'O', 'E', 'R'],
    ]);
    await pump(tester, {
      'fairData': jsonEncode(const FairData(mrW: [FairBridge(id: 'w1', game: game)]).toJson()),
    });
    expect(find.textContaining('Bridge with Mr. W'), findsOneWidget);
    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
  });

  test('a hidden game has no home building; the open ones do', () {
    expect(fairGameAt('FORT'), FairGame.tug);
    expect(fairGameAt('TOWER'), FairGame.slide);
    expect(fairGameAt('DOCK'), isNull);
  });

  for (final (size, text) in [(const Size(360, 640), 1.0), (const Size(360, 640), 1.7), (const Size(411, 891), 2.0)]) {
    testWidgets('fits at ${size.width}x${size.height}, text $text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, {}, size);
      expect(tester.takeException(), isNull);
    });
  }
}
