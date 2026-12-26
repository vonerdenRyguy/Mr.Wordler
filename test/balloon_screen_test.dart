// spec-29 commit 3: Big Balloon on its own with Mr. W: the card, a link, the
// refusals, hints, lift-off, coins, saving, fitting the screen.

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
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

final _now = DateTime.now();
final _week = weekKeyOf(_now);
final _today = utcDayKey(_now);
final _theme = themeFor(_week);

/// A four-letter theme word, its first letter, and the word the chain ends on.
final String _w = _theme.words.firstWhere((w) => w.length == 4);
final String _l = _w[0];
final String _tail = 'BO$_l';

/// Everyday words: every theme word plus a few ordinary ones starting with _l.
final List<String> _everyday = [
  ..._theme.words.where((w) => w.length <= 8),
  '${_l}AT',
  '${_l}IN',
  '${_l}OP',
  '${_l}EA',
  // Every letter has a word, so Mr. W can always follow.
  for (final c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) '${c}AB',
];

final Set<String> _real = {..._everyday, _tail};

BalloonData _data() => BalloonData(words: BalloonWords(_everyday), isWord: _real.contains);

Map<String, dynamic> _link(String word, String by, {String day = '2026-01-01', int bags = 1}) =>
    {'word': word, 'by': by, 'day': day, 'bags': bags};

