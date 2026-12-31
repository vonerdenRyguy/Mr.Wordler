import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../letterra/planet.dart';
import '../letterra/planet_data.dart';
import '../online/family_online_controller.dart';
import '../online/bridges_online.dart';
import '../online/family_villages.dart';
import '../online/posts_online.dart';
import '../online/tugs_online.dart';
import '../play/play_screens.dart' show playScreen;
import '../play/play_turn.dart';
import '../play/plays.dart' show playTableProvider;
import '../play/round_game.dart';
import '../play/round_screens.dart' show roundScreen;
import '../play/rounds.dart' show roundTableProvider;
import '../players/players.dart';
import 'fair_controller.dart';
import 'helter_skelter.dart';
import 'picture_post.dart';
import 'post_screen.dart';
import 'skelter_screen.dart';
import 'tug_of_words.dart';
import 'tug_screen.dart';
import 'word_bridge.dart';
import 'word_bridge_screen.dart';

/// A turn someone in the family took in a game with you, while you were away:
/// Home plays it as a scene on your planet, once, and you answer now or later
/// (Ryan, 2026-12-21). Games with Mr. W never make news: he plays at once.
sealed class TurnNews {
  const TurnNews({required this.partner, required this.movedAt});

  final Player partner;

  /// When they played, ms since 1970 (0 if not known): the newest plays.
  final int movedAt;

  /// The scene of a turn is played once.
  String get key;

  /// What goes between the two villages.
  TurnProp get prop;

  /// The game's name, under the headline.
  String get game;
  String get headline;
  String get line;

  /// The button that opens the game.
  String get now;

  /// The screen [now] opens.
  Widget screen();
}

enum TurnProp { rope, postcard, planks, word, hen, drawing, round }

/// Their round of Tug of Words is in (or the match is over).
class TugNews extends TurnNews {
  TugNews({required this.match, required this.kind, required this.seat, required super.partner})
      : super(movedAt: match.movedAt);

  final TugGame match;
  final TugWith kind;

  /// Yours; the other one has just pulled.
  final int seat;

  @override
  String get key => '${kind.name}:${match.id}:${match.done ? 'end' : 'turn'}';
  @override
  TurnProp get prop => TurnProp.rope;
  @override
  String get game => 'Tug of Words';

  int get theirPull => match.totalOf(1 - seat);

  /// Squares the flag stands on your side before they pull, and after.
  int get before => match.done ? ropeSquares(match.totalOf(seat)) : 0;
  int get after => ropeSquares((match.done ? match.totalOf(seat) : 0) - theirPull);

  @override
  String get headline {
    final n = theirPull;
    return n == 0 ? '${partner.name} had a go!' : '${partner.name} pulled $n ${n == 1 ? 'step' : 'steps'}!';
  }

  @override
  String get line => !match.done
      ? 'Pull it back now, or save your turn for later.'
      : switch (match.winner) {
          null => 'Dead even!',
          final w when w == seat => 'But your pull was stronger. You win!',
          _ => 'That beats your pull. ${partner.name} wins this one.',
        };

  @override
  String get now => match.done ? 'See the end' : 'Pull now';

  @override
  Widget screen() => TugScreen(tugId: match.id, kind: kind);
}

/// They sent you a postcard to spell, or had their go at the one you sent.
class PostNews extends TurnNews {
  PostNews({required this.post, required super.partner}) : super(movedAt: post.movedAt?.millisecondsSinceEpoch ?? 0);

  final Post post;

  /// It is yours to spell; else it is theirs, finished.
  bool get toYou => !post.done;

  @override
  String get key => 'post:${post.id}:${post.done ? 'end' : 'sent'}';
  @override
  TurnProp get prop => TurnProp.postcard;
  @override
  String get game => 'Picture Post';

  @override
  String get headline => toYou
      ? '${partner.name} sent you a postcard!'
      : post.spelled
          ? '${partner.name} spelled your word!'
          : '${partner.name} had a go at your word';

  @override
  String get line => toYou
      ? 'Spell the word from the pictures now, or save it for later.'
      : post.spelled
          ? 'Your pictures did it. Collect your stars now, or later.'
          : 'See how close they got now, or later.';

  @override
  String get now => toYou ? 'Spell it' : 'See it';

  @override
  Widget screen() => PostScreen(postId: post.id);
}

/// They laid planks on your bridge (or laid the last one).
class BridgeNews extends TurnNews {
  const BridgeNews({
    required this.id,
    required this.bridge,
    required this.kind,
    required super.partner,
    super.movedAt = 0,
  });

