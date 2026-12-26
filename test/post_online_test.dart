// spec-30 commit 5: Picture Post between the members of an online family, on
// the fake server (which follows the same rules as firebase/firestore.rules).

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/picture_post.dart';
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

const _pics = ['cat', 'yarn', 'fish', 'mouse', 'dog', 'soccer-ball', 'house', 'paw-prints', 'apple', 'tree'];

PostData _data() => PostData(
      words: const [
        PostWord(word: 'CAT', meaning: 'A small furry pet.', good: ['yarn', 'fish'], own: 'cat'),
        PostWord(word: 'DOG', meaning: 'A pet that barks.', good: ['paw-prints', 'soccer-ball'], own: 'dog'),
        PostWord(word: 'HOUSE', meaning: 'A home.', good: ['tree', 'apple', 'mouse']),
      ],
      pictures: [for (final p in _pics) PostPicture(id: p, name: p)],
    );

final Set<String> _real = {'CAT', 'ACT', 'DOG', 'GOD'};

Post _post(String id, String from, String to, {List<String> sent = const ['yarn'], int tries = 0}) => Post(
    id: id, from: from, to: to, word: 'CAT', offered: _pics.take(6).toList(), sent: sent, letters: 'CAT', tries: tries);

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
  late DateTime clock;
  setUp(() {
    PlayerKeys.prefix = '';
    clock = DateTime.now().toUtc();
    server = FakeFamilyServer()..now = () => clock;
  });

  test('the server keeps posts between two members and refuses anything odd', () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, sam, fid) = await _family(server);
    final id = onlinePostId(nana.account!.uid, sam.account!.uid, 1);
    final base = _post(id, nana.account!.uid, sam.account!.uid);
    await nana.createPost(fid, OnlinePost(post: base));
    expect((await sam.watchPosts(fid).first).single.post.sent, ['yarn']);

    // Sending: only as yourself, to another member, 1-2 offered pictures, fresh.
    final other = onlinePostId(nana.account!.uid, sam.account!.uid, 2);
    expect(() => sam.createPost(fid, OnlinePost(post: _post(other, nana.account!.uid, sam.account!.uid))), throwsStateError);
    expect(() => nana.createPost(fid, OnlinePost(post: _post(other, nana.account!.uid, nana.account!.uid))), throwsStateError);
    expect(() => nana.createPost(fid, OnlinePost(post: _post(other, nana.account!.uid, sam.account!.uid, sent: ['yarn', 'fish', 'cat']))),
        throwsStateError);
    expect(() => nana.createPost(fid, OnlinePost(post: _post(other, nana.account!.uid, sam.account!.uid, sent: ['rocket']))),
        throwsStateError);
    expect(() => nana.createPost(fid, OnlinePost(post: _post(other, nana.account!.uid, sam.account!.uid, tries: 1))), throwsStateError);
    expect(() => nana.createPost(fid, OnlinePost(post: base)), throwsStateError, reason: 'already there');

    // Spelling: one try at a time, hint once, the word's fields never change.
    expect(() => sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(tries: 2))), throwsStateError);
    expect(() => nana.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(done: true, spelled: true))), throwsStateError,
        reason: 'the sender cannot spell it before 20 hours');
    expect(() => sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(sent: ['fish']))), throwsStateError);
    expect(() => sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(done: true))), throwsStateError,
        reason: 'done only once spelled or out of tries');
    final wrong = await sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(tries: 1, hintUsed: true)));
    expect(wrong!.post.tries, 1);
    expect(() => sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(hintUsed: false))), throwsStateError);
    final done = await sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(done: true, spelled: true)));
    expect(done!.post.stars, 1);
    expect(() => sam.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(tries: 2))), throwsStateError,
        reason: 'a finished post never changes');

    // Clearing: either of the two.
    await nana.deletePost(fid, id);
    expect(await sam.watchPosts(fid).first, isEmpty);
  });

  test("Mr. W spells for a speller who has been away 20 hours, and never fails", () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, sam, fid) = await _family(server);
    final id = onlinePostId(nana.account!.uid, sam.account!.uid, 1);
    await nana.createPost(fid, OnlinePost(post: _post(id, nana.account!.uid, sam.account!.uid)));
    clock = clock.add(const Duration(hours: 19));
    expect(() => nana.changePost(fid, id, (n) => OnlinePost(post: n.post.copyWith(done: true, spelled: true))), throwsStateError);
    clock = clock.add(const Duration(hours: 2));
    final data = _data();
    final spelled = mrWSpell(data, (await nana.watchPosts(fid).first).single.post, (w) => _real.contains(w), _FixedRandom());
    final saved = await nana.changePost(fid, id, (n) => OnlinePost(post: spelled));
    expect(saved!.post.spelled, isTrue);
    expect(saved.post.done, isTrue);
    // And a post to someone who has left: the sender can spell it at once.
    final id2 = onlinePostId(nana.account!.uid, sam.account!.uid, 2);
    await nana.createPost(fid, OnlinePost(post: _post(id2, nana.account!.uid, sam.account!.uid)));
    await sam.leave(fid);
    final spelled2 = mrWSpell(data, (await nana.watchPosts(fid).first).firstWhere((p) => p.id == id2).post, (w) => _real.contains(w), _FixedRandom());
    expect((await nana.changePost(fid, id2, (n) => OnlinePost(post: spelled2)))!.post.spelled, isTrue);
  });

  group('the fair', () {
    Future<(ProviderContainer, FakeFamilyBackend, FakeFamilyBackend, String)> asSam(WidgetTester tester,
        {void Function(FakeFamilyBackend nana, FakeFamilyBackend sam, String fid)? before}) async {
      tugPhone(tester, const Size(411, 891));
      await tester.pumpWidget(const SizedBox());
      final (nana, sam, fid) = await tester.runAsync(() => _family(server)) as (FakeFamilyBackend, FakeFamilyBackend, String);
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': '{"familyId":"$fid","birthYear":1990,"group":"adult"}',
        'wordLevel': 'sprout',
        'reduceMotion': true,
      });
      before?.call(nana, sam, fid);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          familyBackendFactoryProvider.overrideWithValue((id) async => sam),
          postDataProvider.overrideWith((ref) async => _data()),
          postIsWordProvider.overrideWith((ref) async => (w) => _real.contains(w.toUpperCase())),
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
      return (c, nana, sam, fid);
    }

    testWidgets('Nana sent Sam a post: he spells it, both collect once, he sends one back', (tester) async {
      late String fid0;
      final (c, nana, sam, fid) = await asSam(tester);
      fid0 = fid;
      final nanaId = nana.account!.uid;
      final samId = sam.account!.uid;
      await tester.runAsync(() => nana.createPost(fid0, OnlinePost(post: _post(onlinePostId(nanaId, samId, 1), nanaId, samId))));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      expect(c.read(postTableProvider).mode, PostMode.online);
      await lookAt(tester, 'post');
      expect(onSheet('Nana sent you a post.'), findsOneWidget);
      expect(c.read(postWaitingProvider), 1);
      await c.read(portfolioProvider.notifier).ready;
      final before = c.read(portfolioProvider).currency;

      await openTent(tester, 'post', 'post-open');
      await tester.ensureVisible(find.byKey(const ValueKey('post-open')));
      await tester.tap(find.byKey(const ValueKey('post-open')));
      await tester.pumpAndSettle();
      final post = c.read(postTableProvider).incoming(nanaId)!;
      final taken = <int>[];
      for (final ch in post.word.split('')) {
        final i = [for (var k = 0; k < post.letters.length; k++) k].firstWhere((k) => post.letters[k] == ch && !taken.contains(k));
        taken.add(i);
        await tester.tap(find.byKey(ValueKey('post-tile-$i')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('post-check')));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      final onServer = await tester.runAsync(() => nana.watchPosts(fid0).first);
      expect(onServer!.single.post.done, isTrue);
      expect(onServer.single.post.spelled, isTrue);
      expect(find.text('You spelled it!'), findsOneWidget);
      expect(find.text('+10 coins'), findsOneWidget);
      expect(c.read(portfolioProvider).currency, before + 10);

      // Send one back: a new post, on the server once it is sent.
      await tester.tap(find.byKey(const ValueKey('post-send-back')));
      await tester.pumpAndSettle();
      final draft = c.read(postTableProvider).draft(nanaId)!;
      expect(onlinePostNumber(draft.id), greaterThan(1), reason: 'a new number, never one paid before');
      expect(draft.letters.length, greaterThan(draft.word.length - 1));
      await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered.first}')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('post-send')));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      expect(find.text('Your post is on its way to Nana.'), findsOneWidget);
      final posts = await tester.runAsync(() => nana.watchPosts(fid0).first);
      expect(posts!.where((p) => !p.post.done).single.post.from, samId);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a quiet speller: Ask Mr. W to help after 20 hours', (tester) async {
      final (c, nana, sam, fid) = await asSam(tester);
      final nanaId = nana.account!.uid;
      final samId = sam.account!.uid;
      // Sam sent Nana a post; she has not spelled it.
      await tester.runAsync(() => sam.createPost(fid, OnlinePost(post: _post(onlinePostId(nanaId, samId, 1), samId, nanaId))));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      await lookAt(tester, 'post');
      expect(onSheet('Waiting for Nana to spell it.'), findsOneWidget);
      await openTent(tester, 'post', 'post-open');
      await tester.ensureVisible(find.byKey(const ValueKey('post-open')));
      await tester.tap(find.byKey(const ValueKey('post-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('post-mrw-helps')), findsNothing, reason: 'too soon');
      await tester.tap(find.byKey(const ValueKey('post-back-fair')));
      await tester.pumpAndSettle();

      // The phone's own clock is what the button reads: a day later.
      // (The helper is offered from the post's server time.)
      clock = clock.add(const Duration(hours: 21));
      final p = c.read(familyOnlineProvider).posts.single;
      expect(p.mrWCanHelp(samId, DateTime.fromMillisecondsSinceEpoch(clock.millisecondsSinceEpoch), partnerInFamily: true), isTrue);
      expect(p.mrWCanHelp(samId, DateTime.fromMillisecondsSinceEpoch(clock.millisecondsSinceEpoch - 3 * 3600 * 1000), partnerInFamily: true), isFalse);
      expect(p.mrWCanHelp(nanaId, DateTime.fromMillisecondsSinceEpoch(clock.millisecondsSinceEpoch), partnerInFamily: true), isFalse,
          reason: 'only the sender asks');
    });

    testWidgets('after 20 hours the button is there; Mr. W spells it and it finishes', (tester) async {
      final (c, nana, sam, fid) = await asSam(tester);
      final nanaId = nana.account!.uid;
      final samId = sam.account!.uid;
      final now = DateTime.now().toUtc();
      clock = now.subtract(const Duration(hours: 21));
      await tester.runAsync(() => sam.createPost(fid, OnlinePost(post: _post(onlinePostId(nanaId, samId, 1), samId, nanaId))));
      clock = now;
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      await openTent(tester, 'post', 'post-open');
      await tester.ensureVisible(find.byKey(const ValueKey('post-open')));
      await tester.tap(find.byKey(const ValueKey('post-open')));
      await tester.pumpAndSettle();
      expect(find.text('Nana has been quiet for a while.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('post-mrw-helps')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      final posts = await tester.runAsync(() => nana.watchPosts(fid).first);
      expect(posts!.single.post.done, isTrue);
      expect(posts.single.post.spelled, isTrue);
      expect(find.text('Nana spelled it!'), findsOneWidget);
      expect(c.read(postWaitingProvider), 0, reason: 'seeing the result collects it');
    });
  });
}

class _FixedRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}
