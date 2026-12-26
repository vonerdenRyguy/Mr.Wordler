// spec-29 commit 4: Big Balloon between the players of one phone.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/balloon_screen.dart';
import 'package:namer_app/fair/big_balloon.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

final _now = DateTime.now();
final _week = weekKeyOf(_now);
final _today = utcDayKey(_now);
final _theme = themeFor(_week);
final String _w = _theme.words.firstWhere((w) => w.length == 4);
final String _l = _w[0];
final String _tail = 'BO$_l';

final List<String> _everyday = [
  ..._theme.words.where((w) => w.length <= 8),
  for (final c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) '${c}AB',
];
final Set<String> _real = {..._everyday, _tail};

BalloonData _data() => BalloonData(words: BalloonWords(_everyday), isWord: _real.contains);

Map<String, Object> _players(String current, {int count = 2}) => {
      'playersData': jsonEncode({
        'players': [
          for (var i = 0; i < count; i++) {'id': 'p${i + 1}', 'name': const ['Ana', 'Leo', 'Mia'][i], 'colorIndex': i},
        ],
        'currentId': current,
        'nextNumber': count + 1,
      }),
      'wordLevel': 'sprout',
      'p2_wordLevel': 'sprout',
      'p3_wordLevel': 'sprout',
    };

String _phoneBalloon({int goal = 8, List<Map<String, dynamic>>? links, bool done = false}) => jsonEncode({
      'balloon': {
        'id': 'b1',
        'number': 1,
        'weekKey': _week,
        'theme': _theme.id,
        'goal': goal,
        'links': links ?? [_link(_tail, 'game', day: _week, bags: 0)],
        'carried': 0,
        'done': done,
      },
    });