  final String id;
  final BridgeGame bridge;
  final BridgeWith kind;

  /// Planks laid on their last turn.
  int get laid {
    final last = bridge.planks.last.move;
    return bridge.planks.where((p) => p.move == last).length;
  }

  @override
  String get key => 'bridge:$id:${bridge.done ? 'end' : bridge.moves}';
  @override
  TurnProp get prop => TurnProp.planks;
  @override
  String get game => 'Word Bridge';

  @override
  String get headline =>
      bridge.done ? 'The bridge is built!' : '${partner.name} laid ${laid == 1 ? 'a plank' : '$laid planks'}!';

  @override
  String get line => bridge.done
      ? '${partner.name} laid the last plank. See your word now, or later.'
      : 'Lay yours now, or save your turn for later.';

  @override
  String get now => bridge.done ? 'See it' : 'Lay planks';

  @override
  Widget screen() => WordBridgeScreen(bridgeId: id, kind: kind);
}

/// They slid down a word on the slide you share (or reached the bottom).
class SlideNews extends TurnNews {
  SlideNews({required this.slide, required super.partner}) : super(movedAt: slide.steps.last.at);

  final Slide slide;

  @override
  String get key => 'slide:${slide.id}:${slide.steps.length}';
  @override
  TurnProp get prop => TurnProp.word;
  @override
  String get game => 'Helter Skelter';
  @override
  String get headline =>
      slide.done ? '${partner.name} finished the slide!' : '${partner.name} slid down to ${slide.lastWord}!';
  @override
  String get line => slide.done
      ? 'You did it together. Collect your stars now, or later.'
      : 'Change one letter now, or save your turn for later.';
  @override
  String get now => slide.done ? 'See it' : 'Slide now';
  @override
  Widget screen() => const SkelterScreen();
}

/// Hide the hen and Draw it: they made a turn for you, or found or guessed the
/// one you made.
class PlayNews extends TurnNews {
  PlayNews({required this.turn, required super.partner}) : super(movedAt: turn.at);

  final PlayTurn turn;

  /// Yours to find or guess; else it is yours, and they are done.
  bool get toYou => !turn.done;
  bool get _hen => turn.kind == PlayKind.hen;

  @override
  String get key => 'play:${turn.id}:${turn.done ? 'end' : 'sent'}';
  @override
  TurnProp get prop => _hen ? TurnProp.hen : TurnProp.drawing;
  @override
  String get game => turn.kind.title;

  @override
  String get headline => switch ((_hen, toYou)) {
        (true, true) => '${partner.name} hid the hen in your village!',
        (true, false) => '${partner.name} found your hen!',
        (false, true) => '${partner.name} drew you a picture!',
        (false, false) => '${partner.name} guessed your drawing!',
      };

  @override
  String get line => switch ((_hen, toYou)) {
        (true, true) => 'Find her now, or later.',
        (true, false) => 'It took ${turn.tries} ${turn.tries == 1 ? 'look' : 'looks'}. Collect your coins now, or later.',
        (false, true) => 'Guess what it is now, or later.',
        (false, false) => 'It hangs in both your villages. Collect your coins now, or later.',
      };

  @override
  String get now => switch ((_hen, toYou)) {
        (true, true) => 'Find her',
        (false, true) => 'Guess it',
        _ => 'See it',
      };

  @override
  Widget screen() => playScreen(turn);
}

/// Pass it on and Who said it?: the family's round came to you, or is over.
class RoundNews extends TurnNews {
  RoundNews({required this.round, required this.over, required super.partner}) : super(movedAt: round.at);

  final FamilyRound round;
  final bool over;

