// spec-27: Duck Pond on its own with Mr. W: the card, picking, the reveal,
// coins, saving, fitting the screen.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/duck_pond.dart';
import 'package:namer_app/fair/duck_pond_screen.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

const _pond = Pond(
  letters: 'STOREPAN',
  everyday: ['STORE', 'SNAP', 'ROPE', 'NOTE', 'PAST', 'POST', 'PEAR', 'SPORE', 'TAPERS'],
);

const _list = {
  'store', 'snap', 'rope', 'note', 'past', 'post', 'pear', 'spore', 'tapers', 'tap', 'pan', 'ore', //
};

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pumpFair(WidgetTester tester, Map<String, Object> saved,
      {Size size = const Size(411, 891), Widget home = const FairScreen(), int ponds = 1}) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pondsProvider.overrideWith((ref) async => [for (var i = 0; i < ponds; i++) _pond]),
        pondWordsProvider.overrideWith((ref) async => _list),
        definitionServiceProvider.overrideWithValue(DefinitionService(
          localMeanings: () async => const {'store': 'A shop.', 'snap': 'A quick, sharp sound.', 'rope': 'Thick cord.'},
        )),
      ],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<void> openPond(WidgetTester tester) async {
    await openTent(tester, 'pond', 'pond-open');
    await tester.ensureVisible(find.byKey(const ValueKey('pond-open')));
    await tester.tap(find.byKey(const ValueKey('pond-open')));
    await tester.pumpAndSettle();
  }

  /// Taps the ducks that spell [word] (the first unused duck for each letter).
  Future<void> spell(WidgetTester tester, String word) async {
    final used = <int>[];
    for (final c in word.split('')) {
      final i = [for (var k = 0; k < _pond.letters.length; k++) k].firstWhere((k) => _pond.letters[k] == c && !used.contains(k));
      used.add(i);
      await tester.tap(find.byKey(ValueKey('duck-$i')));
      await tester.pump();
    }
  }

  Future<void> keep(WidgetTester tester, String word) async {
    await spell(tester, word);
    await tester.tap(find.byKey(const ValueKey('pond-keep')));
    await tester.pumpAndSettle();
  }

  Finder scroll() => find.byKey(const ValueKey('pond-scroll'));
  double extent(WidgetTester tester) => tester.state<ScrollableState>(find.descendant(of: scroll(), matching: find.byType(Scrollable))).position.maxScrollExtent;

  testWidgets('the card and red number, picking, refusals, three words, the reveal and coins', (tester) async {
    final container = await pumpFair(tester, {});
    expect(find.text('Duck Pond'), findsOneWidget);
    await lookAt(tester, 'pond');
    expect(onSheet("Today's pond is ready."), findsOneWidget);
    expect(container.read(pondWaitingProvider), 1);
    await openPond(tester);
    expect(find.byType(DuckPondScreen), findsOneWidget);

    // Two ducks: too short. Not a word. A repeat.
    await spell(tester, 'ST');
    expect(find.byKey(const ValueKey('pond-keep')), findsOneWidget);
    expect(tester.widget<ChunkyButton>(find.byKey(const ValueKey('pond-keep'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('pond-clear')));
    await tester.pump();
    await spell(tester, 'TSR');
    await tester.tap(find.byKey(const ValueKey('pond-keep')));
    await tester.pump();
    expect(find.text("That isn't a word we know. Try other ducks."), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pond-clear')));
    await tester.pump();

    expect(find.textContaining('words or so to find'), findsOneWidget);
    await keep(tester, 'STORE');
    expect(find.text('STORE kept. 2 to go.'), findsOneWidget);
    expect(find.text('★★'), findsOneWidget, reason: 'a 5-letter word is 2 stars for a Wordsmith');
    await spell(tester, 'STORE');
    await tester.tap(find.byKey(const ValueKey('pond-keep')));
    await tester.pump();
    expect(find.text('You kept STORE already.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pond-clear')));
    await tester.pump();

    // Hint twice: the meaning of a word not kept, then its first duck glows.
    await tester.tap(find.byKey(const ValueKey('pond-hint')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hint:'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pond-hint')));
    await tester.pumpAndSettle();
    expect(find.text('Look at the glowing duck.'), findsOneWidget);

    await keep(tester, 'SNAP');
    expect(tester.widget<ChunkyButton>(find.byKey(const ValueKey('pond-done'))).onPressed, isNull);
    await keep(tester, 'ROPE');
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('pond-done')));
    await tester.pumpAndSettle();

    expect(find.text('Mr. W has picked!'), findsOneWidget);
    expect(find.byKey(const ValueKey('pond-card-$_mrw')), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + 10);
    final fair = container.read(fairProvider);
    expect(fair.pond!.done, isTrue);
    expect(fair.pond!.kept, ['STORE', 'SNAP', 'ROPE']);
    expect(container.read(pondWaitingProvider), 0);

    // A word's meaning.
    await tester.tap(find.byKey(const ValueKey('chip-STORE')).first);
    await tester.pumpAndSettle();
    expect(find.text('A shop.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Back at the fair: its line, and the same reveal again, paid once.
    await tester.tap(find.byKey(const ValueKey('pond-back')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'pond');
    expect(find.text('See the pond'), findsOneWidget);
    await openTent(tester, 'pond', 'pond-open');
    await tester.tap(find.byKey(const ValueKey('pond-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pond-headline')), findsOneWidget);
    expect(find.text('+10 coins'), findsNothing);
    expect(container.read(portfolioProvider).currency, before + 10);
  });

  testWidgets('leaving halfway keeps the word and the kept chips', (tester) async {
    await pumpFair(tester, {});
    await openPond(tester);
    await keep(tester, 'STORE');
    await spell(tester, 'SN');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await openPond(tester);
    expect(find.byKey(const ValueKey('word-tile-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('word-tile-2')), findsNothing);
    expect(find.text('STORE'), findsOneWidget);
    // A kept chip goes back to be the word.
    await tester.tap(find.byKey(const ValueKey('kept-0')));
    await tester.pump();
    expect(find.byKey(const ValueKey('word-tile-4')), findsOneWidget);
  });

  testWidgets('a new day starts fresh; an old save still loads', (tester) async {
    final container = await pumpFair(tester, {
      'fairData': '{"mrW":[],"claimed":[],"coinsDay":"","coinsCount":0,'
          '"pond":{"day":-5,"word":"","kept":["STORE"],"done":true}}',
    });
    expect(container.read(fairProvider).pond!.done, isTrue);
    expect(container.read(pondWaitingProvider), 1, reason: 'yesterday\'s pond does not count');
    await openPond(tester);
    expect(find.text('YOUR WORD'), findsOneWidget);
    expect(container.read(fairProvider).pond!.day, pondDayNumber(DateTime.now()));
    expect(container.read(fairProvider).pond!.kept, isEmpty);
  });

  testWidgets('another pond with Mr. W pays 5 inside the three a day', (tester) async {
    final container = await pumpFair(tester, {}, home: const DuckPondScreen(extra: true), ponds: 2);
    await tester.pumpAndSettle();
    await keep(tester, 'STORE');
    await keep(tester, 'SNAP');
    await keep(tester, 'ROPE');
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('pond-done')));
    await tester.pumpAndSettle();
    expect(find.text('+5 coins'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + 5);
    expect(container.read(fairProvider).coinsCount, 1);
    expect(container.read(fairProvider).pond, isNull, reason: "today's pond is untouched");
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('the pick page and the reveal fit one screen at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpFair(tester, {}, size: size);
      await openPond(tester);
      expect(tester.takeException(), isNull);
      expect(extent(tester), 0, reason: 'pick page scrolls');
      await keep(tester, 'STORE');
      await keep(tester, 'SNAP');
      await keep(tester, 'ROPE');
      await tester.tap(find.byKey(const ValueKey('pond-done')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(extent(tester), 0, reason: 'reveal scrolls');
    });
  }
}

const _mrw = '_mrw';