Map<String, Object> _saved({
  int goal = 8,
  List<Map<String, dynamic>>? links,
  bool done = false,
  Map<String, Object> more = const {},
  List<String> seen = const [],
}) =>
    {
      'fairData': jsonEncode({
        'mrWBalloon': {
          'id': 'b1',
          'number': 1,
          'weekKey': _week,
          'theme': _theme.id,
          'goal': goal,
          'links': links ?? [_link(_tail, 'game', day: _week, bags: 0)],
          'carried': 0,
          'done': done,
        },
        'balloonSeen': seen,
        ...more,
      }),
      'wordLevel': 'sprout',
    };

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
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<void> open(WidgetTester tester) async {
    await openTent(tester, 'balloon', 'balloon-open');
    await tester.ensureVisible(find.byKey(const ValueKey('balloon-open')));
    await tester.tap(find.byKey(const ValueKey('balloon-open')));
    await tester.pumpAndSettle();
  }

  List<String> hand(ProviderContainer c) => c.read(fairProvider).balloonHand!.letters.split('');

  /// A theme word the dealt hand can spell (the deal may pick another theme
  /// word starting with the same letter).
  String spellable(ProviderContainer c) {
    final b = c.read(balloonTableProvider).balloon!;
    return playableWords(b, hand(c), BalloonWords(_everyday)).first;
  }

  /// Taps the tiles that spell [word] after its first letter.
  Future<void> tapLetters(WidgetTester tester, ProviderContainer c, String word, {List<int> used = const []}) async {
    final letters = hand(c);
    final taken = [...used];
    for (final ch in word.substring(1).split('')) {
      final i = [for (var k = 0; k < letters.length; k++) k].firstWhere((k) => letters[k] == ch && !taken.contains(k));
      taken.add(i);
      await tester.tap(find.byKey(ValueKey('balloon-tile-$i')));
      await tester.pump();
    }
  }

  String? message(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('balloon-message'))).data;

  Finder scroll() => find.byKey(const ValueKey('balloon-scroll'));
  double extent(WidgetTester tester) =>
      tester.state<ScrollableState>(find.descendant(of: scroll(), matching: find.byType(Scrollable))).position.maxScrollExtent;

  testWidgets('the card, a theme word of 2 sandbags, Mr. W adds one, the card says back tomorrow', (tester) async {
    final c = await pump(tester, _saved());
    expect(find.text('Big Balloon'), findsOneWidget);
    await lookAt(tester, 'balloon');
    expect(onSheet('0 of 8 sandbags. Your word starts with $_l.'), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 1);
    await open(tester);
    expect(find.byType(BalloonScreen), findsOneWidget);
    expect(find.text('0 of 8 sandbags'), findsOneWidget);
    expect(hand(c).length, kBalloonHandSize);
    expect(c.read(fairProvider).balloonHand!.day, _today);
    expect(tester.widget<ChunkyButton>(find.byKey(const ValueKey('balloon-add'))).onPressed, isNull);

    final w = spellable(c);
    expect(_theme.hasWord(w), isTrue);
    await tapLetters(tester, c, w);
    expect(find.text('Add $w: 2 sandbags.'), findsOneWidget);
    expect(find.text('Add $w: 2 sandbags'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('balloon-add')));
    await tester.pump();
    expect(c.read(fairProvider).mrWBalloon!.links.map((l) => l.word), [_tail, w]);
    expect(c.read(fairProvider).mrWBalloon!.bags, 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final links = c.read(fairProvider).mrWBalloon!.links;
    expect(links.length, 3, reason: 'Mr. W added one');
    expect(links.last.by, kBalloonMrW);
    expect(links[1].by, c.read(balloonTableProvider).me);
    expect(find.text("You've added today's link. Back tomorrow."), findsNothing, reason: 'the page says it differently');
    expect(find.byKey(const ValueKey('balloon-back-fair')), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 0);

    await tester.tap(find.byKey(const ValueKey('balloon-back-fair')));
    await tester.pumpAndSettle();
    await lookAt(tester, 'balloon');
    expect(onSheet("You've added today's link. Back tomorrow."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a non-word and a word already on the chain are refused and cost nothing', (tester) async {
    final used = '${_l}AT';
    final c = await pump(tester, _saved(links: [_link(_tail, 'game', day: _week, bags: 0), _link(used, 'ana'), _link('XXT', 'ana')]));
    await open(tester);
    final h = hand(c);
    // A non-word: three tiles that make no word with the start letter.
    List<int>? bad;
    for (var i = 0; i < h.length && bad == null; i++) {
      for (var j = 0; j < h.length && bad == null; j++) {
        for (var k = 0; k < h.length && bad == null; k++) {
          if (i != j && j != k && i != k && !_real.contains('XXT'.substring(2) + h[i] + h[j] + h[k])) bad = [i, j, k];
        }
      }
    }
    for (final i in bad!) {
      await tester.tap(find.byKey(ValueKey('balloon-tile-$i')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('balloon-add')));
    await tester.pump();
    expect(message(tester), "That isn't a word we know. Try other letters.");
    expect(c.read(fairProvider).mrWBalloon!.links.length, 3);

    // Taking tiles back: tap each typed tile.
    for (var k = 2; k >= 0; k--) {
      await tester.tap(find.byKey(ValueKey('balloon-typed-$k')));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('balloon-typed-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hint: a meaning first, then the next letter glows', (tester) async {
    final c = await pump(tester, _saved());
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('balloon-hint')));
    await tester.pumpAndSettle();
    expect(message(tester), startsWith('A word you can make: A meaning of'));
    await tester.tap(find.byKey(const ValueKey('balloon-hint')));
    await tester.pumpAndSettle();
    expect(message(tester), 'Try the glowing letter.');
    expect(c.read(fairProvider).mrWBalloon!.links.length, 1, reason: 'a hint adds nothing');
  });

  testWidgets('New letters is free and the hand is saved; a restart shows the same letters', (tester) async {
    final c = await pump(tester, _saved());
    await open(tester);
    final first = hand(c);
    await tester.tap(find.byKey(const ValueKey('balloon-new-letters')));
    await tester.pumpAndSettle();
    expect(hand(c).length, kBalloonHandSize);
    expect(c.read(fairProvider).balloonHand!.day, _today);
    final saved = c.read(fairProvider).balloonHand!.letters;
    expect(first.length, 8);
    final prefs = await SharedPreferences.getInstance();
    final json = jsonDecode(prefs.getString('fairData')!) as Map<String, dynamic>;
    expect((json['balloonHand'] as Map)['letters'], saved);

    // A restart (the saved fairData comes back as it is): the same hand.
    final again = await pump(tester, {'fairData': prefs.getString('fairData')!, 'wordLevel': 'sprout'});
    await open(tester);
    expect(hand(again).join(), saved);
  });

  testWidgets('lift-off: the last sandbags pay 15 coins once, the next balloon starts from zero', (tester) async {
    final c = await pump(tester, _saved(goal: 2));
    await c.read(portfolioProvider.notifier).ready;
    final before = c.read(portfolioProvider).currency;
    await open(tester);
    await tapLetters(tester, c, spellable(c));
    await tester.tap(find.byKey(const ValueKey('balloon-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('balloon-lifted')), findsOneWidget);
    expect(find.text('Up, up and away!'), findsOneWidget);
    expect(find.text('+15 coins'), findsOneWidget);
    expect(find.byKey(const ValueKey('balloon-next-week')), findsOneWidget);
    expect(c.read(portfolioProvider).currency, before + 15);
    expect(c.read(fairProvider).claimed, contains('balloon:b1'));
    expect(c.read(fairProvider).mrWBalloon!.done, isTrue);

    await tester.tap(find.byKey(const ValueKey('balloon-hooray')));
    await tester.pumpAndSettle();
    final next = c.read(fairProvider).mrWBalloon!;
    expect(next.number, 2);
    expect(next.done, isFalse);
    expect(next.bags, 0);
    expect(next.links.length, 1);
    expect(next.prev!.id, 'b1');
    expect(c.read(fairProvider).balloonSeen, contains('b1'));
    expect(c.read(portfolioProvider).currency, before + 15, reason: 'paid once');
    // Today's link is used up for you (the old balloon's).
    expect(find.byKey(const ValueKey('balloon-back-fair')), findsOneWidget);
    expect(find.byKey(const ValueKey('balloon-add')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unseen lift-off shows on the card and in the red number; seeing it clears both', (tester) async {
    const me = 'p1';
    final c = await pump(
      tester,
      _saved(goal: 2, done: true, links: [_link(_tail, 'game', day: _week, bags: 0), _link(_w, me, day: _today, bags: 2)]),
    );
    await lookAt(tester, 'balloon');
    expect(onSheet('Up, up and away! See it go.'), findsOneWidget);
    expect(c.read(balloonWaitingProvider), 1);
    await open(tester);
    expect(find.text('+15 coins'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('balloon-hooray')));
    await tester.pumpAndSettle();
    expect(c.read(fairProvider).balloonSeen, contains('b1'));
  });

  testWidgets('an old fairData with no balloon still loads and starts a first balloon', (tester) async {
    final c = await pump(tester, {'fairData': jsonEncode({'claimed': <String>[]}), 'wordLevel': 'sprout'});
    expect(c.read(fairProvider).mrWBalloon, isNull);
    await lookAt(tester, 'balloon');
    expect(onSheet('A balloon is ready for its first link.'), findsOneWidget);
    await open(tester);
    final b = c.read(fairProvider).mrWBalloon!;
    expect(b.number, 1);
    expect(b.links.length, 1);
    expect(b.weekKey, _week);
    expect(b.theme, _theme.id);
    expect(b.goal, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new week carries an unfinished balloon over with its links and sandbags', (tester) async {
    final c = await pump(tester, {
      'fairData': jsonEncode({
        'mrWBalloon': {
          'id': 'b1',
          'number': 1,
          'weekKey': '2026-11-02',
          'theme': 'colors',
          'goal': 8,
          'links': [_link(_tail, 'game', day: '2026-11-02', bags: 0), _link(_w, 'p1', day: '2026-11-03', bags: 2)],
          'carried': 0,
          'done': false,
        },
      }),
      'wordLevel': 'sprout',
    });
    await open(tester);
    final b = c.read(fairProvider).mrWBalloon!;
    expect(b.weekKey, _week);
    expect(b.theme, _theme.id);
    expect(b.carried, 1);
    expect(b.links.length, 2);
    expect(b.bags, 2);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('your link, a long chain and the lift-off fit one screen at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
      final long = [
        _link(_tail, 'game', day: _week, bags: 0),
        for (var i = 0; i < 24; i++) _link(i.isEven ? 'AAT' : 'TAA', i.isEven ? 'ana' : 'leo'),
        _link('XX$_l', 'ana'),
      ];
      final c = await pump(tester, _saved(links: long, goal: 99), size: size, home: const BalloonScreen());
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('balloon-add')), findsOneWidget);
      expect(extent(tester), 0, reason: 'adding a link with a 26-word chain');
      await tapLetters(tester, c, 'XXXXXXXX'.substring(0, 1) + hand(c).take(3).join());
      expect(extent(tester), 0, reason: 'with letters in your word');

      await pump(
        tester,
        _saved(goal: 99, done: true, links: [
          _link(_tail, 'game', day: _week, bags: 0),
          for (var i = 0; i < 31; i++) _link('WORD$i', 'p1', bags: 2),
        ]),
        size: size,
        home: const BalloonScreen(),
      );
      expect(find.byKey(const ValueKey('balloon-lifted')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
