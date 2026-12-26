// spec-27 commit 4: Duck Pond between the players of one phone.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/duck_pond.dart';
import 'package:namer_app/fair/duck_pond_screen.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

const _pond = Pond(
  letters: 'STOREPAN',
  everyday: ['STORE', 'SNAP', 'ROPE', 'NOTE', 'PAST', 'POST', 'PEAR', 'SPORE', 'TAPERS'],
);
const _list = {'store', 'snap', 'rope', 'note', 'past', 'post', 'pear', 'spore', 'tapers'};

Map<String, Object> _players(String current, {int count = 2}) => {
      'playersData': jsonEncode({
        'players': [
          for (var i = 0; i < count; i++)
            {'id': 'p${i + 1}', 'name': const ['Ana', 'Leo', 'Mia', 'Tom', 'Zoe', 'Kai'][i], 'colorIndex': i},
        ],
        'currentId': current,
        'nextNumber': count + 1,
      }),
      'wordLevel': 'wordsmith',
      'p2_wordLevel': 'wordsmith',
    };

String _phonePicks(Map<String, List<String>> picks) => jsonEncode({
      'day': pondDayNumber(DateTime.now()),
      'picks': {
        for (final e in picks.entries) e.key: {'words': e.value, 'level': 3},
      },
    });

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved, {Size size = const Size(411, 891)}) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pondsProvider.overrideWith((ref) async => [_pond]),
        pondWordsProvider.overrideWith((ref) async => _list),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    await container.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> playThree(WidgetTester tester, List<String> words) async {
    await openTent(tester, 'pond', 'pond-open');
    await tester.ensureVisible(find.byKey(const ValueKey('pond-open')));
    await tester.tap(find.byKey(const ValueKey('pond-open')));
    await tester.pumpAndSettle();
    for (final w in words) {
      final used = <int>[];
      for (final c in w.split('')) {
        final i = [for (var k = 0; k < 8; k++) k].firstWhere((k) => _pond.letters[k] == c && !used.contains(k));
        used.add(i);
        await tester.tap(find.byKey(ValueKey('duck-$i')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('pond-keep')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('pond-done')));
    await tester.pumpAndSettle();
  }

  testWidgets('Ana picks first: "only you so far"; Leo picks and both see gold right', (tester) async {
    var container = await pump(tester, _players('p1'));
    // Mr. W doesn't join a family's pond.
    expect(find.text('Nobody has picked yet'), findsNothing, reason: 'the fair card says it differently');
    await playThree(tester, ['STORE', 'SNAP', 'ROPE']);
    expect(find.text('1 of 2 have picked. More may come today.'), findsOneWidget);
    expect(find.byKey(const ValueKey('pond-card-_mrw')), findsNothing);
    expect(find.text('only you so far'), findsNWidgets(3), reason: 'SNAP and ROPE, shared STORE is plain');
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('fairPhonePonds')!)['picks']['p1']['words'], ['STORE', 'SNAP', 'ROPE']);
    expect(container.read(fairProvider).pond!.paid, isTrue);

    // Leo takes the phone.
    await container.read(playersProvider.notifier).select('p2');
    await tester.pumpWidget(const SizedBox());
    final saved = {
      for (final k in prefs.getKeys()) k: prefs.get(k)!,
    };
    container = await pump(tester, saved);
    expect(container.read(playersProvider).currentId, 'p2');
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;
    await playThree(tester, ['STORE', 'NOTE', 'POST']);
    expect(find.text('Everyone has picked!'), findsOneWidget);
    expect(find.byKey(const ValueKey('pond-card-p1')), findsOneWidget);
    expect(find.byKey(const ValueKey('pond-card-p2')), findsOneWidget);
    expect(find.text('only you so far'), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + 10);
    // Wordsmith: STORE 2 plain; SNAP/ROPE 1 x2 = 6 for Ana; NOTE/POST 1 x2 = 6 for Leo.
    expect(find.text('12'), findsOneWidget, reason: "the family's stars");
  });

  testWidgets('the fair card names who has picked; the red number returns for a new pick', (tester) async {
    final container = await pump(tester, {
      ..._players('p1'),
      FairPhonePondController.prefsKey: _phonePicks({'p2': ['NOTE', 'POST', 'PEAR']}),
      'fairData': jsonEncode({
        'pond': {'day': pondDayNumber(DateTime.now()), 'word': '', 'kept': ['STORE', 'SNAP', 'ROPE'], 'done': true, 'paid': true},
        'pondSeen': 0,
      }),
    });
    await lookAt(tester, 'pond');
    expect(onSheet('Leo has picked. See the pond.'), findsOneWidget);
    expect(container.read(pondWaitingProvider), 1, reason: 'Leo picked since Ana looked');
    await openTent(tester, 'pond', 'pond-open');
    await tester.ensureVisible(find.byKey(const ValueKey('pond-open')));
    await tester.tap(find.byKey(const ValueKey('pond-open')));
    await tester.pumpAndSettle();
    expect(find.text('Everyone has picked!'), findsOneWidget);
    await container.read(fairProvider.notifier).markPondSeen(1);
    expect(container.read(pondWaitingProvider), 0);
  });

  testWidgets('a new day starts the phone list afresh', (tester) async {
    final container = await pump(tester, {
      ..._players('p1'),
      FairPhonePondController.prefsKey: jsonEncode({
        'day': pondDayNumber(DateTime.now()) - 1,
        'picks': {'p2': {'words': ['NOTE', 'POST', 'PEAR'], 'level': 3}},
      }),
    });
    expect(container.read(pondCrowdProvider).others, isEmpty);
    expect(container.read(pondCrowdProvider).expected, 2);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('the reveal for six players fits one screen at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pump(tester, {
        ..._players('p1', count: 6),
        FairPhonePondController.prefsKey: _phonePicks({
          'p2': ['NOTE', 'POST', 'PEAR'],
          'p3': ['STORE', 'PAST', 'SPORE'],
          'p4': ['TAPERS', 'ROPE', 'NOTE'],
          'p5': ['SNAP', 'PEAR', 'POST'],
          'p6': ['STORE', 'ROPE', 'PAST'],
        }),
      }, size: size);
      await playThree(tester, ['STORE', 'SNAP', 'ROPE']);
      expect(find.byType(DuckPondScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      final scrollable =
          tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('pond-scroll')), matching: find.byType(Scrollable)));
      expect(scrollable.position.maxScrollExtent, 0);
    });
  }
}
