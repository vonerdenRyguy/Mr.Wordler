// spec-28 commit 3: Helter Skelter on its own with Mr. W: the card, a step, the
// end, coins, saving, fitting the screen.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/fair/skelter_screen.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

SkelterData _data() => SkelterData(
      graphs: {
        3: SkelterGraph(letters: 3, everyday: ['CAT', 'COT', 'DOT', 'DOG', 'CAB'], all: ['CAT', 'COT', 'DOT', 'DOG', 'CAB', 'COG']),
        4: SkelterGraph(letters: 4, everyday: ['BARN', 'BORN', 'CORN', 'COIN'], all: ['BARN', 'BORN', 'CORN', 'COIN']),
      },
      ends: {
        3: ['CAT', 'DOG'],
        4: ['BARN', 'COIN'],
      },
    );

String _slide({
  String id = 't1',
  String top = 'CAT',
  String bottom = 'DOG',
  int par = 3,
  List<(String, String)> steps = const [],
}) =>
    jsonEncode({
      'id': id,
      'top': top,
      'bottom': bottom,
      'letters': top.length,
      'par': par,
      'steps': [
        for (var i = 0; i < steps.length; i++) {'word': steps[i].$1, 'by': steps[i].$2, 'at': 1000 + i},
      ],
      'done': steps.isNotEmpty && steps.last.$1 == bottom,
    });

Map<String, Object> _saved({String? slide, List<String> seen = const [], Map<String, Object> more = const {}}) => {
      'fairData': jsonEncode({
        if (slide != null) 'mrWSlide': jsonDecode(slide),
        'slidesSeen': seen,
        ...more,
      }),
      'wordLevel': 'sprout',
    };

