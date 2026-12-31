import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fair/fair_controller.dart';
import '../online/bridges_online.dart' show nextGameNumber;
import '../online/family_online_controller.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../util/saved_state.dart';
import 'play_turn.dart' show drawWordFor;
import 'plays.dart';
import 'round_game.dart';

// Where the rounds of Pass it on and Who said it? are kept (on the phone, for
// a family that shares it, or in the online family), and taking your turn.

/// Rounds between the players of this phone, kept once for the phone.
class PhoneRounds extends SavedController<List<FamilyRound>> {
  PhoneRounds() : super(const [], saveKey: prefsKey);

  static const prefsKey = 'familyRounds';

  @override
  List<FamilyRound> fromSaved(Object? json) {
    final all = [
      for (final one in json as List)
        if (one case {'id': final String id, 'at': final int at})
          if (FamilyRound.fromData(id, one.cast<String, Object?>(), at: at) case final r?) r,
    ];
    final old = roundsToTidy(all, DateTime.now()).toSet();
    return [for (final r in all) if (!old.contains(r.id)) r];
  }

  @override
  Object toSaved(List<FamilyRound> state) => [for (final r in state) {...r.toData(), 'id': r.id, 'at': r.at}];

  Future<FamilyRound?> step(String id, FamilyRound? Function(FamilyRound? now) change) async {
    await ready;
    final next = change(state.where((r) => r.id == id).firstOrNull)?.movedAt(DateTime.now().millisecondsSinceEpoch);
    if (next != null) await this.change([for (final r in state) if (r.id != id) r, next]);
    return next;
  }
}

final phoneRoundsProvider = StateNotifierProvider<PhoneRounds, List<FamilyRound>>((ref) => PhoneRounds());

/// The family's rounds, and what waits for you in them.
class RoundTable {
  RoundTable(this.play, this.rounds, this._claimed, this.now);

  /// Who is there; the same as for the games for two.
  final PlayTable play;
  final List<FamilyRound> rounds;
  final List<String> _claimed;
  final DateTime now;

  Player get me => play.me;

  /// There are enough of you.
  bool get enough => play.people.length + 1 >= kRoundPeople;

  /// Still in the family.
  bool here(String id) => id == me.id || play.people.any((p) => p.id == id);

  FamilyRound? byId(String id) => rounds.where((r) => r.id == id).firstOrNull;
  FamilyRound? open(RoundKind kind) => openRound(rounds, kind, now);

  late final List<FamilyRound> waiting =
      enough ? roundsWaiting(rounds, me.id, (id) => _claimed.contains(roundClaimKey(id)), now, here: here) : const [];

  FamilyRound? waitingIn(RoundKind kind) => waiting.where((r) => r.kind == kind).firstOrNull;
}

final roundTableProvider = Provider<RoundTable>((ref) {
  final play = ref.watch(playTableProvider);
  final rounds =
      play.online ? ref.watch(familyOnlineProvider.select((s) => s.rounds)) : ref.watch(phoneRoundsProvider);
  return RoundTable(play, [for (final r in rounds) if (r.order.contains(play.me.id)) r],
      ref.watch(fairProvider.select((f) => f.claimed)), DateTime.now());
});

/// Starting a round and taking your turn in it. Each gives the round as it is
/// now, or null when it couldn't go (or somebody was quicker).
class RoundActions {
  RoundActions(this._ref);
  final Ref _ref;

  RoundTable get _table => _ref.read(roundTableProvider);
  String get _me => _table.me.id;

  String _newId(RoundKind kind) => '${kind.name}_${nextGameNumber([
            for (final r in _table.rounds)
              if (r.kind == kind) roundNumber(r.id),
          ], DateTime.now())}';

  /// You, then everyone else, mixed.
  List<String> _order() => [_me, ...[for (final p in _table.play.people) p.id]..shuffle(math.Random())].take(8).toList();

  Future<FamilyRound?> _change(String id, FamilyRound? Function(FamilyRound? now) change) => _table.play.online
      ? _ref.read(familyOnlineProvider.notifier).changeRound(id, change)
      : _ref.read(phoneRoundsProvider.notifier).step(id, change);

  /// A word everybody in the family can draw.
  Future<String> newWord(Set<String> not) async {
    final levels = [
      for (final p in [_table.me, ..._table.play.people]) await _ref.read(playActionsProvider).levelOf(p.id),
    ];
    final easiest = levels.reduce((a, b) => a.index < b.index ? a : b);
    return drawWordFor(easiest, math.Random(), used: {
      ...not,
      for (final r in _table.rounds)
        if (r is PassRound) r.word,
    });
  }

  Future<FamilyRound?> startPass(String word, String ink) {
    final id = _newId(RoundKind.pass), order = _order(), me = _me;
    return _change(id, (now) => now != null ? null : PassRound(id: id, order: order, word: word, steps: [PassStep.drew(me, ink)]));
  }

  /// Your drawing ([ink]) or your guess ([word]) in [round].
  Future<FamilyRound?> stepPass(PassRound round, {String? ink, String? word}) {
    final me = _me, step = ink == null ? PassStep.guessed(me, word!) : PassStep.drew(me, ink);
    return _change(
        round.id,
        // (Somebody else may have stepped in first.)
        (now) => now is PassRound && !now.playedBy(me) && now.steps.length == round.steps.length ? now.withStep(step) : null);
  }

  /// Asks everybody question [ask], with your own answer: typed, or picked
  /// (ideaAnswer).
  Future<FamilyRound?> startWho(int ask, String answer) {
    final id = _newId(RoundKind.who), order = _order(), me = _me;
    return _change(id, (now) => now != null ? null : WhoRound(id: id, order: order, ask: ask, answers: {me: answer}));
  }

  Future<FamilyRound?> answerWho(String id, String answer) {
    final me = _me;
    return _change(id, (now) => now is WhoRound && now.canAnswer(me) ? now.answered(me, answer) : null);
  }

  /// Goes on without who never answered.
  Future<FamilyRound?> closeWho(String id) {
    final me = _me;
    return _change(id, (now) => now is WhoRound && now.canClose(me, DateTime.now()) ? now.closedNow() : null);
  }

  /// Your [guesses]: for each of the others, who you think said that.
  Future<FamilyRound?> guessWho(String id, Map<String, String> guesses) {
    final me = _me;
    return _change(id, (now) => now is WhoRound && now.canGuess(me) ? now.guessed(me, guesses) : null);
  }

  /// Your coins for a round that is over, once.
  Future<int> collect(FamilyRound round) async {
    final portfolio = _ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = await _ref.read(fairProvider.notifier).claimRound(round.id, DateTime.now());
    if (coins > 0) portfolio.addPlayReward(coins);
    return coins;
  }
}

final roundActionsProvider = Provider<RoundActions>(RoundActions.new);
