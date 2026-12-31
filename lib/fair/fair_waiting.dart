part of 'fair_controller.dart';

// What is waiting for you at the fair: the red numbers.

/// A fair game waiting for you: who with (if known), and whether it has
/// finished and waits to be collected.
typedef FairWaiting = ({String? partner, bool finished});

/// The fair games waiting for you: Mr. W has played, a partner has played, or
/// a finished one waits to be collected.
final fairWaitingGamesProvider = Provider<List<FairWaiting>>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final me = ref.watch(currentPlayerIdProvider);
  final phone = ref.watch(fairPhoneProvider);
  final phoneTugs = ref.watch(fairPhoneTugProvider);
  final online = ref.watch(familyOnlineProvider);
  final uid = online.account?.uid;
  String? here(String id) => players.byId(id)?.name;
  String? there(String id) => online.family?.member(id)?.name;
  return [
    for (final g in fair.mrWTugs)
      if (g.done || g.waiting(0)) (partner: 'Mr. W', finished: g.done),
    for (final b in fair.mrW)
      if (!b.game.done && b.game.turn == 0 && b.game.planks.isNotEmpty) (partner: 'Mr. W', finished: false),
    for (final b in phone)
      if (b.waitingOn(me)) (partner: here(b.partnerOf(me)), finished: b.game.done),
    for (final t in phoneTugs)
      if (t.waitingOn(me)) (partner: here(t.partnerOf(me)), finished: t.game.done),
    if (uid != null) ...[
      for (final b in online.bridges)
        if (b.turnOf(uid) || (b.game.done && b.has(uid) && !fair.claimed.contains(b.id)))
          (partner: there(b.partnerOf(uid)), finished: b.game.done),
      for (final t in online.tugs)
        if (t.turnOf(uid) || (t.game.done && t.has(uid) && !fair.claimed.contains(tugClaimKey(t.id))))
          (partner: there(t.partnerOf(uid)), finished: t.game.done),
    ],
  ];
});

/// Bottle Words waiting: today's unopened bottle, and each bottle from
/// family not yet opened.
final bottleWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final fair = ref.watch(fairProvider);
  final online = ref.watch(familyOnlineProvider);
  final uid = online.account?.uid;
  final today = fair.bottle?.day == utcDayKey(DateTime.now()) ? fair.bottle : null;
  // Sent online and not yet copied into the fair's save.
  final fresh = uid == null
      ? 0
      : online.bottles
          .where((n) =>
              n.to == uid && !fair.fromFamily.any((b) => b.id == n.id) && !fair.claimed.contains(bottleClaimKey(n.id)))
          .length;
  return (today != null && today.done ? 0 : 1) + fair.fromFamily.where((b) => !b.done).length + fresh;
});

/// Copies bottles sent to you online into the fair's save (each once).
Future<void> receiveOnlineBottles(WidgetRef ref) async {
  final online = ref.read(familyOnlineProvider);
  final uid = online.account?.uid;
  if (uid == null) return;
  final fair = ref.read(fairProvider.notifier);
  for (final n in online.bottles) {
    if (n.to != uid || n.word == null) continue;
    await fair.receiveBottle(FamilyBottle(
      id: n.id,
      from: n.from,
      fromName: online.family?.member(n.from)?.name ?? 'Someone',
      word: n.word!,
    ));
  }
}

/// What the Family page says when [total] games wait for you (at least one);
/// [waiting] are the ones with a partner to name.
String playTogetherLine(List<FairWaiting> waiting, int total) {
  if (total > 1) return '$total games are waiting for you';
  final one = waiting.firstOrNull;
  return one == null || one.finished || one.partner == null
      ? '1 game is waiting for you'
      : '${one.partner} has played, your turn';
}

/// Hidden games with something still going: shown at the fair until they are
/// finished. (Bridges and family bottles have their own rows there.)
final fairLeftoversProvider = Provider<Set<FairGame>>((ref) {
  ref.watch(todayKeyProvider);
  final fair = ref.watch(fairProvider);
  final now = DateTime.now();
  final pond = fair.pond?.day == pondDayNumber(now) ? fair.pond : null;
  final bottle = fair.bottle?.day == utcDayKey(now) ? fair.bottle : null;
  final balloons = ref.watch(balloonTableProvider);
  final b = balloons.balloon;
  final posts = ref.watch(postTableProvider);
  final claimed = fair.claimed.toSet();
  return {
    if (!FairGame.pond.isOpen &&
        pond != null &&
        (pond.done ? ref.watch(pondWaitingProvider) > 0 : pond.kept.isNotEmpty))
      FairGame.pond,
    if (!FairGame.bottle.isOpen && bottle != null && !bottle.done && bottle.guesses.isNotEmpty) FairGame.bottle,
    if (!FairGame.balloon.isOpen &&
        b != null &&
        // A new balloon opens with the last one's word on it, worth nothing.
        ((!b.done && b.bags > 0) || unseenLiftOff(b, balloons.me, fair.balloonSeen) != null))
      FairGame.balloon,
    // A post from Mr. W nobody asked for doesn't count.
    if (!FairGame.post.isOpen &&
        posts.partners.any((who) =>
            posts.result(who, claimed) != null ||
            posts.outgoing(who) != null ||
            (who != kPostMrW && posts.incoming(who) != null)))
      FairGame.post,
  };
});

/// The Games badge's red number.
final fairWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final left = ref.watch(fairLeftoversProvider);
  int of(FairGame game, Provider<int> waiting) => game.isOpen || left.contains(game) ? ref.watch(waiting) : 0;
  // Bottles from family always count; today's own only once it is begun.
  final fair = ref.watch(fairProvider);
  final own = fair.bottle?.day == utcDayKey(DateTime.now()) && fair.bottle!.done ? 0 : 1;
  final bottles =
      ref.watch(bottleWaitingProvider) - (FairGame.bottle.isOpen || left.contains(FairGame.bottle) ? 0 : own);
  return ref.watch(fairWaitingGamesProvider).length +
      ref.watch(playWaitingProvider).length +
      ref.watch(roundTableProvider).waiting.length +
      bottles +
      of(FairGame.pond, pondWaitingProvider) +
      of(FairGame.slide, slideWaitingProvider) +
      of(FairGame.balloon, balloonWaitingProvider) +
      of(FairGame.post, postWaitingProvider);
});