void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved,
      {Size size = const Size(411, 891), Widget home = const FairScreen()}) async {
    tugPhone(tester, size);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        skelterDataProvider.overrideWith((ref) async => _data()),
        definitionServiceProvider.overrideWithValue(DefinitionService(
          localMeanings: () async => const {'dot': 'A tiny round mark.', 'cot': 'A narrow bed.', 'cat': 'A furry pet.'},
        )),
      ],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<void> open(WidgetTester tester) async {
    await openTent(tester, 'skelter', 'skelter-open');
    await tester.ensureVisible(find.byKey(const ValueKey('skelter-open')));
    await tester.tap(find.byKey(const ValueKey('skelter-open')));
    await tester.pumpAndSettle();
  }

  Future<void> change(WidgetTester tester, int tile, String letter) async {
    await tester.tap(find.byKey(ValueKey('skelter-tile-$tile')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('skelter-key-$letter')));
    await tester.pump();
  }

  String? message(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('skelter-message'))).data;

  Finder scroll() => find.byKey(const ValueKey('skelter-scroll'));
  double extent(WidgetTester tester) =>
      tester.state<ScrollableState>(find.descendant(of: scroll(), matching: find.byType(Scrollable))).position.maxScrollExtent;

  testWidgets('a whole slide with Mr. W: steps, refusals, hints, the end, coins once', (tester) async {
    final container = await pump(tester, _saved(slide: _slide()));
    expect(find.text('Helter Skelter'), findsOneWidget);
    await lookAt(tester, 'skelter');
    expect(find.text('CAT to DOG, 3 steps to go. Your turn!'), findsOneWidget);
    expect(container.read(slideWaitingProvider), 1);
    await open(tester);
    expect(find.byType(SkelterScreen), findsOneWidget);
    expect(find.text('Change one letter of CAT. Par: DOG in 3 steps.'), findsOneWidget);

    // Keys do nothing until a tile is lifted.
    await tester.tap(find.byKey(const ValueKey('skelter-key-O')));
    await tester.pump();
    expect(message(tester), 'Tap a letter of CAT first.');
    expect(tester.widget<ChunkyButton>(find.byKey(const ValueKey('skelter-slide'))).onPressed, isNull);

    // Not a word. Then lifting the tile again puts it back.
    await change(tester, 0, 'X');
    expect(message(tester), "That isn't a word we know.");
    expect(tester.widget<ChunkyButton>(find.byKey(const ValueKey('skelter-slide'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('skelter-tile-0')));
    await tester.pump();

    // A real word that is further, then a closer one.
    await change(tester, 2, 'B');
    expect(message(tester), 'CAB: 4 steps from DOG. One more step away.');
    await change(tester, 1, 'O');
    expect(message(tester), 'COT: 2 steps from DOG. Closer!');
    expect(find.text('Slide down with COT'), findsOneWidget);

    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('skelter-slide')));
    await tester.pump();
    expect(message(tester), 'Mr. W is thinking…');
    expect(container.read(fairProvider).mrWSlide!.steps.map((s) => s.word), ['COT']);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(container.read(fairProvider).mrWSlide!.steps.map((s) => s.word), ['COT', 'DOT']);
    expect(message(tester), 'Mr. W added DOT.');

    // A word already on the slide; Hint twice.
    await change(tester, 0, 'C');
    expect(message(tester), 'COT is already on the slide.');
    await tester.tap(find.byKey(const ValueKey('skelter-tile-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('skelter-hint')));
    await tester.pumpAndSettle();
    expect(message(tester), 'Try changing the 3rd letter.');
    await tester.tap(find.byKey(const ValueKey('skelter-hint')));
    await tester.pumpAndSettle();
    expect(message(tester), startsWith('Try DOG'));

    // Down.
    await change(tester, 2, 'G');
    expect(message(tester), 'DOG is the bottom word. Slide down!');
    await tester.tap(find.byKey(const ValueKey('skelter-slide')));
    await tester.pumpAndSettle();
    expect(find.text('Down together, on par!'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('skelter-stars')), matching: find.byIcon(Icons.star)), findsNWidgets(3));
    expect(find.text('3 steps, par 3.'), findsOneWidget);
    expect(find.text('A to O'), findsOneWidget);
    expect(find.text('+5 coins'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + 5);
    final fair = container.read(fairProvider);
    expect(fair.coinsCount, 1);
    expect(fair.claimed, contains('slide:t1'));
    expect(fair.slidesSeen, contains('t1'));
    expect(container.read(slideWaitingProvider), 0);

    // A word's meaning.
    await tester.tap(find.byKey(const ValueKey('line-COT')));
    await tester.pumpAndSettle();
    expect(find.text('A narrow bed.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Back at the fair: the card; the same page again pays nothing more.
    await tester.tap(find.byKey(const ValueKey('skelter-back')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'skelter');
    expect(find.text('Next slide'), findsOneWidget);
    await openTent(tester, 'skelter', 'skelter-open');
    await tester.tap(find.byKey(const ValueKey('skelter-open')));
    await tester.pumpAndSettle();
    expect(find.text('+5 coins'), findsNothing);
    expect(container.read(portfolioProvider).currency, before + 5);

    // Next slide starts at once.
    await tester.tap(find.byKey(const ValueKey('skelter-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('skelter-instruction')), findsOneWidget);
    expect(container.read(fairProvider).mrWSlide!.id, isNot('t1'));
    expect(container.read(fairProvider).mrWSlide!.steps, isEmpty);
    expect(container.read(fairProvider).mrWSlidePairs, hasLength(1));
  });

  testWidgets('a letter that already matches the bottom word is green with a check', (tester) async {
    await pump(tester, _saved(slide: _slide(steps: [('COT', 'p1'), ('DOT', _mrw)]), more: const {}), home: const SkelterScreen());
    // DOT vs DOG: D and O match; T does not.
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('skelter-tile-0')));
    await tester.pump();
    expect(find.byIcon(Icons.check), findsNWidgets(1), reason: 'the lifted tile is not marked');
  });

  testWidgets('leaving halfway keeps the slide; an old save still loads', (tester) async {
    final container = await pump(tester, {
      'fairData': '{"mrW":[],"claimed":[],"coinsDay":"","coinsCount":0}',
      'wordLevel': 'sprout',
    });
    expect(container.read(fairProvider).mrWSlide, isNull);
    expect(container.read(slideWaitingProvider), 1, reason: 'a slide to start');
    await lookAt(tester, 'skelter');
    expect(find.text('A new slide is ready.'), findsOneWidget);
    await open(tester);
    final started = container.read(fairProvider).mrWSlide!;
    expect(started.letters, 3, reason: 'a Sprout: 3 letters');
    expect(started.par, 3);
    await change(tester, 1, 'O');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open(tester);
    expect(container.read(fairProvider).mrWSlide!.id, started.id);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('fairData')!)['mrWSlide']['id'], started.id);
  });

  testWidgets('a finished slide you have not seen counts; seen, it does not', (tester) async {
    final done = _slide(steps: [('COT', 'p1'), ('DOT', _mrw), ('DOG', 'p1')]);
    final container = await pump(tester, _saved(slide: done));
    expect(container.read(slideWaitingProvider), 1);
    await lookAt(tester, 'skelter');
    expect(find.text('Down together! See the slide.'), findsOneWidget);
    await open(tester);
    expect(find.text('Down together, on par!'), findsOneWidget);
    expect(container.read(slideWaitingProvider), 0);
  });

  testWidgets('over par: two stars, then one', (tester) async {
    // par 3 in 5 steps: two stars.
    await pump(tester, _saved(slide: _slide(steps: [('COT', 'p1'), ('CAT2', _mrw)])), home: const SkelterScreen());
    expect(find.text('Down together!'), findsNothing);
    final five = _slide(steps: [('W1', 'p1'), ('W2', _mrw), ('W3', 'p1'), ('W4', _mrw), ('DOG', 'p1')]);
    await pump(tester, _saved(slide: five), home: const SkelterScreen());
    expect(find.text('Down together!'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('skelter-stars')), matching: find.byIcon(Icons.star)), findsNWidgets(2));
    final six = _slide(steps: [('W1', 'p1'), ('W2', _mrw), ('W3', 'p1'), ('W4', _mrw), ('W5', 'p1'), ('DOG', _mrw)]);
    await pump(tester, _saved(slide: six), home: const SkelterScreen());
    expect(find.descendant(of: find.byKey(const ValueKey('skelter-stars')), matching: find.byIcon(Icons.star)), findsNWidgets(1));
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('your step with 4 letters and a 10-step end fit one screen at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pump(
        tester,
        _saved(slide: _slide(top: 'BARN', bottom: 'COIN', par: 4, steps: [('BORN', 'p1'), ('CORN', _mrw)])),
        size: size,
        home: const SkelterScreen(),
      );
      expect(tester.takeException(), isNull);
      expect(extent(tester), 0, reason: 'your step');
      await tester.tap(find.byKey(const ValueKey('skelter-tile-1')));
      await tester.pump();
      expect(extent(tester), 0, reason: 'a tile lifted');

      final ten = [
        for (var i = 0; i < 9; i++) (String.fromCharCode(65 + i) * 4, i.isEven ? 'p1' : _mrw),
        ('COIN', 'p1'),
      ];
      await pump(tester, _saved(slide: _slide(top: 'BARN', bottom: 'COIN', par: 4, steps: ten)), size: size, home: const SkelterScreen());
      expect(find.text('Down together!'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(extent(tester), 0, reason: 'the end of a 10-step slide');
    });
  }
}

const _mrw = 'mrw';
