// spec-30 commit 3: Picture Post on its own with Mr. W: the card, sending, Mr. W
// spelling, spelling a post, refusals, Hint, coins, saving, fitting the screen.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/picture_post.dart';
import 'package:namer_app/fair/post_screen.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

const _pics = ['cat', 'yarn', 'fish', 'mouse', 'dog', 'soccer-ball', 'house', 'paw-prints', 'apple', 'tree'];

PostData _data() => PostData(
      words: const [
        PostWord(word: 'CAT', meaning: 'A small furry pet.', good: ['yarn', 'fish'], own: 'cat'),
        PostWord(word: 'DOG', meaning: 'A pet that barks.', good: ['paw-prints', 'soccer-ball'], own: 'dog'),
      ],
      pictures: [for (final p in _pics) PostPicture(id: p, name: p)],
    );

final Set<String> _real = {'CAT', 'ACT', 'DOG', 'GOD'};

List<String> _perms(String w) {
  if (w.length <= 1) return [w];
  final out = <String>{};
  for (var i = 0; i < w.length; i++) {
    for (final p in _perms(w.substring(0, i) + w.substring(i + 1))) {
      out.add(w[i] + p);
    }
  }
  return out.toList();
}

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved,
      {Size size = const Size(411, 891), Widget home = const FairScreen()}) async {
    tugPhone(tester, size);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues({'wordLevel': 'sprout', 'reduceMotion': true, ...saved});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        postDataProvider.overrideWith((ref) async => _data()),
        postIsWordProvider.overrideWith((ref) async => (w) => _real.contains(w.toUpperCase())),
      ],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Post mrWPost(ProviderContainer c) => c.read(fairProvider).mrWPosts.firstWhere((p) => p.from == kPostMrW);

  /// Taps the tiles that make [word] out of the post's letters.
  Future<void> tapWord(WidgetTester tester, Post post, String word) async {
    final taken = <int>[];
    for (final ch in word.split('')) {
      final i = [for (var k = 0; k < post.letters.length; k++) k].firstWhere((k) => post.letters[k] == ch && !taken.contains(k));
      taken.add(i);
      await tester.tap(find.byKey(ValueKey('post-tile-$i')));
      await tester.pump();
    }
  }

  Future<void> openCard(WidgetTester tester) async {
    await openTent(tester, 'post', 'post-open');
    await tester.ensureVisible(find.byKey(const ValueKey('post-open')));
    await tester.tap(find.byKey(const ValueKey('post-open')));
    await tester.pumpAndSettle();
  }

  testWidgets('Mr. W sends a post; spell it first time: +5 coins, 3 stars, one picture', (tester) async {
    final c = await pump(tester, {});
    await lookAt(tester, 'post');
    expect(onSheet('Mr. W sent you a post.'), findsOneWidget);
    expect(c.read(postWaitingProvider), 1);
    await c.read(portfolioProvider.notifier).ready;
    final before = c.read(portfolioProvider).currency;
    await openCard(tester);
    final post = mrWPost(c);
    expect(post.sent.length, lessThanOrEqualTo(2));
    expect(find.text('${post.word.length} letters.'), findsOneWidget);
    await tapWord(tester, post, post.word);
    await tester.tap(find.byKey(const ValueKey('post-check')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-result-word')), findsOneWidget);
    expect(find.text('+5 coins'), findsOneWidget);
    expect(c.read(portfolioProvider).currency, before + 5);
    expect(c.read(fairProvider).claimed, contains(postClaimKey(post.id)));
    expect(c.read(fairProvider).mrWPosts.where((p) => p.id == post.id), isEmpty);
    expect(c.read(fairProvider).postStars.values.single, post.sent.length == 1 ? 3 : 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a non-word costs nothing; a real wrong word costs a try; Hint costs a star', (tester) async {
    final c = await pump(tester, {});
    await openCard(tester);
    final post = mrWPost(c);
    final wrong = _perms(post.word).firstWhere((w) => w != post.word && !_real.contains(w));
    final other = _perms(post.word).firstWhere((w) => w != post.word && _real.contains(w));
    await tapWord(tester, post, wrong);
    await tester.tap(find.byKey(const ValueKey('post-check')));
    await tester.pump();
    expect(find.text("That isn't a word we know."), findsOneWidget);
    expect(mrWPost(c).tries, 0);
    // Take the tiles back, then a real word that isn't it.
    for (var k = post.word.length - 1; k >= 0; k--) {
      await tester.tap(find.byKey(ValueKey('post-slot-$k')));
      await tester.pump();
    }
    await tapWord(tester, post, other);
    await tester.tap(find.byKey(const ValueKey('post-check')));
    await tester.pump();
    expect(find.text('$other is a word, but not Mr. W\'s. 2 tries left.'), findsOneWidget);
    expect(mrWPost(c).tries, 1);
    // The Hint puts the first letter in place, once.
    await tester.tap(find.byKey(const ValueKey('post-hint')));
    await tester.pump();
    expect(mrWPost(c).hintUsed, isTrue);
    expect(find.text('Hint used'), findsOneWidget);
    final rest = post.word.substring(1);
    final taken = <int>[post.letters.indexOf(post.word[0])];
    for (final ch in rest.split('')) {
      final i = [for (var k = 0; k < post.letters.length; k++) k].firstWhere((k) => post.letters[k] == ch && !taken.contains(k));
      taken.add(i);
      await tester.tap(find.byKey(ValueKey('post-tile-$i')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('post-check')));
    await tester.pumpAndSettle();
    // 3 stars, a wrong word, the Hint: never below 1.
    expect(find.byKey(const ValueKey('post-result-word')), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('three wrong real words open the post gently with its word', (tester) async {
    final c = await pump(tester, {});
    await openCard(tester);
    final post = mrWPost(c);
    final other = _perms(post.word).firstWhere((w) => w != post.word && _real.contains(w));
    for (var i = 0; i < 3; i++) {
      await tapWord(tester, post, other);
      await tester.tap(find.byKey(const ValueKey('post-check')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Next time!'), findsOneWidget);
    expect(find.text("Mr. W's word was ${post.word}."), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);
  });

  testWidgets('send Mr. W a post: choose, send, he spells it, +5 coins, send one back', (tester) async {
    final c = await pump(tester, {}, home: const PostScreen(partnerId: kPostMrW));
    final draft = c.read(postTableProvider).draft(kPostMrW)!;
    expect(find.byKey(const ValueKey('post-word')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered.first}')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered[1]}')));
    await tester.pump();
    // A third picture is not taken.
    await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered[2]}')));
    await tester.pump();
    expect(find.text('Send 2 pictures'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-send')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-result-word')), findsOneWidget);
    expect(find.text('+5 coins'), findsOneWidget);
    expect(find.byKey(const ValueKey('post-send-back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-send-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-word')), findsOneWidget);
    expect(c.read(postTableProvider).draft(kPostMrW), isNotNull);
  });

  testWidgets('Another word: twice, then it is used up', (tester) async {
    final c = await pump(tester, {}, home: const PostScreen(partnerId: kPostMrW));
    expect(find.text('Another word (2 left)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-another')));
    await tester.pumpAndSettle();
    expect(find.text('Another word (1 left)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-another')));
    await tester.pumpAndSettle();
    expect(find.text('No more new words'), findsOneWidget);
    expect(c.read(postTableProvider).draft(kPostMrW)!.swaps, 2);
  });

  testWidgets('coins stay inside the fair\'s 3 paid games a day', (tester) async {
    final c = await pump(tester, {});
    final fair = c.read(fairProvider.notifier);
    await fair.ready;
    final now = DateTime.now();
    var total = 0;
    for (var i = 0; i < 4; i++) {
      total += await fair.claimPost('x$i', withMrW: true, stars: 3, pair: 'a|mrw', now: now);
    }
    expect(total, 15);
    expect(await fair.claimPost('x0', withMrW: true, stars: 3, pair: 'a|mrw', now: now), 0, reason: 'never twice');
    expect(c.read(fairProvider).postStars['a|mrw'], 12);
  });

  testWidgets('a post survives a restart; an old fairData still loads', (tester) async {
    final c = await pump(tester, {});
    await openCard(tester);
    final post = mrWPost(c);
    final back = FairData.fromJson(jsonDecode(jsonEncode(c.read(fairProvider).toJson())) as Map<String, dynamic>);
    expect(back.mrWPosts.single.toJson(), post.toJson());
    final old = FairData.fromJson({'claimed': ['a'], 'coinsDay': '2026-01-01'});
    expect(old.mrWPosts, isEmpty);
    expect(old.postStars, isEmpty);
  });

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    testWidgets('fits at ${size.width.toInt()}x${size.height.toInt()} with text 1.15: choose with 6 and spell with 13',
        (tester) async {
      final post = Post(
        id: 'p1',
        from: kPostMrW,
        to: 'p1',
        word: 'HARBORS',
        offered: _pics.take(6).toList(),
        sent: const ['house', 'tree'],
        letters: 'HARBORSQWXZPV',
      );
      final draft = Post(
          id: 'p2', from: 'p1', to: kPostMrW, word: 'CAT', offered: _pics.take(6).toList(), letters: 'CAT');
      for (final p in [draft, post]) {
        final c = await pump(
          tester,
          {
            'fairData': jsonEncode({'mrWPosts': [p.toJson()]}),
            'wordLevel': 'wordsmith',
          },
          size: size,
          home: PostScreen(postId: p.id),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(SingleChildScrollView), findsWidgets);
        if (p == post) expect(find.byKey(const ValueKey('post-tile-12')), findsOneWidget);
        // The first thing and the main button are on screen.
        final box = tester.getRect(find.byKey(p == post ? const ValueKey('post-check') : const ValueKey('post-send')));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(size.width));
        expect(c, isNotNull);
      }
    });
  }
}
