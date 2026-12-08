// spec-25b: Tug of Words between members of an online family, on the fake
// server (which follows the same rules as firebase/firestore.rules).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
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

TugGame _deal(String id, String a, String b, {int first = 0}) =>
    tugGame(id, seats: [(a, '', WordLevel.wordsmith), (b, '', WordLevel.sprout)], first: first);

const _theirRound = [TugPlay(5, 'AT', 1), TugPlay(20, 'TRAIN', 2)];
const _myRound = [TugPlay(3, 'RAT', 2), TugPlay(9, 'ART', 2)];

void main() {
  setUpAll(loadAppFonts);
  var clock = DateTime.utc(2026, 12, 1, 9);

  test('saved fields come back the same; anything odd (or turn-based) reads as nothing', () {
    final t = OnlineTug(_deal('x', 'u1', 'u2', first: 1).withRound(1, _theirRound));
    final data = t.toData();
    final back = OnlineTug.fromData('x', data, movedAt: 5)!;
    expect(jsonEncode(back.toData()), jsonEncode(data));
    expect(back.game.plays[1], _theirRound);
    expect(back.game.seats[1].level, WordLevel.sprout);
    expect(back.game.first, 1);
    expect(data['movesB'], ['5:1:AT', '20:2:TRAIN']);
    expect(data['doneA'], isFalse);
    expect(data.keys, containsAll(['a', 'b', 'owners', 'levelA', 'levelB', 'first', 'letters', 'movesA', 'done']));
    expect(OnlineTug.fromData('x', {...data, 'letters': 'abc'}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'levelB': 'giant'}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'movesA': ['2:9:x']}), isNull);
    expect(OnlineTug.fromData('x', {...data, 'first': 2}), isNull);
    final turnBased = {
      'a': 'u1', 'b': 'u2', 'owners': ['u1', 'u2'], 'levelA': 'wordsmith', 'levelB': 'sprout', //
      'handA': 'TRAINES', 'handB': 'CATOXSU', 'marker': 1, 'turn': 0, 'turns': 0, 'moves': [], 'done': false,
    };
    expect(OnlineTug.fromData('x', turnBased), isNull);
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

    Future<OnlineTug> start(FakeFamilyBackend by, String me, String partner, {int from = 0, int first = 0}) =>
        by.startTug(fid, partner: partner, from: from, make: (id) => OnlineTug(_deal(id, me, partner, first: first)));

    Future<OnlineTug?> play(FakeFamilyBackend by, OnlineTug t, int seat, List<TugPlay> words) =>
        by.changeTug(fid, t.id, (x) => x.withGame(x.game.withRound(seat, words)));

    test('two phones starting at once land on the same match', () async {
      final first = await start(nana, n, s);
      final second = await start(sam, s, n);
      expect(second.id, first.id);
      expect(second.a, n);
      expect(nana.allTugs(fid), hasLength(1));
    });

    test('each plays their own round, in either order; the second one sees the first', () async {
      final t = await start(nana, n, s, first: 1);
      await play(sam, t, 1, _theirRound);
      final seen = nana.allTugs(fid).single.game;
      expect([seen.finished, seen.roundOf], [[false, true], 0]);
      final done = await play(nana, t, 0, _myRound);
      expect(done!.game.done, isTrue);
      expect(done.game.winner, 0);
      await expectLater(play(sam, t, 1, const []), throwsStateError, reason: 'a finished match stays');
    });

    test('Mr. W plays their round after 20 hours, or at once if they have left', () async {
      final t = await start(nana, n, s);
      await expectLater(play(nana, t, 1, _theirRound), throwsStateError, reason: "Sam's round is Sam's to play");
      clock = clock.add(const Duration(hours: 20));
      final helped = await play(nana, t, 1, _theirRound);
      expect(helped!.game.finished, [false, true]);
      // A second match, and Sam leaves: Nana can finish it for him at once.
      final t2 = await start(nana, n, s, from: 1);
      await sam.leave(fid);
      expect((await play(nana, t2, 1, _theirRound))!.game.finished, [false, true]);
    });

    test('nobody plays two rounds at once, rewrites a played one, or changes the letters', () async {
      final t = await start(nana, n, s);
      Future<void> bad(TugGame Function(TugGame g) change, {FakeFamilyBackend? by}) =>
          expectLater((by ?? nana).changeTug(fid, t.id, (x) => x.withGame(change(x.game))), throwsStateError);
      await bad((g) => g.withRound(0, _myRound).withRound(1, _theirRound));
      await bad((g) => tugGame(g.id, seats: [(n, '', WordLevel.wordsmith), (s, '', WordLevel.sprout)], letters: 'ZZZZZZZ')
          .withRound(0, _myRound));
      await bad((g) => g.withRound(0, [for (var i = 0; i < 41; i++) TugPlay(i, 'AT', 1)]));
      await bad((g) => g.withRound(0, const [TugPlay(3, 'AT', 0)]));
      await bad((g) => g.withRound(0, const [TugPlay(3, 'AT', 4)]));
      await bad((g) => g);
      await play(nana, t, 0, _myRound);
      await expectLater(play(nana, t, 0, const [TugPlay(1, 'IN', 1)]), throwsStateError,
          reason: 'a played round stays as it was played');
    });

    test('closing the family takes its matches', () async {
      await start(nana, n, s);
      await sam.leave(fid);
      await nana.leave(fid);
      expect(nana.allTugs(fid), isEmpty);
    });
  });

  test('the controller: your round lands on whatever the server has, once; one open match; old ones tidied',
      () async {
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
    expect(sam.state.tugs.single.turnOf(s), isFalse, reason: 'Nana started it: nothing is waiting on Sam yet');
    expect((await sam.startTug(n, (id) => _deal(id, s, n)))!.id, t.id, reason: 'one open match per pair');

    // Sam's round is sent as his side only, so it lands on top of whatever the server has.
    expect(await nana.finishTugRound(t.id, 0, _myRound), isNotNull);
    final done = await sam.finishTugRound(t.id, 1, _theirRound);
    expect(done!.game.done, isTrue);
    expect(done.game.plays[0], _myRound, reason: "Nana's words are kept");
    expect(nanaB.allTugs(fid).single.game.plays[1], _theirRound);
    // The same round can't be sent twice.
    expect(await sam.finishTugRound(t.id, 1, const [TugPlay(1, 'IN', 1)]), isNull);
    expect(nanaB.allTugs(fid).single.game.plays[1], _theirRound);
    nana.dispose();
    sam.dispose();

    // A week later, opening the family tidies the finished match away.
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

  testWidgets("Sam's fair lists Nana's match; Sam races her pulls, wins and collects 10 once", (tester) async {
    tugPhone(tester);
    final (_, samB, fid) = await widgetFamily(tester, (nana, sam, fid) async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final t = await nana.startTug(fid, partner: s, from: 0, make: (id) => OnlineTug(_deal(id, n, s)));
      await nana.changeTug(fid, t.id, (x) => x.withGame(x.game.withRound(0, const [TugPlay(5, 'AT', 1)])));
    });
    final container = await pumpFair(tester, samB, fid);
    expect(container.read(fairWaitingGamesProvider).length, 1);
    expect(find.text('Tug with Nana · Nana has played'), findsOneWidget);
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;

    await tester.ensureVisible(find.text('Play').first);

    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.text('Your round: 90 seconds'), findsOneWidget);
    expect(find.text("Nana has played. You'll see Nana's pulls on the rope as you play."), findsOneWidget);
    fitsOneScreen(tester, 'online, ready');
    await openTent(tester, 'tug', 'tug-start');
    await tester.tap(find.byKey(const ValueKey('tug-start')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nana 0'), findsOneWidget);
    await pullWord(tester, 'RAT'); // sprout: 3 letters pull 2
    await pullWord(tester, 'ART');
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Nana +1'), findsOneWidget, reason: "her AT lands at 5 seconds");
    fitsOneScreen(tester, 'online, racing');
    await tester.pump(const Duration(seconds: 90));
    await pumps(tester);
    expect(find.text('You won this one!'), findsOneWidget);
    expect(find.text('You 4'), findsOneWidget);
    expect(find.text('Nana 1'), findsOneWidget);
    expect(find.text('+10 coins for you, +10 for Nana.'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    fitsOneScreen(tester, 'online, the end');
    await tester.tap(find.byKey(const ValueKey('tug-back')));
    await pumps(tester);
    expect(find.byType(TugScreen), findsNothing, reason: 'collected already');
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    expect(container.read(fairProvider).bridgesBuilt, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after your round you wait; a day later Mr. W can play theirs', (tester) async {
    tugPhone(tester);
    final (_, samB, fid) = await widgetFamily(tester, (nana, sam, fid) async {
      final n = nana.account!.uid, s = sam.account!.uid;
      // Sam played his round long ago; it is Nana's to play.
      final t = await sam.startTug(fid, partner: n, from: 0, make: (id) => OnlineTug(_deal(id, s, n)));
      await sam.changeTug(fid, t.id, (x) => x.withGame(x.game.withRound(0, const [TugPlay(5, 'AT', 1)])));
    }, ago: const Duration(hours: 21));
    final container = await pumpFair(tester, samB, fid);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    expect(find.text("Tug with Nana · Nana's round"), findsOneWidget);
    await tester.ensureVisible(find.text('Look'));
    await tester.tap(find.text('Look'));
    await tester.pumpAndSettle();
    expect(find.text('Nana is next'), findsOneWidget);
    expect(find.text('Your round: 1 pull'), findsOneWidget);
    fitsOneScreen(tester, 'online, waiting with help');
    await tester.tap(find.byKey(const ValueKey('tug-ask-mrw')));
    await pumps(tester);
    expect(find.textContaining('Mr. W played'), findsNothing, reason: 'the match is over, so the end card shows');
    expect(container.read(familyOnlineProvider).tugs.single.game.done, isTrue);
    expect(find.text('A good match, both of you'), findsOneWidget);
    expect(find.textContaining('coins for you'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('before the day is up you just wait, with the red number promised', (tester) async {
    tugPhone(tester);
    final (_, samB, fid) = await widgetFamily(tester, (nana, sam, fid) async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final t = await sam.startTug(fid, partner: n, from: 0, make: (id) => OnlineTug(_deal(id, s, n)));
      await sam.changeTug(fid, t.id, (x) => x.withGame(x.game.withRound(0, const [TugPlay(5, 'AT', 1)])));
    });
    await pumpFair(tester, samB, fid);
    await tester.ensureVisible(find.text('Look'));
    await tester.tap(find.text('Look'));
    await tester.pumpAndSettle();
    expect(find.text("We'll show a red number on Games when Nana has played."), findsOneWidget);
    expect(find.byKey(const ValueKey('tug-ask-mrw')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
