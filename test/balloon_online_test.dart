// spec-29 commit 5: Big Balloon between the members of an online family, on the
// fake server (which follows the same rules as firebase/firestore.rules).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/big_balloon.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

const _nana = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
const _sam = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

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

Balloon _start({int goal = 1, List<BalloonLink>? links}) => Balloon(
      id: 'b1',
      number: 1,
      weekKey: _week,
      theme: _theme.id,
      goal: goal,
      links: links ?? [BalloonLink(word: _tail, by: kBalloonGame, day: _week, bags: 0)],
    );

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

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

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  late FakeFamilyServer server;
  setUp(() {
    PlayerKeys.prefix = '';
    server = FakeFamilyServer();
  });

  test('the server keeps links in order, one a day each, and refuses anything odd', () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, sam, fid) = await _family(server);
    expect(await nana.changeBalloon(fid, (c) => c == null ? _start(goal: 3) : null), isTrue);
    expect(await sam.changeBalloon(fid, (c) => c == null ? _start(goal: 9) : null), isFalse, reason: 'one stays');
    expect((await sam.watchBalloon(fid).first)!.goal, 3);

    BalloonLink link(FakeFamilyBackend who, String word, {int bags = 1}) =>
        BalloonLink(word: word, by: who.account!.uid, day: _today, bags: bags);
    Balloon plus(Balloon c, BalloonLink l, {bool? done}) =>
        c.copyWith(links: [...c.links, l], done: done ?? (c.bags + l.bags >= c.goal));

    // Sam adds a link starting with the last letter.
    expect(await sam.changeBalloon(fid, (c) => plus(c!, link(sam, '${_l}OAD', bags: 2))), isTrue);
    final one = (await nana.watchBalloon(fid).first)!;
    expect(one.links.length, 2);
    expect(one.bags, 2);
    expect(one.done, isFalse);

    // Refusals: someone else's link, a wrong start, a second link the same day,
    // bags that don't add up.
    expect(() => nana.changeBalloon(fid, (c) => plus(c!, link(sam, 'DOGS'))), throwsStateError);
    expect(() => nana.changeBalloon(fid, (c) => plus(c!, link(nana, 'CATS'))), throwsStateError);
    expect(() => sam.changeBalloon(fid, (c) => plus(c!, link(sam, 'DOGS'))), throwsStateError);
    expect(() => nana.changeBalloon(fid, (c) => plus(c!, link(nana, 'DOGS', bags: 3))), throwsStateError);
    expect(() => nana.changeBalloon(fid, (c) => plus(c!, link(nana, 'DOGS'), done: false)), throwsStateError);

    // The last sandbag finishes it, and a finished balloon takes no more links.
    expect(await nana.changeBalloon(fid, (c) => plus(c!, link(nana, 'DOGS'))), isTrue);
    expect((await sam.watchBalloon(fid).first)!.done, isTrue);
    expect(() => sam.changeBalloon(fid, (c) => c!.copyWith(links: [...c.links, link(sam, 'SEAL')])), throwsStateError);
  });

  test('an unfinished balloon rolls into a later week; a finished one gives way to the next', () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, sam, fid) = await _family(server);
    await nana.changeBalloon(fid, (c) => c == null ? _start(goal: 3) : null);
    final rolled = await sam.changeBalloon(fid, (c) => rollWeek(c!, '${DateTime.now().year + 1}-01-05', people: 2));
    expect(rolled, isTrue);
    final b = (await nana.watchBalloon(fid).first)!;
    expect(b.carried, 1);
    expect(b.links.length, 1);
    expect(() => sam.changeBalloon(fid, (c) => c!.copyWith(weekKey: '2000-01-03', carried: 2)), throwsStateError);

    final (nana2, sam2, fid2) = await _family(FakeFamilyServer());
    await nana2.changeBalloon(fid2, (c) => c == null ? _start() : null);
    expect(
        await sam2.changeBalloon(
            fid2,
            (c) => c!.copyWith(
                links: [...c.links, BalloonLink(word: '${_l}AB', by: sam2.account!.uid, day: _today, bags: 1)], done: true)),
        isTrue);
    final next = Balloon(
        id: 'b2',
        number: 2,
        weekKey: '${DateTime.now().year + 1}-01-05',
        theme: _theme.id,
        goal: 8,
        links: [BalloonLink(word: _tail, by: kBalloonGame, day: _week, bags: 0)],
        prev: (await nana2.watchBalloon(fid2).first)!);
    expect(await nana2.changeBalloon(fid2, (c) => c != null && c.done ? next : null), isTrue);
    final after = (await sam2.watchBalloon(fid2).first)!;
    expect(after.number, 2);
    expect(after.prev!.links.length, 2);
  });

  group('the fair', () {
    Future<(ProviderContainer, FakeFamilyBackend, String)> asSam(WidgetTester tester) async {
      tugPhone(tester, const Size(411, 891));
      await tester.pumpWidget(const SizedBox());
      final (nana, sam, fid) = await tester.runAsync(() => _family(server)) as (FakeFamilyBackend, FakeFamilyBackend, String);
      await tester.runAsync(() => nana.changeBalloon(fid, (c) => c == null ? _start() : null));
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': '{"familyId":"$fid","birthYear":1990,"group":"adult"}',
        'wordLevel': 'sprout',
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          familyBackendFactoryProvider.overrideWithValue((id) async => sam),
          balloonDataProvider.overrideWith((ref) async => _data()),
          definitionServiceProvider.overrideWithValue(DefinitionService(
            localMeanings: () async => {for (final w in _everyday) w.toLowerCase(): 'A meaning of $w.'},
          )),
        ],
        child: const MaterialApp(home: FairScreen()),
      ));
      await tester.pumpAndSettle();
      final c = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
      await tester.runAsync(() async {
        await c.read(familyOnlineProvider.notifier).ready;
        await _settle();
      });
      await tester.pumpAndSettle();
      return (c, nana, fid);
    }

    testWidgets('Sam adds the last sandbag: lift-off for Sam, then Nana, each paid 15 once', (tester) async {
      final (c, nana, fid) = await asSam(tester);
      expect(c.read(balloonTableProvider).mode, BalloonMode.online);
      expect(c.read(balloonWaitingProvider), 1);
      await c.read(portfolioProvider.notifier).ready;
      final before = c.read(portfolioProvider).currency;

      await openTent(tester, 'balloon', 'balloon-open');
      await tester.ensureVisible(find.byKey(const ValueKey('balloon-open')));
      await tester.tap(find.byKey(const ValueKey('balloon-open')));
      await tester.pumpAndSettle();
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();

      final b0 = c.read(balloonTableProvider).balloon!;
      final hand = c.read(fairProvider).balloonHand!.letters.split('');
      final word = playableWords(b0, hand, BalloonWords(_everyday)).first;
      final taken = <int>[];
      for (final ch in word.substring(1).split('')) {
        final i = [for (var k = 0; k < hand.length; k++) k].firstWhere((k) => hand[k] == ch && !taken.contains(k));
        taken.add(i);
        await tester.tap(find.byKey(ValueKey('balloon-tile-$i')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('balloon-add')));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();

      final onServer = await tester.runAsync(() => nana.watchBalloon(fid).first);
      expect(onServer!.done, isTrue);
      expect(onServer.links.last.word, word);
      expect(onServer.links.last.by, c.read(familyOnlineProvider).account!.uid);
      expect(find.byKey(const ValueKey('balloon-lifted')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('balloon-hooray')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('balloon-back-fair')));
      await tester.pumpAndSettle();
      expect(c.read(portfolioProvider).currency, before + 15);
      expect(c.read(balloonWaitingProvider), 0);
      expect(tester.takeException(), isNull);
    });
  });
}
