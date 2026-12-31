// Family talk (spec-48): its rules, its word filter, and the whole of it
// through the app: a grown-up, a child with ready-made words, taking away and
// telling a grown-up. SHOTS=1 also writes build/shots/tk-*.png.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/reminders/game_notes.dart';
import 'package:namer_app/talk/talk.dart';

import 'family_app_helpers.dart';
import 'family_helpers.dart';

void main() {
  setUpAll(loadForShots);

  group('the talk', () {
    test('keeps the last ten, and survives the trip to the server', () {
      var t = const Talk();
      for (var i = 1; i <= 13; i++) {
        t = t.said(i.isEven ? 'a' : 'b', 'number $i');
      }
      t = t.flagged(5, 'a').flagged(9, 'b');
      final back = Talk.fromData(t.toData());
      expect([for (final m in back.messages) m.n], [for (var n = 4; n <= 13; n++) n]);
      expect(back.last, 13);
      expect(back.flags, {5: 'a', 9: 'b'});
      expect([for (final m in back.unread('a', 11)) m.words], ['number 13']);
      expect([for (final m in back.said('a', 'x').without(9).toLookAt) m.n], [5]);
      expect(Talk.fromData({'messages': 'x'}).messages, isEmpty);
    });

    test('ready-made ones read as words', () {
      String words(String text) => TalkMessage(n: 1, by: 'a', text: text).words;
      expect(words(readyText(1)), 'Your turn!');
      expect(words(stickerText('hug')), 'Big hug!');
      expect(words('#77'), 'Hello!');
      expect(words('hello #1'), 'hello #1');
    });

    test('the server lets through what it should', () {
      var t = const Talk();
      for (var i = 0; i < 10; i++) {
        t = t.said('mum', 'hi');
      }
      t = t.said('kid', '#1');
      bool may(Talk after, String who) => talkStepAllowed(t, after, who, adult: who == 'mum', mayType: who == 'mum');
      expect(may(t.said('mum', 'hello'), 'mum'), isTrue);
      expect(may(t.said('kid', 'hello'), 'kid'), isFalse);
      expect(may(t.said('kid', '#2'), 'kid'), isTrue);
      expect(may(t.said('mum', '#2'), 'kid'), isFalse);
      expect(may(t.said('mum', 'x' * 201), 'mum'), isFalse);
      expect(may(t.without(11), 'kid'), isTrue);
      expect(may(t.without(5), 'kid'), isFalse);
      expect(may(t.without(11), 'mum'), isTrue);
      expect(may(t.flagged(5, 'kid'), 'kid'), isTrue);
      expect(may(t.flagged(5, 'mum'), 'kid'), isFalse);
    });

    test('a phone note tells the newest one', () {
      final talk = const Talk().said('a', 'Hello').said('b', '#1').said('me', 'x').said('a', 'Dinner!');
      final notes = gameNotes(
        uid: 'me',
        now: GamesNow(talk: talk),
        claimed: const [],
        member: (uid) => Player(id: uid, name: uid.toUpperCase(), colorIndex: 0),
        talkSeen: 1,
      );
      expect(notes.single.title, 'A says: Dinner!');
      expect(notes.single.body, 'Family talk. 2 new messages.');
    });
  });

  test('the filter stops rude words and lets everyday ones go', () {
    final filter = TalkFilter(File('assets/words/talk_filter.txt').readAsStringSync());
    for (final bad in ['shit', 'You are SHIT!', 'sh1t', r'$hit', 'shiiiiit', 's h i t', 's.h.i.t', 'what the fuck', 'fucking', 'stupid']) {
      expect(filter.rude(bad), isTrue, reason: bad);
    }
    for (final fine in [
      "Let's play!", 'Good night, Grandma. See you at 7!', 'I passed the class assignment', 'Grass and glass',
      'We saw a peacock and a cockatoo', 'Pass the cumin', 'I am 6 and a half', 'A shiitake mushroom', 'Dinner is at 5:30, ok?',
      'Hello from Scunthorpe', 'I hit it!', 'a b c d e', 'You are soooo good!', 'Happy birthday 🎂🎉', 'Snowballing outside',
      'What a title!', 'Essex', 'That analysis is great', 'Nice shot', 'Wish it was summer',
    ]) {
      expect(filter.rude(fine), isFalse, reason: fine);
    }
    // Everything the game itself says.
    for (final t in kReadyWords) {
      expect(filter.rude(t), isFalse, reason: t);
    }
  });

  Future<FakeFamily> family(WidgetTester tester) async => (await tester.runAsync(() async {
        final f = await fakeFamily(3);
        await joined(f, 'Mia', kid: true);
        await f.members[1].changeTalk(f.id, (t) => t.said(f.uid(1), 'Who wants to play after dinner?'));
        await f.members[3].changeTalk(f.id, (t) => t.said(f.uid(3), readyText(0)));
        await f.members[2].changeTalk(f.id, (t) => t.said(f.uid(2), 'I found a windmill in the clouds!'));
        return f;
      }))!;

  testWidgets('a grown-up talks, and decides who may type', (tester) async {
    final f = await family(tester);
    final app = FamilyApp(tester, f, 0, 'tk');
    await app.open();
    await app.shot('1-family');
    await app.tap(app.at('family-talk'));
    // First, once: who sees it.
    expect(find.text('Only your family'), findsOneWidget);
    await app.tap(find.text('Good'));
    expect(find.text('Who wants to play after dinner?'), findsOneWidget);
    expect(find.text("Let's play!"), findsOneWidget);

    await app.type(find.byType(TextField), 'You are shit');
    await app.tap(app.at('talk-send'));
    expect(find.textContaining("Let's keep it kind"), findsOneWidget);
    await app.type(find.byType(TextField), 'Me! Right after the dishes.');
    await app.tap(app.at('talk-send'));
    expect(find.text('Me! Right after the dishes.'), findsOneWidget);
    await app.tap(app.at('talk-stickers'));
    await app.tap(find.text('Hooray!'));
    expect(find.text('Hooray!'), findsOneWidget);
    await app.shot('2-talk');
    final talk = await app.away(() => f.members[1].watchTalk(f.id).first);
    expect([for (final m in talk.messages.skip(3)) m.text], ['Me! Right after the dishes.', '*hooray']);

    // Mia asks about one; I see it and take it away.
    await app.away(() => f.members[3].changeTalk(f.id, (t) => t.flagged(3, f.uid(3))));
    await app.settle();
    expect(find.textContaining('Mia asks a grown-up'), findsOneWidget);
    await app.shot('3-asked');
    await app.tap(app.at('talk-message-3'));
    await app.tap(app.at('talk-away'));
    expect(find.text('I found a windmill in the clouds!'), findsNothing);

    await app.tap(app.at('talk-typers'));
    expect(find.text('Ready-made words'), findsOneWidget);
    await app.tap(app.at('may-type-${f.uid(3)}'));
    expect(find.text('Can type'), findsOneWidget);
    await app.shot('4-typers');
    expect(await app.away(() => f.members[3].watchTypers(f.id).first), {f.uid(3)});
    await app.close();
  });

  testWidgets('a child taps ready-made words, and can tell a grown-up', (tester) async {
    final f = await family(tester);
    final app = FamilyApp(tester, f, 3, 'tk');
    await app.open();
    await app.tap(app.at('family-talk'));
    expect(find.text('Be kind, be safe'), findsOneWidget);
    await app.shot('5-safe');
    await app.tap(find.text('I will'));
    expect(find.byType(TextField), findsNothing);
    await app.shot('6-kid');
    await app.tap(app.at('talk-ready-3'));
    await app.tap(app.at('talk-message-3'));
    expect(app.at('talk-away'), findsNothing);
    await app.tap(app.at('talk-tell'));
    expect(find.text('You told a grown-up'), findsOneWidget);
    final talk = await app.away(() => f.members[0].watchTalk(f.id).first);
    expect(talk.messages.last.words, 'That was funny!');
    expect(talk.flags, {3: f.uid(3)});
    // Let in to type, the box is there at once.
    await app.away(() => f.members[0].setTypers(f.id, {f.uid(3)}));
    await app.settle();
    expect(find.byType(TextField), findsOneWidget);
    await app.close();
  });

  testWidgets('it holds with very large text', (tester) async {
    final f = await family(tester);
    final app = FamilyApp(tester, f, 3, 'tk');
    await app.open(text: 1.6, saved: {'safetySeen': true});
    await app.tap(app.at('family-talk'));
    await app.shot('7-large');
    await app.close();
  });
}
