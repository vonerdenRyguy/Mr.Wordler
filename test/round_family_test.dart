// Pass it on in an online family of four, through the whole app on the fake
// server: a drawing to guess, handing it on, how it went round, and starting a
// new one from the Carnival. SHOTS=1 also writes build/shots/rf-*.png.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/play/round_game.dart';

import 'family_app_helpers.dart';
import 'family_helpers.dart';

void main() {
  setUpAll(loadForShots);
  final ink = InkText.write([
    InkLine(1, [for (var a = 0.0; a < 14; a += .25) (.42 + .021 * a * math.cos(a), .5 + .016 * a * math.sin(a))]),
    const InkLine(3, [(.1, .72), (.25, .745), (.5, .75), (.7, .74), (.84, .71), (.87, .6), (.88, .47), (.84, .36)]),
  ]);

  testWidgets('a drawing goes round the whole family', (tester) async {
    late FakeFamily f;
    await tester.runAsync(() async {
      await loadWordList();
      await loadNotForKids();
      f = await fakeFamily(4);
      final order = [for (final i in [1, 0, 2, 3]) f.uid(i)];
      await f.members[1].changeRound(
          f.id, 'pass_1', (_) => PassRound(id: 'pass_1', order: order, word: 'SNAIL', steps: [PassStep.drew(f.uid(1), ink)]));
    });
    final app = FamilyApp(tester, f, 0, 'rf');
    final (at, tap, shot, settle) = (app.at, app.tap, app.shot, app.settle);
    await app.open(saved: {
      'safetySeen': true,
      // Home played the turn already.
      'tugScenesSeen': ['round:pass_1:turn1'],
    });
    final name = (await tester.runAsync(() => f.members[0].watchFamily(f.id).first))!.member(f.uid(1))!.name;
    expect(find.text('$name passed you a drawing!'), findsOneWidget);
    await shot('1-family');
    // It waits in the family's talk too.
    await tap(at('family-talk'));
    expect(find.text('$name passed you a drawing!'), findsOneWidget);
    await shot('0-talk');
    await tap(find.byTooltip('Back'));
    await tap(at('family-do'));
    expect(find.text('What did I draw?'), findsOneWidget);
    await shot('2-guess');

    // Only real words go on.
    await tester.enterText(find.byType(TextField), 'xqzzy');
    await tester.pump();
    await tap(at('pass-send'));
    expect(find.textContaining("I don't know that word"), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'swirl');
    await tester.pump();
    await tap(at('pass-send'));
    expect(find.textContaining('On its way!'), findsOneWidget);
    await shot('3-waiting');
    await tap(at('play-done'));

    // The others go on, and it comes back as a surprise.
    await tester.runAsync(() async {
      final now = await f.members[2].changeRound(
          f.id, 'pass_1', (r) => (r! as PassRound).withStep(PassStep.drew(f.uid(2), ink)));
      expect((now! as PassRound).lastWord, 'SWIRL');
      await f.members[3].changeRound(
          f.id, 'pass_1', (r) => (r! as PassRound).withStep(PassStep.guessed(f.uid(3), 'SNAKE')));
    });
    await settle();
    await app.family();
    expect(find.text('It went all the way round!'), findsOneWidget);
    await tap(at('family-do'));
    expect(find.text('How it went round!'), findsOneWidget);
    expect(find.text('SNAIL turned into SNAKE!'), findsOneWidget);
    expect(at('play-coins'), findsOneWidget);
    await shot('4-end');

    // Again: a new one, started by me.
    await tap(at('round-again'));
    expect(at('draw-other-word'), findsOneWidget);
    final finger = await tester.startGesture(tester.getCenter(at('draw-paper')));
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(Offset(6 * math.cos(i / 6), 6 * math.sin(i / 6)));
    }
    await finger.up();
    await settle();
    await shot('5-draw');
    await tap(at('draw-send'));
    expect(find.textContaining('On its way!'), findsOneWidget);
    final rounds = (await tester.runAsync(() => f.members[1].watchRounds(f.id).first))!;
    expect(rounds.where((r) => !r.done).single.order.first, f.uid(0));
    await tap(at('play-done'));

    // And the Carnival.
    await tap(at('play-together'));
    expect(at('fair-card-pass'), findsOneWidget);
    await shot('6-carnival');
    await app.close();
  });
}
