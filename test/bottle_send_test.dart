// spec-26 commit 5: sending a bottle. One phone: into the other player's own
// save. Online: a `bottle` note on the fake server, which waits until opened.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/bottle_save.dart';
import 'package:namer_app/fair/bottle_words.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

final _list = BottleWords(
  answers: {
    5: [
      for (final w in ['SHORE', 'CRANE', 'STONE', 'PLANT', 'BRICK']) BottleEntry(w, 'Meaning of $w.'),
    ],
    4: [
      for (final w in ['BOAT', 'BEAT', 'BOLT', 'BAIT', 'COAT']) BottleEntry(w, 'Meaning of $w.'),
    ],
  },
  guesses: ['SHORE', 'CRANE', 'STONE', 'PLANT', 'BRICK', 'BOAT', 'BEAT', 'BOLT', 'BAIT', 'COAT'],
);

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

String _today() => utcDayKey(DateTime.now());

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  test('three choices: the same on the same day, never the answer, a Sprout only gets 4 letters', () {
    final day = DateTime.utc(2026, 12, 5);
    final a = bottleChoices(_list, 5, day, 'u2', avoid: 'SHORE');
    expect(a, hasLength(3));
    expect({for (final e in a) e.word}.length, 3);
    expect(a.any((e) => e.word == 'SHORE'), isFalse);
    expect([for (final e in bottleChoices(_list, 5, day, 'u2', avoid: 'SHORE')) e.word], [for (final e in a) e.word]);
    expect(bottleChoices(_list, 4, day, 'u2').every((e) => e.word.length == 4), isTrue);
  });

  group('one phone', () {
    final saved = {
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
      'p2_wordLevel': 'sprout',
    };

    test('a bottle goes into the other player\'s save; the 4th is told they have 3 waiting', () async {
      SharedPreferences.setMockInitialValues({...saved});
      const ana = Player(id: 'p1', name: 'Ana', colorIndex: 0);
      const leo = Player(id: 'p2', name: 'Leo', colorIndex: 1);
      final now = DateTime.now();
      for (var i = 0; i < 3; i++) {
        expect(await sendPhoneBottle(from: ana, to: leo, word: 'boat', now: now.add(Duration(seconds: i))),
            BottleSend.sent);
      }
      expect(await sendPhoneBottle(from: ana, to: leo, word: 'BEAT', now: now.add(const Duration(seconds: 9))),
          BottleSend.full);
      final raw = (await SharedPreferences.getInstance()).getString('p2_fairData')!;
      final data = FairData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      expect(data.fromFamily, hasLength(3));
      expect(data.fromFamily.first.word, 'BOAT');
      expect(data.fromFamily.first.fromName, 'Ana');
    });

    testWidgets('Ana opens hers, sends Leo a 4-letter bottle (once a day); Leo opens it', (tester) async {
      tugPhone(tester);
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        ...saved,
        'fairData': jsonEncode(FairData(
            bottle: const _Done().save(utcDayKey(now))).toJson()),
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [bottleWordsProvider.overrideWith((ref) async => _list)],
        child: const MaterialApp(home: FairScreen()),
      ));
      await tester.pumpAndSettle();
      await ProviderScope.containerOf(tester.element(find.byType(MaterialApp))).read(playersProvider.notifier).ready;
      await tester.pumpAndSettle();
      await openTent(tester, 'bottle', 'bottle-open');
      await tester.tap(find.byKey(const ValueKey('bottle-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bottle-send')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bottle-send')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('bottle-send-to-p2')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pick a word for Leo'), findsOneWidget);
      final cards = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bottle-send-word-'));
      expect(cards, findsNWidgets(3));
      final firstKey = (tester.widget(cards.first).key! as ValueKey<String>).value;
      final word = firstKey.substring('bottle-send-word-'.length);
      expect(word.length, 4, reason: 'Leo is a Sprout');
      await tester.tap(cards.first);
      await tester.pumpAndSettle();
      expect(find.text('Bottle sent to Leo.'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      final leo = FairData.fromJson(jsonDecode(prefs.getString('p2_fairData')!) as Map<String, dynamic>);
      expect(leo.fromFamily.single.word, word);

      // A second one the same day: not today.
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byKey(const ValueKey('bottle-send')));
      await tester.pumpAndSettle();
      expect(find.text('You sent a bottle today. You can send another tomorrow.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Leo\'s fair lists the bottle from Ana; opening pays 10 and it goes', (tester) async {
      tugPhone(tester);
      SharedPreferences.setMockInitialValues({
        ...saved,
        'playersData': jsonEncode({
          'players': [
            {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
            {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
          ],
          'currentId': 'p2',
          'nextNumber': 3,
        }),
        'wordLevel': 'sprout',
        'p2_wordLevel': 'sprout',
        'p2_fairData': jsonEncode(const FairData(fromFamily: [
          _bottle,
        ]).toJson()),
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [bottleWordsProvider.overrideWith((ref) async => _list)],
        child: const MaterialApp(home: FairScreen()),
      ));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      await container.read(playersProvider.notifier).ready;
      await tester.pumpAndSettle();
      expect(find.text('A bottle from Ana'), findsOneWidget);
      expect(container.read(bottleWaitingProvider), 2, reason: 'today\'s own and the one from Ana');
      await container.read(portfolioProvider.notifier).ready;
      final before = container.read(portfolioProvider).currency;
      await tester.ensureVisible(find.text('Open'));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('A bottle from Ana'), findsOneWidget);
      for (final c in 'OAT'.split('')) {
        await tester.tap(find.byKey(ValueKey('bottle-key-$c')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('bottle-try')));
      await tester.pumpAndSettle();
      expect(find.text('You opened the bottle!'), findsOneWidget);
      expect(find.text('+10 coins'), findsOneWidget);
      expect(container.read(portfolioProvider).currency, before + 10);
      expect(container.read(fairProvider).fromFamily, isEmpty);
      await tester.tap(find.byKey(const ValueKey('bottle-back')));
      await tester.pumpAndSettle();
      expect(find.text('A bottle from Ana'), findsNothing);
      expect(container.read(bottleWaitingProvider), 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('online', () {
    const nanaInfo = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
    const samInfo = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

    Future<(FakeFamilyBackend, FakeFamilyBackend, String)> family(FakeFamilyServer server) async {
      final nana = FakeFamilyBackend(server);
      await nana.signInWithGoogle();
      final f = await nana.createFamily(name: 'The Rivera family', me: nanaInfo);
      final sam = FakeFamilyBackend(server)..googleEmail = 'sam@example.com';
      await sam.signInWithGoogle();
      await sam.requestToJoin(
          family: (await sam.findFamily(f.code))!, code: f.code, me: samInfo, birthYear: 1990, group: AgeGroup.adult);
      await nana.approve(f.id, (await nana.watchFamily(f.id).first)!.requests.single);
      return (nana, sam, f.id);
    }

    test('a bottle note is its own kind: not in the day notes, kept by the clean-up, 3 at most', () async {
      SharedPreferences.setMockInitialValues({});
      final server = FakeFamilyServer();
      final (nanaB, samB, fid) = await family(server);
      SharedPreferences.setMockInitialValues({'familyOnlineData': jsonEncode({'familyId': fid})});
      final clock = DateTime.utc(2026, 12, 1, 9);
      final nana = FamilyOnlineController(backend: Future.value(nanaB), prefix: '', clock: () => clock);
      await nana.ready;
      await _settle();
      final sam = samB.account!.uid;
      for (final w in ['BOAT', 'BEAT', 'BOLT']) {
        expect(await nana.sendBottle(sam, w), BottleSend.sent);
      }
      expect(await nana.sendBottle(sam, 'BAIT'), BottleSend.full);
      await _settle();
      expect(nana.state.bottles, hasLength(3));
      expect(nana.state.notes.where((n) => n.kind == NoteKind.bottle), isEmpty);
      // A week on, the clean-up leaves them.
      await samB.cleanUpNotes(fid, ['2026-12-08']);
      expect(nanaB.allNotes(fid).where((n) => n.kind == NoteKind.bottle), hasLength(3));
      // The receiver deletes one once opened.
      final one = nanaB.allNotes(fid).first;
      await samB.deleteNote(fid, one.id);
      expect(nanaB.allNotes(fid), hasLength(2));
      nana.dispose();
    });

    testWidgets("Sam's fair lists Nana's bottle; he opens it and the server drops it", (tester) async {
      tugPhone(tester);
      late FakeFamilyBackend samB, nanaB;
      late String fid;
      await tester.runAsync(() async {
        final server = FakeFamilyServer()..now = DateTime.now;
        final (n, s, f) = await family(server);
        nanaB = n;
        samB = s;
        fid = f;
        await n.sendNote(
            f,
            FamilyNote(
                kind: NoteKind.bottle, from: n.account!.uid, to: s.account!.uid, day: _today(), word: 'BOAT'));
      });
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': jsonEncode({'familyId': fid}),
        'wordLevel': 'sprout',
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          bottleWordsProvider.overrideWith((ref) async => _list),
          familyBackendFactoryProvider.overrideWithValue((id) async => samB),
        ],
        child: const MaterialApp(home: FairScreen()),
      ));
      final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(_settle);
        await tester.pumpAndSettle();
      }
      expect(find.text('A bottle from Nana'), findsOneWidget);
      expect(container.read(bottleWaitingProvider), 2);
      await container.read(portfolioProvider.notifier).ready;
      final before = container.read(portfolioProvider).currency;
      await tester.ensureVisible(find.text('Open'));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      for (final c in 'OAT'.split('')) {
        await tester.tap(find.byKey(ValueKey('bottle-key-$c')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('bottle-try')));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(_settle);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(find.text('You opened the bottle!'), findsOneWidget);
      expect(container.read(portfolioProvider).currency, before + 10);
      expect(nanaB.allNotes(fid).where((n) => n.kind == NoteKind.bottle), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}

const _bottle = FamilyBottle(id: 'b1', from: 'p1', fromName: 'Ana', word: 'BOAT');

/// Today's own bottle, already open.
class _Done {
  const _Done();

  BottleSave save(String day) =>
      BottleSave(day: day, letters: 5, guesses: [bottleWordFor(DateTime.now(), 5, _list).word], done: true, found: true, paid: true);
}