  @override
  String get key => 'round:${round.id}:${over ? 'end' : switch (round) {
          final PassRound r => 'turn${r.steps.length}',
          final WhoRound r => r.closed ? 'guess' : 'ask',
        }}';
  @override
  TurnProp get prop => TurnProp.round;
  @override
  String get game => round.kind.title;

  @override
  String get headline => switch (round) {
        PassRound _ when over => 'It went all the way round!',
        final PassRound r when r.drawsNext => '${partner.name} passed you a word!',
        PassRound _ => '${partner.name} passed you a drawing!',
        WhoRound _ when over => 'See who said what!',
        final WhoRound r when r.closed => 'Everyone has answered!',
        WhoRound _ => '${partner.name} has a question for you!',
      };

  @override
  String get line => switch (round) {
        PassRound _ when over => 'See what became of the word now, or later.',
        final PassRound r when r.drawsNext => 'Draw it now, or later.',
        PassRound _ => 'Guess what it is now, or later.',
        WhoRound _ when over => 'Collect your coins now, or later.',
        final WhoRound r when r.closed => 'Guess who said what now, or later.',
        WhoRound _ => 'Give your silliest answer now, or later.',
      };

  @override
  String get now => switch (round) {
        _ when over => 'See it',
        final PassRound r when r.drawsNext => 'Draw it',
        PassRound _ => 'Guess it',
        final WhoRound r when r.closed => 'Guess',
        WhoRound _ => 'Answer',
      };

  @override
  Widget screen() => roundScreen(round);
}

/// The news of [waiting] (what waits for [me] in the family's rounds).
Iterable<RoundNews> roundNews(Iterable<FamilyRound> waiting, String me, DateTime now, Player? Function(String id) who) => [
      for (final r in waiting)
        // Who it came from; else anybody else who is in it.
        if ([
          if (r is PassRound) r.steps.last.by,
          ...r.order,
        ].where((u) => u != me).map(who).nonNulls.firstOrNull
            case final partner?)
          RoundNews(round: r, over: r.over(now), partner: partner),
    ];

Iterable<TurnNews> _playNews(
        Iterable<PlayTurn> turns, String me, Iterable<String> claimed, Player? Function(String id) who) =>
    [
      for (final t in turns)
        if (t.waitsFor(me) || playEndWaits(t, me, claimed, DateTime.now()))
          if (who(t.partnerOf(me)) case final partner?) PlayNews(turn: t, partner: partner),
    ];

/// The shared slide's news for [me]: someone else stepped last, and you are on
/// it already or they have only just started it (that asks you to join in).
SlideNews? slideNews(Slide? s, String me, Iterable<String> seen, DateTime now, Player? Function(String id) who) {
  if (s == null || s.steps.isEmpty || s.steps.last.by == me) return null;
  final mine = s.players.contains(me);
  if (s.done ? !mine || seen.contains(s.id) : !(mine || s.steps.length == 1) || !s.canStep(me, now)) return null;
  final partner = who(s.steps.last.by);
  return partner == null ? null : SlideNews(slide: s, partner: partner);
}

/// Turns the others have taken that you haven't answered (or, for a game they
/// finished, haven't seen the end of), oldest first.
List<TurnNews> turnNews(WidgetRef ref) {
  final players = ref.read(playersProvider), me = ref.read(currentPlayerIdProvider);
  final online = ref.read(familyOnlineProvider), uid = online.account?.uid;
  final claimed = ref.read(fairProvider).claimed;
  Player? member(String id) => online.family?.member(id) == null ? null : familyPlayer(online, id);
  Player? onPhone(String id) => switch (players.byId(id)) { final p? => phonePlanetPlayer(p), null => null };

  final posts = ref.read(postTableProvider), table = ref.read(skelterTableProvider), plays = ref.read(playTableProvider);
  final out = <TurnNews>[
    for (final t in ref.read(fairPhoneTugProvider))
      if (t.waitingOn(me) && _theyJustPulled(t.game, t.game.seatOf(me)))
        if (onPhone(t.partnerOf(me)) case final p?)
          TugNews(match: t.game, kind: TugWith.phone, seat: t.game.seatOf(me), partner: p),
    for (final b in ref.read(fairPhoneProvider))
      if (b.waitingOn(me) && _theyLaid(b.game, b.seatOf(me)))
        if (onPhone(b.partnerOf(me)) case final p?)
          BridgeNews(id: b.id, bridge: b.game, kind: BridgeWith.phone, partner: p),
    if (uid != null)
      ...onlineTurnNews(uid: uid, tugs: online.tugs, bridges: online.bridges, claimed: claimed, member: member),
    if (posts.mode != PostMode.mrW)
      ..._postNews(posts.posts, posts.me, claimed, posts.mode == PostMode.online ? member : onPhone),
    ..._playNews(plays.turns, plays.me.id, claimed, plays.online ? member : onPhone),
    ...roundNews(ref.read(roundTableProvider).waiting, plays.me.id, DateTime.now(), plays.online ? member : onPhone),
    if (table.mode != SkelterMode.mrW)
      if (slideNews(table.slide, table.me, ref.read(fairProvider).slidesSeen, DateTime.now(),
              table.mode == SkelterMode.online ? member : onPhone)
          case final news?)
        news,
  ];
  return _inOrder(out);
}

