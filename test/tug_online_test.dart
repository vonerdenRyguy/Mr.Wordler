// spec-25 commit 5: Tug of Words between members of an online family, on the
// fake server (which follows the same rules as firebase/firestore.rules).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

Future<void> _settle() async {
  for (int i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const _nana = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
const _sam = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

Future<(FakeFamilyBackend nana, FakeFamilyBackend sam, String fid)> _family(FakeFamilyServer server) async {
  final nana = FakeFamilyBackend(server);
  await nana.signInWithGoogle();
  final f = await nana.createFamily(name: 'The Rivera family', me: _nana);
  final sam = FakeFamilyBackend(server)..googleEmail = 'sam@example.com';
  await sam.signInWithGoogle();
  await sam.requestToJoin(
      family: (await sam.findFamily(f.code))!, code: f.code, me: _sam, birthYear: 1990, group: AgeGroup.adult);
  await nana.approve(f.id, (await nana.watchFamily(f.id).first)!.requests.single);
  return (nana, sam, f.id);
}

TugGame _deal(String id, String a, String b, {int turn = 0}) =>
    tugGame(id, seats: [(a, '', WordLevel.wordsmith), (b, '', WordLevel.sprout)], turn: turn);

TugGame _play(TugGame g, String word) => tugRules.play(g, word, FixedRandom(0)).game!;

void main() {
  setUpAll(loadAppFonts);
  var clock = DateTime.utc(2026, 12, 1, 9);

  test('saved fields come back the same; anything odd reads as nothing', () {
    final t = OnlineTug(_play(_deal('x', 'u1', 'u2'), 'TRAIN'));
    final data = t.toData();
    final back = OnlineTug.fromData('x', data, movedAt: 5)!;
    expect(jsonEncode(back.toData()), jsonEncode(data));
    expect(back.game.moves, [const TugMove(0, 'TRAIN', 2)]);
    expect(back.game.seats[1].level, WordLevel.sprout);
    expect(data['moves'], ['0:2:TRAIN']);
    expect(data['turns'], 1);
    expect(data.keys, containsAll(['a', 'b', 'levelA', 'levelB', 'handA', 'handB', 'marker', 'turn', 'done']));
    expect(OnlineTug.fromData('x', {...data, 'handA': 'abc'}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'marker': 9}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'levelB': 'giant'}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'moves': ['2:9:x']}), isNull);
    final swapped = OnlineTug(tugRules.newLetters(_deal('x', 'u1', 'u2'), FixedRandom(0))!);
    expect(OnlineTug.fromData('x', swapped.toData())!.game.moves.single.newLetters, isTrue);
  });

  group('on the server', () {
    late FakeFamilyServer server;
    late FakeFamilyBackend nana, sam;
    late String fid, n, s;
    setUp(() async {
      server = FakeFamilyServer()..now = () => clock;
      (nana, sam, fid) = await _family(server);
      n = nana.account!.uid;
      s = sam.account!.uid;
    });

    Future<OnlineTug> start(FakeFamilyBackend by, String me, String partner, {int from = 0, int turn = 0}) =>
        by.startTug(fid,
            partner: partner, from: from, make: (id) => OnlineTug(_deal(id, me, partner, turn: turn)));

    test('two phones starting at once land on the same match', () async {
      final first = await start(nana, n, s);
      final second = await start(sam, s, n);
      expect(second.id, first.id);
      expect(second.a, n);
      expect(nana.allTugs(fid), hasLength(1));
    });

    test('only on your turn; Mr. W may help after 20 hours or once they left', () async {
      final t = await start(nana, n, s);
      await expectLater(sam.changeTug(fid, t.id, (x) => x.withGame(_play(x.game, 'AT'))), throwsStateError,
          reason: "it's Nana's turn");
      await nana.changeTug(fid, t.id, (x) => x.withGame(_play(x.game, 'AT')));
      await expectLater(nana.changeTug(fid, t.id, (x) => x.withGame(_play(x.game, 'CAT'))), throwsStateError,
          reason: "it's Sam's turn");
      clock = clock.add(const Duration(hours: 20));
      final helped = await nana.changeTug(fid, t.id, (x) => x.withGame(tugRules.mrWMove(x.game, FixedRandom(0))));
      expect(helped!.game.moves, hasLength(2));
      // Sam leaves: Nana can be helped along at once.
      await nana.changeTug(fid, t.id, (x) => x.withGame(tugRules.newLetters(x.game, FixedRandom(0))!));
      await sam.leave(fid);
      expect(
          await nana.changeTug(fid, t.id, (x) => x.withGame(tugRules.newLetters(x.game, FixedRandom(0))!)), isNotNull);
    });

    test('seats, past turns and the other hand never change; a finished match stays', () async {
      final t = await start(nana, n, s);
      Future<void> bad(TugGame Function(TugGame g) change) =>
          expectLater(nana.changeTug(fid, t.id, (x) => x.withGame(change(x.game))), throwsStateError);
      await bad((g) => _play(g, 'AT').copyWith(marker: -1));
      await bad((g) => _play(g, 'AT').copyWith(marker: 4));
      await bad((g) => _play(g, 'AT').copyWith(turn: 0));
      await bad((g) => _play(g, 'AT').copyWith(hands: [g.hands[0], 'ZZZZZZZ'.split('')]));
      await bad((g) => g.copyWith(turn: 1));
      await nana.changeTug(fid, t.id, (x) => x.withGame(_play(x.game, 'TRAIN').copyWith(marker: 3)));
      final over = await sam.changeTug(
          fid, t.id, (x) => x.withGame(tugRules.newLetters(x.game, FixedRandom(0))!.copyWith(marker: 3)));
      expect(over!.game.done, isFalse);
      final won = await nana.changeTug(
          fid,
          t.id,
          (x) => x.withGame(x.game.copyWith(marker: 4, turn: 1, moves: [...x.game.moves, const TugMove(0, 'AN', 1)])));
      expect(won!.game.done, isTrue);
      await expectLater(sam.changeTug(fid, t.id, (x) => x), throwsStateError);
      // The next one has its own number.
      expect((await start(nana, n, s, from: 1)).id, isNot(t.id));
    });

    test('closing the family takes its matches', () async {
      await start(nana, n, s);
      await sam.leave(fid);
      await nana.leave(fid);
      expect(nana.allTugs(fid), isEmpty);
    });
  });

  test('the controller: turns, a stale turn refused, one open match, old ones tidied', () async {
    final server = FakeFamilyServer()..now = () => clock;
    final (nanaB, samB, fid) = await _family(server);
    SharedPreferences.setMockInitialValues({
      'familyOnlineData': jsonEncode({'familyId': fid}),
      'p2_familyOnlineData': jsonEncode({'familyId': fid}),
    });
    final nana = FamilyOnlineController(backend: Future.value(nanaB), prefix: '', clock: () => clock);
    final sam = FamilyOnlineController(backend: Future.value(samB), prefix: 'p2_', clock: () => clock);
    await nana.ready;
    await sam.ready;
    await _settle();
    final n = nanaB.account!.uid, s = samB.account!.uid;

    final t = (await nana.startTug(s, (id) => _deal(id, n, s)))!;
    await _settle();
    expect(sam.state.tugs.single.id, t.id);
    expect(sam.state.tugs.single.turnOf(s), isFalse);
    expect((await sam.startTug(n, (id) => _deal(id, s, n)))!.id, t.id, reason: 'one open match per pair');

    final first = _play(t.game, 'AT');
    expect(await nana.moveTug(t.id, t.game, first), isNotNull);
    await _settle();
    expect(sam.state.tugs.single.turnOf(s), isTrue);
    // Sam's phone still had the old match: refused, nothing changes.
    expect(await sam.moveTug(t.id, t.game, first), isNull);
    final second = _play(sam.state.tugs.single.game, 'CAT');
    expect(await sam.moveTug(t.id, sam.state.tugs.single.game, second), isNotNull);
    await _settle();
    expect(nana.state.tugs.single.game.moves, hasLength(2));
    expect(nanaB.allTugs(fid).single.game.marker, -1);
    // Ended, and a week later opening the family tidies it away.
    await nanaB.changeTug(
        fid,
        t.id,
        (x) => x.withGame(x.game.copyWith(marker: 2, turn: 1, moves: [...x.game.moves, const TugMove(0, 'AN', 3)])));
    await samB.changeTug(
        fid,
        t.id,
        (x) => x.withGame(x.game.copyWith(marker: -1, turn: 0, moves: [...x.game.moves, const TugMove(1, 'OX', 3)])));
    await nanaB.changeTug(
        fid,
        t.id,
        (x) => x.withGame(x.game.copyWith(marker: 2, turn: 1, moves: [...x.game.moves, const TugMove(0, 'IN', 3)])));
    await samB.changeTug(
        fid,
        t.id,
        (x) => x.withGame(x.game.copyWith(marker: -1, turn: 0, moves: [...x.game.moves, const TugMove(1, 'IT', 3)])));
    await nanaB.changeTug(
        fid,
        t.id,
        (x) => x.withGame(x.game.copyWith(marker: 2, turn: 1, moves: [...x.game.moves, const TugMove(0, 'AT', 3)])));
    for (var i = 7; i < kTugTurns; i++) {
      final by = i.isOdd ? samB : nanaB;
      await by.changeTug(fid, t.id, (x) => x.withGame(tugRules.newLetters(x.game, FixedRandom(0))!));
    }
    expect(nanaB.allTugs(fid).single.game.done, isTrue);
    nana.dispose();
    sam.dispose();

    clock = clock.add(const Duration(days: 8));
    final later = FamilyOnlineController(backend: Future.value(nanaB), prefix: '', clock: () => clock);
    await later.ready;
    await _settle();
    expect(nanaB.allTugs(fid), isEmpty);
    later.dispose();
  });

  Future<(FakeFamilyBackend, FakeFamilyBackend, String)> widgetFamily(
      WidgetTester tester, Future<void> Function(FakeFamilyBackend nana, FakeFamilyBackend sam, String fid) more,
      {Duration ago = Duration.zero}) async {
    late FakeFamilyBackend nanaB, samB;
    late String fid;
    await tester.runAsync(() async {
      final server = FakeFamilyServer()..now = () => DateTime.now().subtract(ago);
      (nanaB, samB, fid) = await _family(server);
      await more(nanaB, samB, fid);
      server.now = DateTime.now;
    });
    return (nanaB, samB, fid);
  }

  Future<ProviderContainer> pumpFair(WidgetTester tester, FakeFamilyBackend me, String fid) async {
    SharedPreferences.setMockInitialValues({
      'familyOnlineData': jsonEncode({'familyId': fid}),
      'wordLevel': 'sprout',
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        definitionServiceProvider.overrideWithValue(tugMeanings),
        familyBackendFactoryProvider.overrideWithValue((id) async => me),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
    }
    return container;
  }

  Future<void> pumps(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(_settle);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets("Sam's fair lists Nana's match; Sam wins it and collects 10 once", (tester) async {
    tugPhone(tester);
    final (_, samB, fid) = await widgetFamily(tester, (nana, sam, fid) async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final t = await nana.startTug(fid, partner: s, from: 0, make: (id) => OnlineTug(_deal(id, n, s)));
      // Nana pulls the wrong way for Sam to start close to winning.
      await nana.changeTug(fid, t.id, (x) => x.withGame(tugRules.newLetters(x.game, FixedRandom(0))!));
      await sam.changeTug(
          fid,
          t.id,
          (x) => x.withGame(x.game.copyWith(marker: -3, turn: 0, moves: [...x.game.moves, const TugMove(1, 'OX', 3)])));
      await nana.changeTug(fid, t.id, (x) => x.withGame(x.game.copyWith(
          turn: 1, moves: [...x.game.moves, const TugMove(0)])));
    });
    final container = await pumpFair(tester, samB, fid);
    expect(container.read(fairWaitingProvider), 1);
    expect(find.text('Tug with Nana · turn 4 of 12'), findsOneWidget);
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;

    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(find.text('Nana took new letters'), findsOneWidget);
    expect(find.text('Nana wins here'), findsOneWidget);
    // Sam's end is the right one: the marker is 3 steps toward him.
    expect(find.byKey(const ValueKey('tug-marker-3')), findsOneWidget);
    fitsOneScreen(tester, 'online, your turn');
    final hand = container.read(familyOnlineProvider).tugs.single.game.hands[1];
    expect(hand.join(), 'CATOXSU');
    await tapWord(tester, hand, 'AT');
    await tester.tap(find.byKey(const ValueKey('tug-pull')));
    await pumps(tester);
    expect(find.text('You won this one!'), findsOneWidget);
    expect(find.text('+10 coins for you, +10 for Nana.'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    fitsOneScreen(tester, 'online, the end');
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await pumps(tester);
    expect(find.byType(TugScreen), findsNothing, reason: 'collected already');
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    expect(container.read(fairWaitingProvider), 0);
    expect(container.read(fairProvider).bridgesBuilt, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after your turn you wait; a day later Mr. W can play theirs', (tester) async {
    tugPhone(tester);
    final (_, samB, fid) = await widgetFamily(tester, (nana, sam, fid) async {
      final n = nana.account!.uid, s = sam.account!.uid;
      // Sam pulled first, long ago: now it's Nana's turn.
      final t = await sam.startTug(fid, partner: n, from: 0, make: (id) => OnlineTug(_deal(id, s, n)));
      await sam.changeTug(fid, t.id, (x) => x.withGame(_play(x.game, 'AT')));
    }, ago: const Duration(hours: 21));
    final container = await pumpFair(tester, samB, fid);
    expect(container.read(fairWaitingProvider), 0);
    expect(find.text("Nana's turn"), findsOneWidget);
    await tester.tap(find.text('Look'));
    await tester.pumpAndSettle();
    expect(find.text("Nana's turn now"), findsOneWidget);
    fitsOneScreen(tester, 'online, waiting with help');
    await tester.tap(find.byKey(const ValueKey('tug-ask-mrw')));
    await pumps(tester);
    expect(find.textContaining('Mr. W '), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-pull')), findsOneWidget, reason: 'your turn again');
    expect(container.read(familyOnlineProvider).tugs.single.game.moves, hasLength(2));
    fitsOneScreen(tester, 'online, after help');

    // Pull, and wait for the answer.
    await tester.tap(find.byKey(const ValueKey('tug-new')));
    await pumps(tester);
    expect(find.text("We'll show a red number on Games when Nana has played."), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-ask-mrw')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
