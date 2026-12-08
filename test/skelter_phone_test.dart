// spec-28 commit 4: Helter Skelter between the players of one phone.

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
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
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

Map<String, Object> _players(String current, {int count = 2, String level = 'sprout'}) => {
      'playersData': jsonEncode({
        'players': [
          for (var i = 0; i < count; i++)
            {'id': 'p${i + 1}', 'name': const ['Ana', 'Leo', 'Mia'][i], 'colorIndex': i},
        ],
        'currentId': current,
        'nextNumber': count + 1,
      }),
      'wordLevel': level,
      'p2_wordLevel': level,
      'p3_wordLevel': level,
    };

String _phoneSlide(List<(String, String)> steps) => jsonEncode({
      'slide': {
        'id': 'ph1',
        'top': 'CAT',
        'bottom': 'DOG',
        'letters': 3,
        'par': 3,
        'steps': [
          for (var i = 0; i < steps.length; i++) {'word': steps[i].$1, 'by': steps[i].$2, 'at': DateTime.now().millisecondsSinceEpoch + i},
        ],
        'done': steps.isNotEmpty && steps.last.$1 == 'DOG',
      },
      'recent': ['CAT-DOG'],
    });

void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved, {Size size = const Size(411, 891)}) async {
    tugPhone(tester, size);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        skelterDataProvider.overrideWith((ref) async => _data()),
        definitionServiceProvider.overrideWithValue(DefinitionService(localMeanings: () async => const {'cot': 'A narrow bed.'})),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    return container;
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

  Future<void> slideDown(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('skelter-slide')));
    await tester.pumpAndSettle();
  }

  Future<int> coins(ProviderContainer c) async {
    await c.read(portfolioProvider.notifier).ready;
    return c.read(portfolioProvider).currency;
  }

  testWidgets('Ana, Leo, Ana go down together; both collect 10 coins once', (tester) async {
    final container = await pump(tester, {
      ..._players('p1'),
      FairPhoneSlideController.prefsKey: _phoneSlide(const []),
    });
    await lookAt(tester, 'skelter');
    expect(find.text('CAT to DOG, 3 steps to go. Your turn!'), findsOneWidget);
    expect(container.read(skelterTableProvider).mode, SkelterMode.phone);

    // Ana: COT. Then the page waits, with Pass to Leo / Later.
    await open(tester);
    await change(tester, 1, 'O');
    await slideDown(tester);
    expect(find.text('Your step is on the slide. Leo can go next.'), findsOneWidget);
    expect(find.byKey(const ValueKey('skelter-pass')), findsOneWidget);
    expect(find.byKey(const ValueKey('skelter-later')), findsOneWidget);
    expect(find.byKey(const ValueKey('skelter-tile-0')), findsNothing, reason: 'no letters to change');
    expect(container.read(slideWaitingProvider), 0);

    // Later: back at the fair, where Ana waits.
    await tester.tap(find.byKey(const ValueKey('skelter-later')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'skelter');
    expect(find.text("Ana added COT. Wait for someone else's step."), findsOneWidget);
    expect(find.text('Look'), findsOneWidget);

    // Pass to Leo: he lands on the fair with his turn.
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('skelter-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Leo"));
    await tester.pumpAndSettle();
    expect(container.read(currentPlayerIdProvider), 'p2');
    await lookAt(tester, 'skelter');
    expect(find.text('COT to DOG, 2 steps to go. Your turn!'), findsOneWidget);
    expect(container.read(slideWaitingProvider), 1);

    await open(tester);
    expect(find.text('Change one letter of COT. Par: DOG in 3 steps.'), findsOneWidget);
    await change(tester, 0, 'D');
    await slideDown(tester);
    expect(find.text('Your step is on the slide. Ana can go next.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('skelter-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Ana"));
    await tester.pumpAndSettle();

    // Ana finishes it and collects.
    expect(container.read(currentPlayerIdProvider), 'p1');
    final anaBefore = await coins(container);
    await open(tester);
    await change(tester, 2, 'G');
    await slideDown(tester);
    expect(find.text('Down together, on par!'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(find.text('Leo'), findsOneWidget);
    expect(await coins(container), anaBefore + 10);

    // Leo's fair lists the finished slide; opening pays him once.
    await tester.tap(find.byKey(const ValueKey('skelter-back')));
    await tester.pumpAndSettle();
    await container.read(playersProvider.notifier).select('p2');
    await tester.pumpAndSettle();
    final leoBefore = await coins(container);
    await lookAt(tester, 'skelter');
    expect(find.text('Down together! See the slide.'), findsOneWidget);
    expect(container.read(slideWaitingProvider), 1);
    await open(tester);
    expect(find.text('Down together, on par!'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(await coins(container), leoBefore + 10);
    expect(container.read(slideWaitingProvider), 0);
    await tester.tap(find.byKey(const ValueKey('skelter-back')));
    await tester.pumpAndSettle();
    await open(tester);
    expect(find.text('+10 coins'), findsNothing);
    expect(await coins(container), leoBefore + 10);

    // Next slide: sized for the whole phone (both Sprouts: 3 letters).
    await tester.tap(find.byKey(const ValueKey('skelter-next')));
    await tester.pumpAndSettle();
    final phone = container.read(fairPhoneSlideProvider);
    expect(phone.slide!.id, isNot('ph1'));
    expect(phone.slide!.letters, 3);
    expect(phone.recent, contains(pairKey(phone.slide!)), reason: 'the new pair is remembered');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Sprout on the phone sets a 3-letter slide even when others are Builders', (tester) async {
    final container = await pump(tester, {
      ..._players('p1', level: 'builder'),
      'p2_wordLevel': 'sprout',
    });
    await open(tester);
    final s = container.read(fairPhoneSlideProvider).slide!;
    expect(s.letters, 3);
    expect(s.par, 3);
  });

  testWidgets('three players: the page names who can go next, and Ana can step again after 12 hours', (tester) async {
    final old = DateTime.now().subtract(const Duration(hours: 13)).millisecondsSinceEpoch;
    final c = await pump(tester, {
      ..._players('p1', count: 3),
      FairPhoneSlideController.prefsKey: jsonEncode({
        'slide': {
          'id': 'ph2',
          'top': 'CAT',
          'bottom': 'DOG',
          'letters': 3,
          'par': 3,
          'steps': [
            {'word': 'COT', 'by': 'p1', 'at': old},
          ],
          'done': false,
        },
        'recent': <String>[],
      }),
    });
    // Her own last step, but over 12 hours ago: her turn again.
    await lookAt(tester, 'skelter');
    expect(find.text('COT to DOG, 2 steps to go. Your turn!'), findsOneWidget);
    expect(c.read(slideWaitingProvider), 1);
    await open(tester);
    expect(find.byKey(const ValueKey('skelter-tile-0')), findsOneWidget);
    await change(tester, 0, 'D');
    await slideDown(tester);
    expect(find.text('Your step is on the slide. Leo or Mia can go next.'), findsOneWidget);
    expect(find.byKey(const ValueKey('skelter-pass')), findsOneWidget);
    expect(find.text('Pass to Leo'), findsOneWidget);
    expect(find.byType(SkelterScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved phone slide survives a restart', (tester) async {
    final c = await pump(tester, {
      ..._players('p1'),
      FairPhoneSlideController.prefsKey: _phoneSlide([('COT', 'p1')]),
    });
    expect(c.read(fairPhoneSlideProvider).slide!.steps.single.word, 'COT');
    final prefs = await SharedPreferences.getInstance();
    await c.read(fairPhoneSlideProvider.notifier).step(
        addStep(c.read(fairPhoneSlideProvider).slide!, 'DOT', 'p2', DateTime.now(), _data().graph(3)).slide!);
    final saved = jsonDecode(prefs.getString(FairPhoneSlideController.prefsKey)!);
    expect((saved['slide']['steps'] as List).map((s) => s['word']), ['COT', 'DOT']);
    expect(saved['recent'], ['CAT-DOG']);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('the waiting page fits one screen at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pump(tester, {
        ..._players('p1', count: 3),
        FairPhoneSlideController.prefsKey: _phoneSlide([('COT', 'p1')]),
      }, size: size);
      await open(tester);
      expect(find.byKey(const ValueKey('skelter-pass')), findsOneWidget);
      expect(tester.takeException(), isNull);
      final scrollable = tester.state<ScrollableState>(
          find.descendant(of: find.byKey(const ValueKey('skelter-scroll')), matching: find.byType(Scrollable)));
      expect(scrollable.position.maxScrollExtent, 0);
    });
  }
}
