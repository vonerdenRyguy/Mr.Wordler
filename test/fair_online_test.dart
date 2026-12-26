// spec-21 commit 5: Word Bridge between members of an online family, on the
// fake server (which follows the same rules as firebase/firestore.rules).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/fair/word_bridge_screen.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;
import 'fair_test_helpers.dart';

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

final _rules = BridgeRules(
  BridgeWords(['CATS', 'COAT', 'CAST', 'COST', 'TACO']),
  bundled: const [BridgeWord('CATS', 'Furry pets that purr, more than one.')],
);

const _game = BridgeGame(length: 4, hands: [
  ['C', 'A', 'X', 'Q', 'Z'],
  ['T', 'S', 'O', 'E', 'R'],
]);

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);
  var clock = DateTime.utc(2026, 11, 27, 9);

  test('saved fields come back the same; anything odd reads as nothing', () {
    final b = OnlineBridge.start(id: 'x', a: 'u1', b: 'u2', game: _game).withGame(_rules.lay(_game, ['C', 'A']).game!);
    final back = OnlineBridge.fromData('x', b.toData(), movedAt: 5)!;
    expect(jsonEncode(back.game.toJson()), jsonEncode(b.game.toJson()));
    expect(back.startA, 'CAXQZ');
    expect(back.toData()['owners'], ['u1', 'u2']);
    expect(OnlineBridge.fromData('x', {...b.toData(), 'planks': 'c4'}), isNull);
    expect(OnlineBridge.fromData('x', {...b.toData(), 'by': '0'}), isNull);
    expect(OnlineBridge.fromData('x', {...b.toData(), 'length': 9}), isNull);
    expect(onlineBridgeId('zed', 'amy', 3), 'amy_zed_3');
    expect(onlineBridgeNumber('amy_zed_3'), 3);
  });

  group('on the server', () {
    late FakeFamilyServer server;
    late FakeFamilyBackend nana, sam;
    late String fid;
    setUp(() async {
      server = FakeFamilyServer()..now = () => clock;
      (nana, sam, fid) = await _family(server);
    });

    OnlineBridge make(String id, String a, String b) => OnlineBridge.start(id: id, a: a, b: b, game: _game);

    test('two phones starting at once land on the same bridge', () async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final first = await nana.startBridge(fid, partner: s, from: 0, make: (id) => make(id, n, s));
      final second = await sam.startBridge(fid, partner: n, from: 0, make: (id) => make(id, s, n));
      expect(second.id, first.id);
      expect(second.a, n, reason: 'Nana got there first, so she starts');
      expect(nana.allBridges(fid), hasLength(1));
    });

    test('only on your turn; Mr. W may help after 20 hours or once they left', () async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final b = await nana.startBridge(fid, partner: s, from: 0, make: (id) => make(id, n, s));
      final laid = _rules.lay(_game, ['C', 'A']).game!;
      await expectLater(sam.changeBridge(fid, b.id, (x) => x.withGame(laid)), throwsStateError, reason: "Nana's turn");
      await nana.changeBridge(fid, b.id, (x) => x.withGame(laid));
      await expectLater(nana.changeBridge(fid, b.id, (x) => x), throwsStateError, reason: "now it's Sam's");
      clock = clock.add(const Duration(hours: 20));
      final helped = await nana.changeBridge(fid, b.id, (x) => x.withGame(_rules.lay(x.game, ['T', 'S']).game!));
      expect(helped!.game.word, 'CATS');
      await expectLater(sam.changeBridge(fid, b.id, (x) => x), throwsStateError, reason: 'a finished bridge stays');

      // A second bridge, and Sam leaves: Nana can be helped at once.
      final b2 = await nana.startBridge(fid, partner: s, from: 1, make: (id) => make(id, n, s));
      expect(b2.id, isNot(b.id));
      await nana.changeBridge(fid, b2.id, (x) => x.withGame(laid));
      await sam.leave(fid);
      expect((await nana.changeBridge(fid, b2.id, (x) => x.withGame(_rules.lay(x.game, ['T', 'S']).game!)))!.game.done,
          isTrue);
    });

    test('who, how long and the starting letters never change', () async {
      final n = nana.account!.uid, s = sam.account!.uid;
      final b = await nana.startBridge(fid, partner: s, from: 0, make: (id) => make(id, n, s));
      await expectLater(
        nana.changeBridge(
            fid, b.id, (x) => OnlineBridge(id: x.id, a: x.a, b: x.b, game: x.game, startA: 'EEEEE', startB: x.startB)),
        throwsStateError,
      );
      await expectLater(
        nana.startBridge(fid, partner: s, from: 5, make: (id) => OnlineBridge.start(id: id, a: s, b: n, game: _game)),
        throwsStateError,
        reason: 'you are always seat a of a bridge you start',
      );
    });
  });

  test('the controller: a move, a stale move refused, old finished bridges tidied', () async {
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

    final b = (await nana.startBridge(samB.account!.uid, _game))!;
    await _settle();
    expect(sam.state.bridges.single.id, b.id);
    expect(sam.state.bridges.single.turnOf(samB.account!.uid), isFalse);
    final laid = _rules.lay(_game, ['C', 'A']).game!;
    expect(await nana.moveBridge(b.id, _game, laid), isNotNull);
    await _settle();
    expect(sam.state.bridges.single.turnOf(samB.account!.uid), isTrue);
    // Sam's phone still had the old bridge: refused, nothing changes.
    expect(await sam.moveBridge(b.id, _game, laid), isNull);
    final done = _rules.lay(laid, ['T', 'S']).game!;
    expect(await sam.moveBridge(b.id, laid, done), isNotNull);
    expect(nanaB.allBridges(fid).single.game.word, 'CATS');
    nana.dispose();
    sam.dispose();

    // A week later, opening the family tidies it away.
    clock = clock.add(const Duration(days: 8));
    final later = FamilyOnlineController(backend: Future.value(nanaB), prefix: '', clock: () => clock);
    await later.ready;
    await _settle();
    expect(nanaB.allBridges(fid), isEmpty);
    later.dispose();
  });

  testWidgets("Sam's fair lists Nana's bridge; Sam finishes it and collects 10 once", (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late FakeFamilyBackend samB;
    late String fid;
    await tester.runAsync(() async {
      final server = FakeFamilyServer()..now = DateTime.now;
      final (nanaB, sb, f) = await _family(server);
      samB = sb;
      fid = f;
      final n = nanaB.account!.uid, s = sb.account!.uid;
      final b = await nanaB.startBridge(fid,
          partner: s, from: 0, make: (id) => OnlineBridge.start(id: id, a: n, b: s, game: _game));
      await nanaB.changeBridge(fid, b.id, (x) => x.withGame(_rules.lay(x.game, ['C', 'A']).game!));
    });
    SharedPreferences.setMockInitialValues({
      'familyOnlineData': jsonEncode({'familyId': fid}),
      'wordLevel': 'sprout',
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        bridgeRulesProvider.overrideWith((ref) async => _rules),
        familyBackendFactoryProvider.overrideWithValue((id) async => samB),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    final container = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
    }
    expect(container.read(fairWaitingGamesProvider).length, 1);
    expect(find.text('Bridge with Nana · CA _ _'), findsOneWidget);
    await container.read(portfolioProvider.notifier).ready;
    final before = container.read(portfolioProvider).currency;

    await tester.ensureVisible(find.text('Play').first);

    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(find.byType(WordBridgeScreen), findsOneWidget);
    expect(find.text('Nana has'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bridge-hand-0'))); // T
    await tester.tap(find.byKey(const ValueKey('bridge-hand-1'))); // S
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bridge-lay')));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(_settle);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('You built it together!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to fair'));
    await tester.pumpAndSettle();
    expect(find.text('You built it together!'), findsNothing, reason: 'paid once');
    expect(container.read(portfolioProvider).currency, before + kBridgeCoins);
    expect(container.read(fairWaitingGamesProvider).length, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
