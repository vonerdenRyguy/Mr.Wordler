// spec-25b: Tug of Words in the Letter Fair.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _seats = [('p1', 'Me', WordLevel.wordsmith), ('', 'Mr. W', WordLevel.wordsmith)];

void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved) async {
    tugPhone(tester);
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
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  testWidgets('the Tug of Words card starts a match with Mr. W, then lists it', (tester) async {
    final container = await pump(tester, {});
    expect(find.text('Tug of Words'), findsOneWidget);
    expect(find.text('Word Bridge'), findsOneWidget);
    await lookAt(tester, 'tug');
    expect(find.text('Race the clock: your words pull the rope.'), findsOneWidget);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    await openTent(tester, 'tug', 'tug-start-mrw');
    await tester.ensureVisible(find.byKey(const ValueKey('tug-start-mrw')));
    await tester.tap(find.byKey(const ValueKey('tug-start-mrw')));
    await tester.pumpAndSettle();
    expect(find.byType(TugScreen), findsOneWidget);
    expect(find.text('Your round: 60 seconds'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await tester.pumpAndSettle();
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Tug with Mr. W · your round'), findsOneWidget);
    await lookAt(tester, 'tug');
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsNothing, reason: 'one match with Mr. W at a time');
    await lookAt(tester, 'bridge');
    expect(find.byKey(const ValueKey('fair-start-mrw')), findsOneWidget);
    expect(container.read(fairWaitingGamesProvider).length, 0, reason: 'started, not played');
    // Open it again from the list.
    await tester.tapAt(const Offset(4, 4)); // close the sheet
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Play').first);
    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tug-start')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finished match not yet collected opens its end and pays once', (tester) async {
    final done = tugGame('tw1',
        seats: _seats,
        one: const [TugPlay(5, 'TRAIN', 2)],
        two: const [TugPlay(6, 'AT', 1)],
        done0: true,
        done1: true);
    final container = await pump(tester, {
      'fairData': jsonEncode(FairData(mrWTugs: [done]).toJson()),
    });
    expect(find.byType(TugScreen), findsOneWidget);
    expect(find.text('You won this one!'), findsOneWidget);
    expect(find.text('+5 coins for you.'), findsOneWidget);
    await container.read(portfolioProvider.notifier).ready;
    final coins = container.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await tester.pumpAndSettle();
    expect(find.byType(TugScreen), findsNothing);
    expect(container.read(portfolioProvider).currency, coins);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('six games in all: no more can be started', (tester) async {
    final bridge = FairBridge(id: 'w1', game: const BridgeGame(length: 4, hands: [['C'], ['A']]));
    await pump(tester, {
      'fairData': jsonEncode(FairData(mrW: [bridge], mrWTugs: [tugGame('tw1', seats: _seats, two: const [], done1: true)]).toJson()),
      'fairPhoneData': jsonEncode([
        for (var i = 2; i <= 5; i++)
          PhoneBridge(id: 'f$i', seats: ['p1', 'p$i'], game: const BridgeGame(length: 4, hands: [['C'], ['A']])).toJson(),
      ]),
      'playersData': jsonEncode({
        'players': [
          for (var i = 1; i <= 6; i++) {'id': 'p$i', 'name': 'P$i', 'colorIndex': i - 1},
        ],
        'currentId': 'p1',
        'nextNumber': 7,
      }),
    });
    await tester.pumpAndSettle();
    await lookAt(tester, 'bridge');
    expect(find.text('Six games going. Finish one to start another.'), findsOneWidget);
    await lookAt(tester, 'tug');
    expect(find.text('Six games going. Finish one to start another.'), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-start')), findsNothing);
    expect(find.byKey(const ValueKey('fair-start')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a turn-based match saved before is left out and the fair still opens', (tester) async {
    await pump(tester, {
      'fairData': jsonEncode({
        'mrW': [],
        'claimed': [],
        'coinsDay': '',
        'coinsCount': 0,
        'bridgesBuilt': 1,
        'mrWTugs': [
          {
            'id': 'tw0',
            'seats': [
              {'id': 'p1', 'name': 'Me', 'color': 0, 'level': 'wordsmith'},
              {'id': '', 'name': 'Mr. W', 'color': 1, 'level': 'wordsmith'},
            ],
            'hands': ['TRAINES', 'CATOXSU'],
            'marker': 0,
            'turn': 0,
            'moves': [],
          },
        ],
      }),
    });
    expect(find.text('Letter Fair'), findsOneWidget);
    expect(find.textContaining('Tug with'), findsNothing);
    await lookAt(tester, 'tug');
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
