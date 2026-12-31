// The rules of Pass it on and Who said it? (lib/play/round_game.dart), and the
// same rounds on the test server and on one shared phone.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/play/round_game.dart';
import 'package:namer_app/play/rounds.dart';
import 'package:namer_app/play/plays.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

void main() {
  final start = DateTime.utc(2026, 12, 31, 9), t0 = start.millisecondsSinceEpoch;
  DateTime after(int hours) => start.add(Duration(hours: hours));
  const people = ['ryan', 'max', 'ana', 'gran'];
  PassRound pass(List<PassStep> steps, {bool done = false}) =>
      PassRound(id: 'pass_1', order: people, word: 'ROCKET', steps: steps, at: t0, done: done);
  const drew = PassStep.drew('ryan', '1abcd.'), saw = PassStep.guessed('max', 'CARROT');

  test('Pass it on goes from one to the next, and waits for nobody for ever', () {
    final r = pass([drew]);
    expect(r.drawsNext, isFalse);
    expect(r.next(), 'max');
    expect(r.canStep('max', start), isTrue);
    expect(r.canStep('ana', start), isFalse);
    expect(r.canStep('ana', after(21)), isTrue, reason: 'Max is away');
    expect(r.canStep('ryan', after(21)), isFalse, reason: 'one turn each');
    expect(r.next(here: (u) => u != 'max'), 'ana', reason: 'Max left the family');
    expect(r.stuck(after(21)), isTrue);

    final two = r.withStep(saw);
    expect(two.lastWord, 'CARROT', reason: 'the next one draws what Max saw');
    expect(two.over(after(30)), isFalse);
    expect(two.over(after(41)), isTrue);
    final all = two.withStep(const PassStep.drew('ana', '1abcd.')).withStep(const PassStep.guessed('gran', 'TORCH'));
    expect(all.done, isTrue);
    expect(passStory(all), 'ROCKET turned into TORCH!');
    expect(passStory(two.withStep(const PassStep.drew('ana', '1abcd.')).withStep(const PassStep.guessed('gran', 'ROCKET'))),
        'ROCKET made it all the way round!');
  });

  test('both games come back from their saved form, and nonsense does not', () {
    final r = pass([drew, saw]);
    final back = FamilyRound.fromData(r.id, r.toData(), at: 5)! as PassRound;
    expect((back.word, back.steps.length, back.steps.last.word, back.at), ('ROCKET', 2, 'CARROT', 5));
    final w = const WhoRound(id: 'who_1', order: people, ask: 0).answered('ryan', '#1').answered('max', 'Teach it to swim');
    final who = FamilyRound.fromData(w.id, w.toData(), at: 5)! as WhoRound;
    expect(who.said('ryan'), kWhoQuestions[0].ideas[1]);
    expect(who.said('max'), 'Teach it to swim');
    for (final bad in <Map<String, Object?>>[
      {},
      {...r.toData(), 'kind': 'chess'},
      {...r.toData(), 'order': ['ryan', 'max']},
      {...r.toData(), 'order': ['ryan', 'ryan', 'max']},
      {...r.toData(), 'steps': ['1abcd.']},
      {...r.toData(), 'steps': ['1abcd.', 'not a word!']},
      {...w.toData(), 'answers': 'hello'},
      {...w.toData(), 'guesses': {'max': 3}},
    ]) {
      expect(FamilyRound.fromData('x_1', bad, at: 0), isNull, reason: '$bad');
    }
  });

  test('Who said it?: everyone answers, then everyone guesses', () {
    var w = const WhoRound(id: 'who_1', order: people, ask: 3, answers: {'ryan': 'a'});
    expect(w.canAnswer('ryan'), isFalse);
    w = w.answered('max', 'b').answered('ana', 'c');
    expect(w.closed, isFalse);
    expect(w.canGuess('ryan'), isFalse);
    expect(w.movedAt(t0).canClose('ryan', after(21)), isTrue, reason: 'Grandma is away');
    w = w.answered('gran', 'd');
    expect(w.closed, isTrue);
    expect(w.toGuess('ryan').toSet(), {'max', 'ana', 'gran'});
    expect(w.toGuess('ryan'), w.toGuess('ryan'), reason: 'the same order each time');
    w = w
        .guessed('ryan', {'max': 'max', 'ana': 'gran', 'gran': 'ana'})
        .guessed('max', {'ryan': 'ryan', 'ana': 'ana', 'gran': 'ryan'})
        .guessed('ana', {'ryan': 'ryan', 'max': 'max', 'gran': 'max'});
    expect(w.done, isFalse);
    w = w.guessed('gran', {'ryan': 'ryan', 'max': 'max', 'ana': 'ana'});
    expect(w.done, isTrue);
    expect([w.right('ryan'), w.knew('max'), w.knew('gran'), w.guessersOf('gran')], [1, 3, 0, 3]);
    expect(w.fooledMost, 'gran');
  });

  test('every question has ideas to pick, short enough to send', () {
    expect({for (final q in kWhoQuestions) q.ask}.length, kWhoQuestions.length);
    for (final q in kWhoQuestions) {
      expect(q.ideas.toSet().length, 6, reason: q.ask);
      expect(q.ideas.every((i) => i.length <= 32), isTrue, reason: q.ask);
    }
    final rng = math.Random(1);
    expect(nextQuestion([for (var i = 0; i < kWhoQuestions.length - 1; i++) WhoRound(id: 'who_$i', order: people, ask: i)], rng),
        kWhoQuestions.length - 1);
  });

  test('only what is really yours waits for you, and only once', () {
    final now = after(1), open = pass([drew]), over = pass([drew, saw, drew, saw], done: true);
    List<FamilyRound> waits(List<FamilyRound> all, String who, {Set<String> claimed = const {}}) =>
        roundsWaiting(all, who, claimed.contains, now);
    expect(waits([open], 'max'), [open]);
    expect(waits([open], 'ana'), isEmpty);
    expect(waits([over], 'max'), [over]);
    expect(waits([over], 'max', claimed: {'pass_1'}), isEmpty);
    expect(waits([over], 'gran'), isEmpty, reason: 'was not in it');
    final newer = PassRound(id: 'pass_2', order: const ['max', 'ryan', 'ana'], word: 'SUN', steps: const [PassStep.drew('max', '1abcd.')], at: t0);
    expect(waits([open, newer], 'max'), isEmpty, reason: 'only the newest one goes on');
    expect(roundsToTidy([open], after(24 * 8)), ['pass_1']);
  });

  test('an online family: the server takes one turn each, in turn', () async {
    final f = await fakeFamily(4);
    final ids = [for (var i = 0; i < 4; i++) f.uid(i)];
    Future<FamilyRound?> go(int who, FamilyRound? Function(FamilyRound? now) change) =>
        f.members[who].changeRound(f.id, 'pass_1', change);
    final first = PassRound(id: 'pass_1', order: ids, word: 'ROCKET', steps: [PassStep.drew(ids[0], '1abcd.')]);
    await go(0, (_) => first);
    await expectLater(go(1, (now) => (now! as PassRound).withStep(PassStep.guessed(ids[2], 'CARROT'))), throwsStateError,
        reason: 'only for yourself');
    await go(1, (now) => (now! as PassRound).withStep(PassStep.guessed(ids[1], 'CARROT')));
    await expectLater(go(1, (now) => (now! as PassRound).withStep(PassStep.drew(ids[1], '1abcd.'))), throwsStateError);
    await go(2, (now) => (now! as PassRound).withStep(PassStep.drew(ids[2], '1abcd.')));
    final end = await go(3, (now) => (now! as PassRound).withStep(PassStep.guessed(ids[3], 'TORCH')));
    expect((end! as PassRound).done, isTrue);
  });

  /// Three people on one phone.
  Future<(ProviderContainer, List<String>)> phone() async {
    SharedPreferences.setMockInitialValues({});
    final box = ProviderContainer();
    addTearDown(box.dispose);
    final players = box.read(playersProvider.notifier);
    await players.ready;
    for (final n in ['Max', 'Ana']) {
      await players.add(name: n, colorIndex: 2, level: WordLevel.explorer);
    }
    return (box, [for (final p in box.read(playersProvider).players) p.id]);
  }

  test('one phone: a whole round, passed on, with coins for everyone once', () async {
    final (box, all) = await phone();
    final players = box.read(playersProvider.notifier);
    expect(box.read(playTableProvider).online, isFalse);
    Future<void> hold(String id) async => players.select(id);
    await hold(all[0]);
    final r = await box.read(roundActionsProvider).startPass('ROCKET', '1abcd.') as PassRound?;
    expect(r!.order.first, all[0]);
    await hold(r.order[1]);
    var mine = box.read(roundTableProvider).waitingIn(RoundKind.pass)! as PassRound;
    expect(await box.read(roundActionsProvider).stepPass(mine, word: 'CARROT'), isNotNull);
    expect(await box.read(roundActionsProvider).stepPass(mine, word: 'TORCH'), isNull, reason: 'had a turn');
    await hold(r.order[2]);
    mine = box.read(roundTableProvider).waitingIn(RoundKind.pass)! as PassRound;
    expect(mine.lastWord, 'CARROT');
    final end = await box.read(roundActionsProvider).stepPass(mine, ink: '1abcd.');
    expect(end!.over(DateTime.now()), isTrue);
    for (final id in r.order) {
      await hold(id);
      expect(box.read(roundTableProvider).waitingIn(RoundKind.pass)?.id, r.id);
      await box.read(portfolioProvider.notifier).ready;
      expect(await box.read(roundActionsProvider).collect(end), 10);
      expect(await box.read(roundActionsProvider).collect(end), 0);
      expect(box.read(roundTableProvider).waiting, isEmpty);
    }
  });

  test('one phone: Who said it?, answered and guessed by all three', () async {
    final (box, all) = await phone();
    final hold = box.read(playersProvider.notifier).select;
    WhoRound mine() => box.read(roundTableProvider).waitingIn(RoundKind.who)! as WhoRound;
    RoundActions go() => box.read(roundActionsProvider);
    await hold(all[0]);
    final id = (await go().startWho(2, 'A map'))!.id;
    expect(box.read(roundTableProvider).waiting, isEmpty);
    for (final who in all.skip(1)) {
      await hold(who);
      expect(await go().answerWho(mine().id, ideaAnswer(all.indexOf(who))), isNotNull);
      expect(await go().answerWho(id, 'again'), isNull);
    }
    for (final who in all) {
      await hold(who);
      final r = mine();
      expect(r.canGuess(who), isTrue);
      expect(await go().guessWho(id, {for (final u in r.toGuess(who)) u: u}), isNotNull);
    }
    final end = mine();
    expect((end.done, end.right(all[1]), end.fooledMost), (true, 2, null));
    await box.read(portfolioProvider.notifier).ready;
    expect(await go().collect(end), 10);
    expect(box.read(roundTableProvider).waiting, isEmpty);
  });
}
