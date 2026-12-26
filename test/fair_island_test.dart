// spec-37: the Letter Fair island is the menu.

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
import 'package:namer_app/tips/first_tips.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  Future<void> pump(WidgetTester tester) async {
    tugPhone(tester);
    SharedPreferences.setMockInitialValues({});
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

  testWidgets('seven flags on the picture, the three prize tickets, no card stack', (tester) async {
    await pump(tester);
    for (final id in ['bridge', 'tug', 'pond', 'post', 'skelter', 'balloon', 'bottle']) {
      expect(find.byKey(ValueKey('flag-$id')), findsOneWidget, reason: id);
    }
    expect(find.byKey(const ValueKey('fair-tickets')), findsOneWidget);
    // The daily games show a gold star until played.
    expect(find.byKey(const ValueKey('flag-star')), findsNWidgets(2));
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsNothing, reason: 'buttons live in the sheet');
  });

  testWidgets('a flag opens one sheet with how to play, the prize line and the buttons', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('flag-tug')));
    await tester.pumpAndSettle();
    expect(find.byType(FairGameSheet), findsOneWidget);
    expect(find.textContaining('1. You both get the same 7 letters.'), findsOneWidget);
    expect(find.textContaining('10 coins, or 5 with Mr. W'), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-start-mrw')), findsOneWidget);

    // Once played, the steps wait behind the question mark.
    await tester.tap(find.byKey(const ValueKey('fair-how-to')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1. You both'), findsNothing);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    await recordFairPlay(FairGame.tug);
    await tester.tap(find.byKey(const ValueKey('flag-tug')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1. You both'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('fair-how-to')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1. You both'), findsOneWidget);
  });

  testWidgets('Quick bridge with Mr. W starts a 4-letter bridge from the sheet', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('flag-bridge')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bridge-quick')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bridge-quick')));
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
  });

  testWidgets('Mr. W greets a first visit once, as a first tip', (tester) async {
    tugPhone(tester);
    SharedPreferences.setMockInitialValues({});
    resetFirstTipTimer();
    Widget app() => ProviderScope(
          overrides: [
            firstTipsOnProvider.overrideWithValue(true),
            tugRulesProvider.overrideWith((ref) async => tugRules),
            bridgeRulesProvider.overrideWith((ref) async => BridgeRules(BridgeWords(['CATS']))),
            definitionServiceProvider.overrideWithValue(tugMeanings),
          ],
          child: const MaterialApp(home: FairScreen()),
        );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsOneWidget);
    expect(find.text('The Letter Fair'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('first-tip-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
    expect((await SharedPreferences.getInstance()).getStringList('firstTipsSeen'), contains('fair'));

    resetFirstTipTimer();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
  });

  test('the picture fills a phone and never crops a wide box', () {
    final phone = islandRect(const Size(411, 891));
    expect(phone.top, 0);
    expect(phone.width, greaterThanOrEqualTo(411 - 1));
    final wide = islandRect(const Size(800, 600));
    expect(wide.height, 600);
    for (final p in kFlagPlaces.values) {
      expect(wide.top + p.fy * wide.height, lessThan(600));
    }
  });
}
