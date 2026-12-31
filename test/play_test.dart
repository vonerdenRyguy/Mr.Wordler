// Hide the hen and Draw it (Ryan, 2026-12-31): the rules, a family on the fake
// server, and the screens on one phone.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/turn_news.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/play/draw_screens.dart';
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/play/plays.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/planet_news_show.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _nana = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
const _sam = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

PlayTurn _hen(String id, String from, String to, {int x = 20, int y = -30, int at = 0}) =>
    PlayTurn.hen(id: id, from: from, to: to, place: 'BARN', x: x, y: y, at: at);

PlayTurn _drawing(String id, String from, String to, {String word = 'SNAIL', int at = 0}) => PlayTurn.drawing(
    id: id, from: from, to: to, word: word, letters: 'LIANSEBR', ink: InkText.write(const [InkLine(1, [(.1, .1), (.5, .5)])]), at: at);

void main() {
  group('the hen', () {
    test('every hiding place is on the picture and clear of the building', () {
      for (var seed = 0; seed < 400; seed++) {
        for (final (x, y) in henSpots(seed)) {
          expect(x.abs(), lessThanOrEqualTo(kHenReach.$1));
          expect(y.abs(), lessThanOrEqualTo(kHenReach.$2));
          expect(math.sqrt(x * x + y * y), greaterThan(24));
        }
      }
    });

    test('each look says how near it is', () {
      final hen = _hen('hen_a_b_1', 'a', 'b');
      expect(warmthOf(henDistance(hen, 21, -29)), Warmth.found);
      expect(warmthOf(henDistance(hen, 30, -25)), Warmth.hot);
      expect(warmthOf(60), Warmth.cold);
      expect(warmthOf(40, before: 60), Warmth.warmer);
      expect(warmthOf(60, before: 40), Warmth.colder);
    });

    test('her footprints come nearer with every look, but never onto her', () {
      for (final (x, y) in henSpots(5)) {
        final hen = _hen('hen_a_b_$x', 'a', 'b', x: x, y: y);
        double end(int looks) => henDistance(hen, henTracks(hen, looks).last.x, henTracks(hen, looks).last.y);
        expect(end(5), lessThan(end(0)));
        expect(end(50), greaterThan(kHenFound));
        expect(end(50), lessThan(24));
      }
    });
  });

  group('the drawing', () {
    test('comes back from its text as it was', () {
      final rng = math.Random(3);
      final lines = [
        for (var i = 0; i < 6; i++) InkLine(i, [for (var k = 0; k < 30; k++) (rng.nextDouble(), rng.nextDouble())]),
      ];
      final back = InkText.read(InkText.write(lines));
      expect([for (final l in back) l.color], [0, 1, 2, 3, 4, 5]);
      for (final (i, l) in back.indexed) {
        for (final (k, (x, y)) in l.points.indexed) {
          expect(x, closeTo(lines[i].points[k].$1, .001));
          expect(y, closeTo(lines[i].points[k].$2, .001));
        }
      }
      expect(InkText.write(lines), matches(RegExp(r'^[A-Za-z0-9_.-]+$')));
      expect(InkText.read('nonsense!.9'), isEmpty);
    });

    test('its words are real, fit the guesser, and can be spelled', () {
      final rng = math.Random(1);
      for (final level in WordLevel.values) {
        final (low, high) = drawLengths(level);
        for (var i = 0; i < 100; i++) {
          final w = drawWordFor(level, rng);
          expect(w.length, inInclusiveRange(low, high));
          final left = drawLetters(w, rng).split('');
          expect(left.length, kDrawLetters);
          for (final l in w.split('')) {
            expect(left.remove(l), isTrue);
          }
        }
      }
      expect(drawWordFor(WordLevel.sprout, rng, used: kDrawWords), isNotEmpty);
    });
  });

  test('a turn survives being saved, and nonsense is left out', () {
    for (final t in [_hen('hen_a_b_1', 'a', 'b'), _drawing('draw_a_b_1', 'a', 'b').finished(2)]) {
      final data = (jsonDecode(jsonEncode(t.toData())) as Map).cast<String, Object?>();
      final back = PlayTurn.fromData(t.id, data, at: 9)!;
      expect(back.toData(), t.toData());
      expect(back.at, 9);
      expect(PlayTurn.fromData(t.id, {...data, 'to': 'a'}, at: 0), isNull);
      expect(PlayTurn.fromData(t.id, {...data, 'x': 900, 'word': 'no'}, at: 0), isNull);
    }
  });

  test('something new for everyone each day, a hen only where there is a village', () {
    final now = DateTime(2027, 1, 3, 12), ms = now.millisecondsSinceEpoch;
    ({PlayKind kind, String who})? idea(List<PlayTurn> turns, {DateTime? on, bool village = true}) =>
        playIdea(me: 'a', people: const ['b', 'c'], turns: turns, now: on ?? now, hasVillage: (_) => village);
    final first = idea(const [])!, tomorrow = idea(const [], on: now.add(const Duration(days: 1)))!;
    expect(first.who, 'b');
    expect({first.kind, tomorrow.kind}, PlayKind.values.toSet());
    expect(idea(const [], village: false)!.kind, PlayKind.draw);
    expect(idea([_hen('1', 'a', 'b', at: ms)])!.who, 'c', reason: 'b has a hen to find');
    expect(idea([_hen('1', 'a', 'b', at: ms).finished(3)])!.who, 'c', reason: 'found today');
    expect(idea([_hen('1', 'a', 'b'), _hen('2', 'c', 'a')]), isNull);
  });

  test('old hens go, and drawings once ten newer ones hang', () {
    final now = DateTime(2027, 3), day = const Duration(days: 1).inMilliseconds, ms = now.millisecondsSinceEpoch;
    final turns = [
      _hen('h1', 'a', 'b', at: ms - 8 * day).finished(1),
      _hen('h2', 'a', 'b', at: ms - 8 * day),
      _hen('h3', 'a', 'b', at: ms - 2 * day).finished(1),
      for (var i = 0; i < 12; i++) _drawing('d$i', 'a', 'b', at: ms - (5 + i) * day).finished(0),
      _drawing('old', 'a', 'b', at: ms - 61 * day).finished(0),
    ];
    expect(playsToTidy(turns, now), unorderedEquals(['h1', 'd10', 'd11', 'old']));
  });

  test('online: only for each other, answered once, and it makes news', () async {
    SharedPreferences.setMockInitialValues({});
    final server = FakeFamilyServer(), nana = FakeFamilyBackend(server);
    await nana.signInWithGoogle();
    final f = await nana.createFamily(name: 'The Rivera family', me: _nana);
    final sam = FakeFamilyBackend(server)..googleEmail = 'sam@example.com';
    await sam.signInWithGoogle();
    await sam.requestToJoin(
        family: (await sam.findFamily(f.code))!, code: f.code, me: _sam, birthYear: 1990, group: AgeGroup.adult);
    await nana.approve(f.id, (await nana.watchFamily(f.id).first)!.requests.single);
    final uids = [for (final m in (await nana.watchFamily(f.id).first)!.members) m.uid], n = uids[0], s = uids[1];

    final hen = _hen(playId(PlayKind.hen, n, s, 1), n, s);
    await expectLater(sam.createPlay(f.id, hen), throwsStateError, reason: 'Nana hides her own hen');
    await nana.createPlay(f.id, hen);
    await expectLater(nana.createPlay(f.id, hen), throwsStateError, reason: 'once');
    await expectLater(nana.finishPlay(f.id, hen.id, 1), throwsStateError, reason: 'Sam finds her');

    List<TurnNews> news(String uid, List<PlayTurn> plays, [List<String> claimed = const []]) =>
        onlineTurnNews(uid: uid, plays: plays, claimed: claimed, member: (id) => Player(id: id, name: id == n ? 'Nana' : 'Sam', colorIndex: 0));
    var plays = await sam.watchPlays(f.id).first;
    expect(news(s, plays).single.headline, 'Nana hid the hen in your village!');
    expect(news(n, plays), isEmpty);
    await sam.finishPlay(f.id, hen.id, 4);
    await expectLater(sam.finishPlay(f.id, hen.id, 5), throwsStateError, reason: 'once');
    plays = await nana.watchPlays(f.id).first;
    expect(news(s, plays), isEmpty);
    expect(news(n, plays).single.line, startsWith('It took 4 looks.'));
    expect(news(n, plays, [playClaimKey(hen.id)]), isEmpty);
    await sam.deletePlay(f.id, hen.id);
    expect(await nana.watchPlays(f.id).first, isEmpty);
  });

  // ---- On one phone ----

  Future<ProviderContainer> phone(WidgetTester tester, Widget screen, {List<PlayTurn> turns = const []}) async {
    SharedPreferences.setMockInitialValues({'reduceMotion': true});
    tester.view.physicalSize = const Size(411, 891) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final box = ProviderContainer();
    addTearDown(box.dispose);
    await tester.runAsync(() async {
      final p = box.read(playersProvider.notifier);
      await p.ready;
      await p.add(name: 'Max', colorIndex: 2, level: WordLevel.explorer);
      await box.read(phonePlaysProvider.notifier).ready;
      for (final t in turns) {
        await box.read(phonePlaysProvider.notifier).put(t);
      }
      await box.read(fairProvider.notifier).ready;
    });
    await tester.pumpWidget(UncontrolledProviderScope(container: box, child: MaterialApp(home: screen)));
    await tester.pumpAndSettle();
    return box;
  }

  // Lets what is being saved get there.
  Future<void> saved(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('drawing: a word, a finger, and it is sent', (tester) async {
    final box = await phone(tester, const SizedBox());
    final table = box.read(playTableProvider), max = table.people.single;
    await tester.pumpWidget(UncontrolledProviderScope(container: box, child: MaterialApp(home: DrawScreen(to: max))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('draw-other-word')), findsOneWidget);
    final paper = tester.getRect(find.byKey(const ValueKey('draw-paper')));
    await tester.tap(find.byKey(const ValueKey('ink-3')));
    final finger = await tester.startGesture(paper.center);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(8, 5));
    }
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('draw-send')));
    await saved(tester);
    final sent = box.read(phonePlaysProvider).single, line = InkText.read(sent.ink).single;
    expect((sent.from, sent.to, sent.done), (table.me.id, max.id, false));
    expect(line.color, 3);
    expect(line.points.length, 13);
    expect(line.points.first.$1, closeTo(.5, .01));
    expect(find.byKey(const ValueKey('play-pass')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guessing: right letters stay, and it hangs once it is right', (tester) async {
    final box = await phone(tester, const SizedBox());
    final me = box.read(playTableProvider).me.id, max = box.read(playTableProvider).people.single.id;
    final turn = _drawing(playId(PlayKind.draw, me, max, 1), max, me);
    await tester.runAsync(() => box.read(phonePlaysProvider.notifier).put(turn));
    expect(box.read(playWaitingProvider).single.id, turn.id);
    await tester.pumpWidget(UncontrolledProviderScope(container: box, child: MaterialApp(home: GuessScreen(turn: turn))));
    await tester.pumpAndSettle();
    Future<void> letter(String l) async {
      final all = find.byWidgetPredicate((w) => w is LetterTile && w.letter == l);
      await tester.tap(all.last, warnIfMissed: false);
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
    }

    // SNIAL: S, N and L are right and stay.
    for (final l in 'SNIAL'.split('')) {
      await letter(l);
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Not quite. Green letters are right!'), findsOneWidget);
    await letter('A');
    await letter('I');
    await saved(tester);
    expect(find.text('A snail! I guessed it.'), findsOneWidget);
    expect(find.byKey(const ValueKey('play-coins')), findsOneWidget);
    expect(find.byKey(const ValueKey('draw-my-turn')), findsOneWidget);
    expect(box.read(phonePlaysProvider).single.done, isTrue);
    expect(drawingsOf(box.read(playTableProvider).turns, me), hasLength(1));
    expect(box.read(playWaitingProvider), isEmpty, reason: 'mine is over, and Max sees it as Max');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the camera comes down once and stays there', (tester) async {
    const me = Player(id: 'me', name: 'Ryan', colorIndex: 1);
    const mid = 213 * kPlanetBoard + 440;
    final village = PlanetVillage(player: me, slot: 0, letters: const {mid - 1: 'C', mid: 'A', mid + 1: 'T'}, runs: const [], fog: FogMap.empty());
    final planet = PlanetData.of(village);
    var landed = 0;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) => PlanetFlight(
          planet: planet,
          // A new list each time, as a page makes it.
          visit: (slot: 0, word: 'CAT', cells: [mid + landed * 0]),
          folk: const {},
          onThere: () => setState(() => landed++),
        ),
      ),
    ));
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(landed, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
