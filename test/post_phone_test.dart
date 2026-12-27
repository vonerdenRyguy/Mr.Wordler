// spec-30 commit 4: Picture Post between the players of one phone.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/picture_post.dart';
import 'package:namer_app/players/players.dart';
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

Map<String, Object> _players(String current) => {
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
        ],
        'currentId': current,
        'nextNumber': 3,
      }),
      'wordLevel': 'sprout',
      'p2_wordLevel': 'sprout',
      'reduceMotion': true,
    };

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, Object> saved) async {
    tugPhone(tester);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues(saved);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        postDataProvider.overrideWith((ref) async => _data()),
        postIsWordProvider.overrideWith((ref) async => (w) => _real.contains(w.toUpperCase())),
      ],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await c.read(playersProvider.notifier).ready;
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    if (key == 'post-open') await openTent(tester, 'post', key);
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  Future<int> coins(ProviderContainer c) async {
    await c.read(portfolioProvider.notifier).ready;
    return c.read(portfolioProvider).currency;
  }

  testWidgets('Ana sends Leo a post, passes the phone, Leo spells it; both collect once', (tester) async {
    final c = await pump(tester, _players('p1'));
    // Ana: Send a post, who to: Leo (Mr. W is the other choice).
    await tapKey(tester, 'post-open');
    expect(find.byKey(const ValueKey('post-start-p2')), findsOneWidget);
    expect(find.byKey(const ValueKey('post-start-mrw')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-start-p2')));
    await tester.pumpAndSettle();
    final draft = c.read(postTableProvider).draft('p2')!;
    expect(find.text('Your word for Leo:'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered.first}')));
    await tester.pump();
    await tapKey(tester, 'post-send');
    expect(find.text('Your post is on its way to Leo.'), findsOneWidget);
    expect(find.byKey(const ValueKey('post-pass')), findsOneWidget);
    expect(find.text('Pass to Leo'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
    expect(c.read(fairPhonePostProvider).single.post.sent, hasLength(1));
    expect(c.read(fairProvider).mrWPosts.where((p) => p.to == 'p2'), isEmpty, reason: 'not in Mr. W\'s save');
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();

    // Leo: the card says so; spell it.
    await c.read(playersProvider.notifier).select('p2');
    await tester.pumpAndSettle();
    expect(c.read(postWaitingProvider), 1);
    await lookAt(tester, 'post');
    expect(onSheet('Ana sent you a post.'), findsOneWidget);
    final leoBefore = await coins(c);
    await tapKey(tester, 'post-open');
    final post = c.read(postTableProvider).incoming('p1')!;
    final taken = <int>[];
    for (final ch in post.word.split('')) {
      final i = [for (var k = 0; k < post.letters.length; k++) k].firstWhere((k) => post.letters[k] == ch && !taken.contains(k));
      taken.add(i);
      await tester.tap(find.byKey(ValueKey('post-tile-$i')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('post-check')));
    await tester.pumpAndSettle();
    expect(find.text('You spelled it!'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(await coins(c), leoBefore + 10);
    expect(find.text('You and Ana: 3 stars'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post-back-fair')));
    await tester.pumpAndSettle();
    expect(c.read(postWaitingProvider), 0);
    expect(c.read(fairPhonePostProvider).single.paid, ['p2']);

    // Ana: sees the result, collects once; then the post goes.
    await c.read(playersProvider.notifier).select('p1');
    await tester.pumpAndSettle();
    expect(c.read(postWaitingProvider), 1);
    await lookAt(tester, 'post');
    expect(onSheet('Your post with Leo is spelled! See it.'), findsOneWidget);
    final anaBefore = await coins(c);
    await tapKey(tester, 'post-open');
    expect(find.text('Leo spelled it!'), findsOneWidget);
    expect(find.text('+10 coins'), findsOneWidget);
    expect(await coins(c), anaBefore + 10);
    await tester.tap(find.byKey(const ValueKey('post-back-fair')));
    await tester.pumpAndSettle();
    expect(c.read(fairPhonePostProvider), isEmpty);
    expect(c.read(postWaitingProvider), 0);
    await tapKey(tester, 'post-open');
    expect(find.text('+10 coins'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a post to Mr. W from a phone family goes in your own save and he spells it', (tester) async {
    final c = await pump(tester, _players('p1'));
    await tapKey(tester, 'post-open');
    await tester.tap(find.byKey(const ValueKey('post-start-mrw')));
    await tester.pumpAndSettle();
    final draft = c.read(postTableProvider).draft(kPostMrW)!;
    await tester.tap(find.byKey(ValueKey('post-pic-${draft.offered.first}')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('post-send')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-result-word')), findsOneWidget);
    expect(find.text('+5 coins'), findsOneWidget);
    expect(c.read(fairPhonePostProvider), isEmpty);
    // A phone family isn't sent posts by Mr. W on his own.
    expect(c.read(fairProvider).mrWPosts.where((p) => p.from == kPostMrW), isEmpty);
  });

  testWidgets('each player keeps their own stars; the phone key survives a restart', (tester) async {
    final c = await pump(tester, _players('p1'));
    final post = Post(
        id: 'q1', from: 'p1', to: 'p2', word: 'CAT', offered: _pics.take(6).toList(), sent: const ['cat'], letters: 'CAT');
    await c.read(fairPhonePostProvider.notifier).save(post);
    final raw = (await SharedPreferences.getInstance()).getString('fairPhonePosts')!;
    // Read back by a fresh start, with something unreadable next to it.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('fairPhonePosts', jsonEncode([...jsonDecode(raw) as List, 'garbage']));
    final again = FairPhonePostController();
    addTearDown(again.dispose);
    await again.ready;
    expect(again.byId('q1')!.post.toJson(), post.toJson());
    expect(again.debugState.length, 1);
  });
}
