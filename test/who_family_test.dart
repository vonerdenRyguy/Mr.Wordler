// Who said it? in an online family of four, through the whole app on the fake
// server: answering, guessing, how it went, and a child who may only pick.
// SHOTS=1 also writes build/shots/wh-*.png.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/play/round_game.dart';

import 'family_app_helpers.dart';
import 'family_helpers.dart';

void main() {
  setUpAll(loadForShots);

  test('two who said the same: either is right', () {
    const people = ['a', 'b', 'c', 'd'];
    var w = const WhoRound(id: 'who_1', order: people, ask: 0, answers: {'a': '#1'});
    w = w.answered('b', kWhoQuestions[0].ideas[1].toUpperCase()).answered('c', 'Soup').answered('d', 'Hats');
    expect(w.closed, isTrue);
    w = w.guessed('c', {'a': 'b', 'b': 'a', 'd': 'd'}).guessed('d', {'a': 'a', 'b': 'c', 'c': 'a'});
    expect(w.right('c'), 3);
    expect(w.right('d'), 1);
    expect(w.knew('a'), 2);
    expect(w.takenFor('b'), isNull);
    w = w.guessed('a', {'b': 'c', 'c': 'b', 'd': 'd'});
    expect(w.takenFor('b'), 'c');
  });

  Future<FakeFamily> family(WidgetTester tester, {bool kid = false}) async => (await tester.runAsync(() async {
        final f = await fakeFamily(3);
        await joined(f, 'Leo', kid: kid);
        final order = [for (final i in [1, 0, 2, 3]) f.uid(i)];
        await f.members[1]
            .changeRound(f.id, 'who_1', (_) => WhoRound(id: 'who_1', order: order, ask: 0, answers: {f.uid(1): 'Toast marshmallows until bedtime.'}));
        return f;
      }))!;
  WhoRound who(FamilyRound? r) => r! as WhoRound;

  testWidgets('the family answers, guesses and sees who said what', (tester) async {
    final f = await family(tester);
    final app = FamilyApp(tester, f, 0, 'wh');
    // Home played the turns already.
    await app.open(saved: {
      'tugScenesSeen': ['round:who_1:ask', 'round:who_1:guess', 'round:who_1:end']
    });
    expect(find.text('Ryan has a question for you!'), findsOneWidget);
    await app.shot('1-family');
    await app.tap(app.at('family-do'));
    expect(find.text('What would you do with a pet dragon?'), findsOneWidget);
    await app.shot('2-answer');
    await app.type(find.byType(TextField), 'Something shitty');
    await app.tap(app.at('who-send'));
    expect(find.textContaining("Let's keep it kind"), findsOneWidget);
    await app.type(find.byType(TextField), 'Teach it to swim');
    await app.tap(app.at('who-send'));
    await app.tap(find.text('Good'));
    expect(find.textContaining('2 more answers'), findsOneWidget);
    await app.shot('3-waiting');

    // The others answer while I look, and I guess.
    await app.away(() async {
      await f.members[2].changeRound(f.id, 'who_1', (r) => who(r).answered(f.uid(2), ideaAnswer(1)));
      await f.members[3].changeRound(f.id, 'who_1', (r) => who(r).answered(f.uid(3), 'Hide it from Mom.'));
    });
    await app.settle();
    await app.tap(app.at('who-go'));
    expect(find.text('1 of 3'), findsOneWidget);
    await app.shot('4-guess');
    final r = who((await app.away(() => f.members[0].watchRounds(f.id).first)).single);
    final asked = r.toGuess(f.uid(0));
    for (final (i, u) in asked.indexed) {
      // One of them wrong.
      await app.tap(app.at('who-face-${i == 0 ? asked[1] : u}'));
    }
    expect(find.text('Here is who said it!'), findsOneWidget);
    expect(find.text('You got 2 of 3 right!'), findsOneWidget);
    expect(app.at('play-coins'), findsNothing);
    await app.shot('5-so-far');
    await app.tap(app.at('play-done'));

    // The rest guess: nobody knows Ryan's, and everybody takes it for Leo's.
    await app.away(() async {
      for (final i in [1, 2, 3]) {
        await f.members[i].changeRound(
            f.id,
            'who_1',
            (r) => who(r).guessed(f.uid(i), {
                  for (final u in who(r).answers.keys)
                    if (u != f.uid(i)) u: u == f.uid(1) ? (i == 3 ? f.uid(2) : f.uid(3)) : u,
                }));
      }
    });
    await app.settle();
    await app.family();
    expect(find.text('See who said what!'), findsOneWidget);
    await app.tap(app.at('family-do'));
    expect(find.text('Ryan fooled the most people!'), findsOneWidget);
    expect(app.at('play-coins'), findsOneWidget);
    await app.shot('6-end');

    // A new one, asked by me with a picked answer.
    await app.tap(app.at('round-again'));
    await app.tap(app.at('who-other'));
    await app.tap(app.at('who-idea-2'));
    await app.shot('7-ask');
    await app.tap(app.at('who-send'));
    final open = who((await app.away(() => f.members[1].watchRounds(f.id).first)).firstWhere((r) => !r.done));
    expect(open.answers, {f.uid(0): '#2'});
    expect(open.ask, isNot(0));
    await app.close();
  });

  testWidgets('a child picks an answer', (tester) async {
    final f = await family(tester, kid: true);
    final app = FamilyApp(tester, f, 3, 'wh');
    await app.open(saved: {
      'tugScenesSeen': ['round:who_1:ask']
    });
    await app.tap(app.at('family-do'));
    expect(find.byType(TextField), findsNothing);
    await app.tap(app.at('who-idea-4'));
    await app.shot('8-kid');
    await app.tap(app.at('who-send'));
    expect(find.textContaining('Got it!'), findsOneWidget);
    await app.close();
  });
}