Map<String, dynamic> _link(String word, String by, {String day = '2026-01-01', int bags = 1}) =>
    {'word': word, 'by': by, 'day': day, 'bags': bags};

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved,
      {Size size = const Size(411, 891), Widget home = const FairScreen()}) async {
    tugPhone(tester, size);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        balloonDataProvider.overrideWith((ref) async => _data()),
        definitionServiceProvider.overrideWithValue(DefinitionService(
          localMeanings: () async => {for (final w in _everyday) w.toLowerCase(): 'A meaning of $w.'},
        )),
      ],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    return container;
  }

  List<String> hand(ProviderContainer c) => c.read(fairProvider).balloonHand!.letters.split('');

  String spellable(ProviderContainer c) {
    final b = c.read(balloonTableProvider).balloon!;
    return playableWords(b, hand(c), BalloonWords(_everyday)).first;
  }

  Future<void> tapLetters(WidgetTester tester, ProviderContainer c, String word) async {
    final letters = hand(c);
    final taken = <int>[];
    for (final ch in word.substring(1).split('')) {
      final i = [for (var k = 0; k < letters.length; k++) k].firstWhere((k) => letters[k] == ch && !taken.contains(k));
      taken.add(i);
      await tester.tap(find.byKey(ValueKey('balloon-tile-$i')));
      await tester.pump();
    }
  }

  Future<void> open(WidgetTester tester) async {
    await openTent(tester, 'balloon', 'balloon-open');
    await tester.ensureVisible(find.byKey(const ValueKey('balloon-open')));
    await tester.tap(find.byKey(const ValueKey('balloon-open')));
    await tester.pumpAndSettle();
  }

  Future<int> coins(ProviderContainer c) async {
    await c.read(portfolioProvider.notifier).ready;
    return c.read(portfolioProvider).currency;
  }

  testWidgets('Ana adds a link, passes to Leo, Leo lifts it off; both collect 15 coins once', (tester) async {
    final c = await pump(tester, {
      ..._players('p1'),
      FairPhoneBalloonController.prefsKey: _phoneBalloon(goal: 3),
    });
    expect(c.read(balloonTableProvider).mode, BalloonMode.phone);
    await lookAt(tester, 'balloon');
    expect(onSheet('0 of 3 sandbags. Your word starts with $_l.'), findsOneWidget);
    await open(tester);

    // Ana: a theme word, 2 sandbags. No Mr. W: the page offers Pass to Leo.
    await tapLetters(tester, c, spellable(c));
    await tester.tap(find.byKey(const ValueKey('balloon-add')));
    await tester.pumpAndSettle();
    var b = c.read(fairPhoneBalloonProvider).balloon!;
    expect(b.links.length, 2, reason: 'Mr. W does not play in a family');
    expect(b.links.last.by, 'p1');
    expect(b.bags, 2);
    expect(find.byKey(const ValueKey('balloon-payoff')), findsOneWidget, reason: 'the payoff plays right after your link');
    expect(find.text('+2 sandbags!'), findsOneWidget);
    expect(find.byKey(const ValueKey('balloon-pass')), findsOneWidget);
    expect(find.byKey(const ValueKey('balloon-later')), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 0);

    // Later: the fair says Ana has added today's link.
    await tester.tap(find.byKey(const ValueKey('balloon-later')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'balloon');
    await tester.ensureVisible(onSheet("You've added today's link. Back tomorrow."));
    expect(onSheet("You've added today's link. Back tomorrow."), findsOneWidget);

    // Pass to Leo.
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('balloon-pass')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm Leo"));
    await tester.pumpAndSettle();
    expect(c.read(currentPlayerIdProvider), 'p2');
    expect(c.read(balloonWaitingProvider), 1);
    await lookAt(tester, 'balloon');
    await tester.ensureVisible(onSheet('Ana added ${b.links.last.word}, +2 sandbags.'));
    expect(onSheet('Ana added ${b.links.last.word}, +2 sandbags.'), findsOneWidget, reason: 'the family feed on the card');
    await tester.ensureVisible(onSheet('2 of 3 sandbags. Your word starts with ${b.startLetter}.'));
    expect(onSheet('2 of 3 sandbags. Your word starts with ${b.startLetter}.'), findsOneWidget);

    await open(tester);
    await tapLetters(tester, c, spellable(c));
    await tester.tap(find.byKey(const ValueKey('balloon-add')));
    await tester.pumpAndSettle();
    b = c.read(fairPhoneBalloonProvider).balloon!;
    expect(b.done, isTrue);
    expect(b.people, {'p1', 'p2'});
    // Leo added the last link: the lift-off moment pays him, once.
    final leoBefore = await coins(c);
    expect(find.byKey(const ValueKey('balloon-lifted')), findsOneWidget);
    expect(find.text('+15 coins'), findsOneWidget);
    expect(await coins(c), leoBefore);
    await tester.tap(find.byKey(const ValueKey('balloon-hooray')));
    await tester.pumpAndSettle();
    expect(c.read(fairPhoneBalloonProvider).balloon!.id, 'b1', reason: 'the next balloon waits for Monday');
    expect(find.byKey(const ValueKey('balloon-back-fair')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('balloon-back-fair')));
    await tester.pumpAndSettle();

    // Ana has not seen it yet: her fair says so, and opening pays her once.
    await c.read(playersProvider.notifier).select('p1');
    await tester.pumpAndSettle();
    final anaBefore = await coins(c);
    await lookAt(tester, 'balloon');
    await tester.ensureVisible(onSheet('Up, up and away! See it go.'));
    expect(onSheet('Up, up and away! See it go.'), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 1);
    await open(tester);
    expect(find.text('+15 coins'), findsOneWidget);
    expect(await coins(c), anaBefore + 15);
    await tester.tap(find.byKey(const ValueKey('balloon-hooray')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('balloon-back-fair')));
    await tester.pumpAndSettle();
    expect(c.read(balloonWaitingProvider), 0);
    await open(tester);
    expect(find.text('+15 coins'), findsNothing);
    expect(await coins(c), anaBefore + 15);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the goal is 4 sandbags a person, at least 8, read when a balloon starts', (tester) async {
    final two = await pump(tester, _players('p1'));
    await open(tester);
    expect(two.read(fairPhoneBalloonProvider).balloon!.goal, 8);
    final three = await pump(tester, _players('p1', count: 3));
    await open(tester);
    expect(three.read(fairPhoneBalloonProvider).balloon!.goal, 12);
    expect(three.read(fairPhoneBalloonProvider).balloon!.links.length, 1);
  });

  testWidgets('a saved phone balloon survives a restart, and one link a day per player holds', (tester) async {
    final c = await pump(tester, {
      ..._players('p1'),
      FairPhoneBalloonController.prefsKey:
          _phoneBalloon(links: [_link(_tail, 'game', day: _week, bags: 0), _link(_w, 'p1', day: _today, bags: 2)]),
    });
    expect(c.read(fairPhoneBalloonProvider).balloon!.links.last.word, _w);
    await lookAt(tester, 'balloon');
    await tester.ensureVisible(onSheet("You've added today's link. Back tomorrow."));
    expect(onSheet("You've added today's link. Back tomorrow."), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 0, reason: 'Ana already added today');
    await c.read(playersProvider.notifier).select('p2');
    await tester.pumpAndSettle();
    expect(c.read(balloonWaitingProvider), 1, reason: 'Leo has not');
  });

  testWidgets('the waiting page with three players fits one screen', (tester) async {
    for (final size in const [Size(390, 844), Size(411, 891)]) {
      await pump(
        tester,
        {
          ..._players('p1', count: 3),
          FairPhoneBalloonController.prefsKey: _phoneBalloon(
              goal: 99, links: [_link(_tail, 'game', day: _week, bags: 0), for (var i = 0; i < 25; i++) _link('AAB', 'p1', day: i == 24 ? _today : '2026-01-01')]),
        },
        size: size,
        home: const BalloonScreen(),
      );
      expect(find.byKey(const ValueKey('balloon-pass')), findsOneWidget);
      expect(tester.takeException(), isNull);
      final scrollable = tester.state<ScrollableState>(
          find.descendant(of: find.byKey(const ValueKey('balloon-scroll')), matching: find.byType(Scrollable)));
      expect(scrollable.position.maxScrollExtent, 0, reason: '$size');
    }
  });
}