// Tug of Words: they have played their round and now it's yours, or they
// played last and it's over.
bool _theyJustPulled(TugGame g, int seat) => g.finished[1 - seat] && (!g.finished[seat] || g.first == seat);
// Word Bridge: they laid the last planks.
bool _theyLaid(BridgeGame g, int seat) => g.planks.isNotEmpty && g.planks.last.seat != seat;

Iterable<TurnNews> _postNews(
        Iterable<Post> posts, String me, Iterable<String> claimed, Player? Function(String id) who) =>
    [
      for (final p in posts)
        if (p.from != kPostMrW &&
            p.to != kPostMrW &&
            ((p.to == me && p.isSent && !p.done) || (p.from == me && p.done && !claimed.contains(postClaimKey(p.id)))))
          if (who(p.to == me ? p.from : p.to) case final partner?) PostNews(post: p, partner: partner),
    ];

/// The same, only from the online games and with nothing but their own data, so
/// the check that runs while the app is closed can use it too. Oldest first.
List<TurnNews> onlineTurnNews({
  required String uid,
  List<OnlineTug> tugs = const [],
  List<OnlineBridge> bridges = const [],
  List<OnlinePost> posts = const [],
  List<PlayTurn> plays = const [],
  List<FamilyRound> rounds = const [],
  required Iterable<String> claimed,
  required Player? Function(String uid) member,
}) =>
    _inOrder([
      for (final t in tugs)
        if (t.has(uid) && _theyJustPulled(t.game, t.seatOf(uid)) && !claimed.contains(tugClaimKey(t.id)))
          if (member(t.partnerOf(uid)) case final p?)
            TugNews(match: t.game, kind: TugWith.online, seat: t.seatOf(uid), partner: p),
      for (final b in bridges)
        if (b.has(uid) && _theyLaid(b.game, b.seatOf(uid)) && (b.game.done ? !claimed.contains(b.id) : b.turnOf(uid)))
          if (member(b.partnerOf(uid)) case final p?)
            BridgeNews(id: b.id, bridge: b.game, kind: BridgeWith.online, partner: p, movedAt: b.movedAt),
      ..._postNews([for (final p in posts) p.post], uid, claimed, member),
      ..._playNews(plays, uid, claimed, member),
      ...roundNews(
          roundsWaiting([for (final r in rounds) if (r.order.contains(uid)) r], uid,
              (id) => claimed.contains(roundClaimKey(id)), DateTime.now(),
              here: (id) => id == uid || member(id) != null),
          uid,
          DateTime.now(),
          member),
    ]);

List<TurnNews> _inOrder(List<TurnNews> out) {
  // (A stable order: two at the same moment stay as they came.)
  final at = {for (final (i, n) in out.indexed) n: i};
  return out..sort((a, b) => a.movedAt != b.movedAt ? a.movedAt - b.movedAt : at[a]! - at[b]!);
}

/// Which turns Home has shown, per player.
const turnScenesSeenKey = 'tugScenesSeen';

/// The newest turn not shown yet, or null. All of them count as shown from now
/// on: only the newest gets a scene, the rest wait on the Today bar.
Future<TurnNews?> takeTurnNews(WidgetRef ref) async {
  final key = PlayerKeys.of(turnScenesSeenKey);
  final news = turnNews(ref);
  final prefs = await SharedPreferences.getInstance();
  final seen = prefs.getStringList(key) ?? const [];
  final fresh = [for (final n in news) if (!seen.contains(n.key)) n];
  if (fresh.isEmpty) return null;
  // Enough to remember: games are tidied away after a week.
  final all = [...seen, for (final n in fresh) n.key];
  await prefs.setStringList(key, all.length > 80 ? all.sublist(all.length - 80) : all);
  return fresh.last;
}

/// The harbor the other's side comes from: where their village is shown, else
/// where it will be.
int turnHarbor(PlanetData data, Player partner, Map<String, int>? slots) {
  for (final e in data.players.entries) {
    if (e.value.id == partner.id && e.key != data.mySlot) return e.key;
  }
  if (slots?[partner.id] case final s? when s != data.mySlot) return s;
  final next = [for (final d in const [1, 7, 2, 6, 3, 5, 4]) (data.mySlot + d) % kHarborSlots];
  return next.firstWhere((s) => !data.takenSlots.contains(s), orElse: () => next.first);
}
