import 'dart:convert';
import 'dart:math' show Random;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_easy_words.dart';
import '../dictionary/local_meanings.dart';
import '../dictionary/word_list.dart' show loadNotForKids, loadWordList;
import '../online/bridges_online.dart' show nextGameNumber;
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart' show OnlineMember;
import '../online/posts_online.dart';
import '../play/play_turn.dart' show kPlayCoins, playClaimKey;
import '../play/round_game.dart' show roundClaimKey;
import '../play/plays.dart' show playWaitingProvider;
import '../play/rounds.dart' show roundTableProvider;
import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import 'bottle_save.dart';
import 'big_balloon.dart';
import 'bottle_words.dart';
import 'duck_pond.dart';
import 'fair_homes.dart';
import 'helter_skelter.dart';
import 'picture_post.dart';
import 'tug_of_words.dart';
import 'word_bridge.dart';
import '../util/saved_state.dart';
import '../daily/new_day.dart';

part 'fair_balloons.dart';
part 'fair_other_players.dart';
part 'fair_phone_games.dart';
part 'fair_ponds.dart';
part 'fair_posts.dart';
part 'fair_slides.dart';
part 'fair_waiting.dart';
part 'fair_words.dart';

// The Letter Fair's own save (spec-21), per player: bridges and Tug of Words
// matches (spec-25) with Mr. W, which finished games have paid, today's coin
// count and the footbridges built. Missing keys read as empty; no other save
// changes.

/// Coins for a finished fair game: with a person, with Mr. W.
const int kBridgeCoins = 10;
const int kBridgeCoinsMrW = 5;

/// Finished fair games (bridges and tugs together) that pay each UTC day.
const int kPaidBridgesPerDay = 3;

/// A bridge with Mr. W (seat 0 is you, seat 1 is Mr. W).
class FairBridge {
  const FairBridge({required this.id, required this.game});
  final String id;
  final BridgeGame game;

  Map<String, Object> toJson() => {'id': id, 'game': game.toJson()};
  factory FairBridge.fromJson(Map<String, dynamic> j) =>
      FairBridge(id: j['id'] as String, game: BridgeGame.fromJson(j['game'] as Map<String, dynamic>));
}

class FairData {
  const FairData({
    this.mrW = const [],
    this.claimed = const [],
    this.coinsDay = '',
    this.coinsCount = 0,
    this.bridgesBuilt = 0,
    this.mrWTugs = const [],
    this.bottle,
    this.bottlesOpened = 0,
    this.bottleSentDay = '',
    this.fromFamily = const [],
    this.pond,
    this.pondSeen = 0,
    this.mrWPonds = const [],
    this.mrWSlide,
    this.slidesSeen = const [],
    this.mrWSlidePairs = const [],
    this.mrWBalloon,
    this.balloonSeen = const [],
    this.balloonHand,
    this.mrWPosts = const [],
    this.postStars = const {},
  });

  /// Picture Post (spec-30): your posts with Mr. W (one each way at most) and
  /// the running stars for each pair you've played, by pair id.
  final List<Post> mrWPosts;
  final Map<String, int> postStars;

  /// Big Balloon (spec-29): your own balloon with Mr. W, the lift-offs you
  /// have seen (last 30 ids) and today's dealt letters.
  final Balloon? mrWBalloon;
  final List<String> balloonSeen;
  final BalloonHandSave? balloonHand;

  /// Helter Skelter (spec-28): your own slide with Mr. W, the finished slides
  /// you have looked at (last 60) and the pairs used with him (last 100).
  final Slide? mrWSlide;
  final List<String> slidesSeen;
  final List<String> mrWSlidePairs;

  /// Duck Pond (spec-27): today's own pond, how many picks were in the last
  /// reveal you saw, and the extra pond with Mr. W in progress.
  final PondSave? pond;
  final int pondSeen;
  final List<ExtraPond> mrWPonds;

  /// Bottle Words (spec-26): today's own bottle, how many were opened, the
  /// day you last sent one, and bottles from family.
  final BottleSave? bottle;
  final int bottlesOpened;
  final String bottleSentDay;
  final List<FamilyBottle> fromFamily;

  final List<FairBridge> mrW;

  /// Tug of Words matches with Mr. W (seat 0 is you, seat 1 is Mr. W).
  final List<TugGame> mrWTugs;

  /// Finished games already paid (last 60).
  final List<String> claimed;
  final String coinsDay;
  final int coinsCount;

  /// Footbridges on the planet (finished with a person; at most 3 shown).
  final int bridgesBuilt;

  FairData copyWith(
          {List<FairBridge>? mrW,
          List<String>? claimed,
          String? coinsDay,
          int? coinsCount,
          int? bridgesBuilt,
          List<TugGame>? mrWTugs,
          BottleSave? bottle,
          int? bottlesOpened,
          String? bottleSentDay,
          List<FamilyBottle>? fromFamily,
          PondSave? pond,
          int? pondSeen,
          List<ExtraPond>? mrWPonds,
          Slide? mrWSlide,
          List<String>? slidesSeen,
          List<String>? mrWSlidePairs,
          Balloon? mrWBalloon,
          List<String>? balloonSeen,
          BalloonHandSave? balloonHand,
          List<Post>? mrWPosts,
          Map<String, int>? postStars}) =>
      FairData(
        mrWPosts: mrWPosts ?? this.mrWPosts,
        postStars: postStars ?? this.postStars,
        mrWBalloon: mrWBalloon ?? this.mrWBalloon,
        balloonSeen: balloonSeen ?? this.balloonSeen,
        balloonHand: balloonHand ?? this.balloonHand,
        mrWSlide: mrWSlide ?? this.mrWSlide,
        slidesSeen: slidesSeen ?? this.slidesSeen,
        mrWSlidePairs: mrWSlidePairs ?? this.mrWSlidePairs,
        pond: pond ?? this.pond,
        pondSeen: pondSeen ?? this.pondSeen,
        mrWPonds: mrWPonds ?? this.mrWPonds,
        bottle: bottle ?? this.bottle,
        bottlesOpened: bottlesOpened ?? this.bottlesOpened,
        bottleSentDay: bottleSentDay ?? this.bottleSentDay,
        fromFamily: fromFamily ?? this.fromFamily,
        mrWTugs: mrWTugs ?? this.mrWTugs,
        mrW: mrW ?? this.mrW,
        claimed: claimed ?? this.claimed,
        coinsDay: coinsDay ?? this.coinsDay,
        coinsCount: coinsCount ?? this.coinsCount,
        bridgesBuilt: bridgesBuilt ?? this.bridgesBuilt,
      );

  Map<String, Object> toJson() => {
        'mrW': [for (final b in mrW) b.toJson()],
        'claimed': claimed,
        'coinsDay': coinsDay,
        'coinsCount': coinsCount,
        'bridgesBuilt': bridgesBuilt,
        'mrWTugs': [for (final g in mrWTugs) g.toJson()],
        if (bottle != null) 'bottle': bottle!.toJson(),
        'bottlesOpened': bottlesOpened,
        'bottleSentDay': bottleSentDay,
        'fromFamily': [for (final b in fromFamily) b.toJson()],
        if (pond != null) 'pond': pond!.toJson(),
        'pondSeen': pondSeen,
        'mrWPonds': [for (final e in mrWPonds) e.toJson()],
        if (mrWSlide != null) 'mrWSlide': mrWSlide!.toJson(),
        'slidesSeen': slidesSeen,
        'mrWSlidePairs': mrWSlidePairs,
        if (mrWBalloon != null) 'mrWBalloon': mrWBalloon!.toJson(),
        'balloonSeen': balloonSeen,
        if (balloonHand != null) 'balloonHand': balloonHand!.toJson(),
        'mrWPosts': [for (final p in mrWPosts) p.toJson()],
        'postStars': postStars,
      };

  factory FairData.fromJson(Map<String, dynamic> j) => FairData(
        mrW: [for (final b in (j['mrW'] as List? ?? const [])) FairBridge.fromJson(b as Map<String, dynamic>)],
        claimed: [for (final c in (j['claimed'] as List? ?? const [])) c as String],
        coinsDay: j['coinsDay'] as String? ?? '',
        coinsCount: j['coinsCount'] as int? ?? 0,
        bridgesBuilt: j['bridgesBuilt'] as int? ?? 0,
        bottle: j['bottle'] is Map<String, dynamic> ? BottleSave.fromJson(j['bottle'] as Map<String, dynamic>) : null,
        bottlesOpened: j['bottlesOpened'] as int? ?? 0,
        bottleSentDay: j['bottleSentDay'] as String? ?? '',
        fromFamily: [
          for (final b in (j['fromFamily'] as List? ?? const [])) FamilyBottle.fromJson(b as Map<String, dynamic>),
        ],
        pond: PondSave.fromJson(j['pond']),
        pondSeen: j['pondSeen'] as int? ?? 0,
        mrWSlide: j['mrWSlide'] is Map ? _readSlide(j['mrWSlide']) : null,
        slidesSeen: [for (final c in (j['slidesSeen'] as List? ?? const [])) c as String],
        mrWSlidePairs: [for (final c in (j['mrWSlidePairs'] as List? ?? const [])) c as String],
        mrWBalloon: j['mrWBalloon'] is Map ? _readBalloon(j['mrWBalloon']) : null,
        balloonSeen: [for (final c in (j['balloonSeen'] as List? ?? const [])) c as String],
        balloonHand: BalloonHandSave.fromJson(j['balloonHand']),
        mrWPosts: [
          for (final p in (j['mrWPosts'] as List? ?? const []))
            if (_readPost(p) case final x?) x,
        ],
        postStars: {
          if (j['postStars'] is Map)
            for (final e in (j['postStars'] as Map).entries)
              if (e.value is num) e.key as String: (e.value as num).toInt(),
        },
        mrWPonds: [
          for (final e in (j['mrWPonds'] as List? ?? const []))
            if (ExtraPond.fromJson(e) case final x?) x,
        ],
        // A match saved by the turn-based version can't be read: it is left
        // out, and everything else in the fair's save stays.
        mrWTugs: [
          for (final g in (j['mrWTugs'] as List? ?? const []))
            if (_readTug(g) case final t?) t,
        ],
      );
}

Post? _readPost(Object? json) {
  try {
    return Post.fromJson(Map<String, dynamic>.from(json as Map));
  } catch (_) {
    return null;
  }
}

Balloon? _readBalloon(Object? json) {
  try {
    return Balloon.fromJson(Map<String, dynamic>.from(json as Map));
  } catch (_) {
    return null;
  }
}

/// Today's dealt letters for Big Balloon: kept so a restart shows the same
/// hand. It belongs to [day] and to the word it was dealt for.
class BalloonHandSave {
  const BalloonHandSave({required this.day, required this.after, required this.letters});

  final String day;

  /// `<balloon id>:<last word>` the hand was dealt for.
  final String after;
  final String letters;

  Map<String, Object> toJson() => {'day': day, 'after': after, 'letters': letters};

  static BalloonHandSave? fromJson(Object? j) {
    if (j is! Map) return null;
    final day = j['day'], after = j['after'], letters = j['letters'];
    if (day is! String || after is! String || letters is! String) return null;
    return BalloonHandSave(day: day, after: after, letters: letters);
  }
}

Slide? _readSlide(Object? json) {
  try {
    return Slide.fromJson(Map<String, dynamic>.from(json as Map));
  } catch (_) {
    return null;
  }
}

TugGame? _readTug(Object? json) {
  try {
    return TugGame.fromJson(json as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

String utcDayKey(DateTime now) {
  final d = now; // the player's own calendar day (see daily_seed.dart)
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class FairController extends SavedController<FairData> {
  FairController() : super(const FairData(), saveKey: PlayerKeys.of('fairData'));

  @override
  FairData fromSaved(Object? json) => FairData.fromJson(json as Map<String, dynamic>);

  @override
  Object toSaved(FairData state) => state.toJson();

  /// Pays for something finished, once: how [key] is remembered. It counts as
  /// one of the fair's [kPaidBridgesPerDay] paid games a day, and past those it
  /// gives 0 coins. [also] is anything else that changes with it.
  Future<int> _payOnce(String key, DateTime now, {required int coins, FairData Function(FairData)? also}) async {
    await ready;
    if (state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final paidToday = state.coinsDay == day ? state.coinsCount : 0;
    final paid = state.copyWith(claimed: _newest([...state.claimed, key], 60), coinsDay: day, coinsCount: paidToday + 1);
    await change(also == null ? paid : also(paid));
    return paidToday >= kPaidBridgesPerDay ? 0 : coins;
  }

  static int _coinsWith({required bool mrW}) => mrW ? kBridgeCoinsMrW : kBridgeCoins;

  /// The last [n] of [all], so a list in the save can't grow for ever.
  static List<String> _newest(List<String> all, int n) => all.length > n ? all.sublist(all.length - n) : all;

  FairBridge? mrWBridge(String id) => state.mrW.where((b) => b.id == id).firstOrNull;

  /// A new bridge with Mr. W (one at a time: an open one is reused).
  Future<FairBridge> startWithMrW(BridgeGame game, DateTime now) async {
    await ready;
    for (final b in state.mrW) {
      if (!b.game.done) return b;
    }
    final bridge = FairBridge(id: 'w${now.millisecondsSinceEpoch}', game: game);
    await change(state.copyWith(mrW: [...state.mrW.where((b) => !b.game.done), bridge]));
    return bridge;
  }

  Future<void> updateMrW(String id, BridgeGame game) => change(state.copyWith(mrW: [for (final b in state.mrW) b.id == id ? FairBridge(id: id, game: game) : b]));

  TugGame? mrWTug(String id) => state.mrWTugs.where((g) => g.id == id).firstOrNull;

  /// A new match with Mr. W (one at a time: an open one is reused).
  Future<TugGame> startTugWithMrW(TugGame game) async {
    await ready;
    for (final g in state.mrWTugs) {
      if (!g.done) return g;
    }
    await change(state.copyWith(mrWTugs: [...state.mrWTugs.where((g) => !g.done), game]));
    return game;
  }

  Future<void> updateMrWTug(TugGame game) => change(state.copyWith(mrWTugs: [for (final g in state.mrWTugs) g.id == game.id ? game : g]));

  /// Today's own bottle (null when none was started today).
  BottleSave? bottleOn(DateTime now) => state.bottle?.day == utcDayKey(now) ? state.bottle : null;

  /// Starts (or returns) today's own bottle of [letters] letters.
  Future<BottleSave> startBottle(int letters, DateTime now) async {
    await ready;
    final today = bottleOn(now);
    if (today != null) return today;
    final fresh = BottleSave(day: utcDayKey(now), letters: letters);
    await change(state.copyWith(bottle: fresh));
    return fresh;
  }

  /// Keeps today's guesses (so leaving halfway keeps them).
  Future<void> saveBottle(BottleGame game) async {
    final b = state.bottle;
    if (b == null) return;
    await change(state.copyWith(bottle: b.copyWith(guesses: game.guesses, done: game.done, found: game.found)));
  }

  /// Pays today's opened bottle once, outside the fair's 3 a day: 10 coins,
  /// 5 if it opened itself. Counts it in "Bottles opened".
  Future<int> claimBottle() async {
    await ready;
    final b = state.bottle;
    if (b == null || !b.done || b.paid) return 0;
    await change(state.copyWith(bottle: b.copyWith(paid: true), bottlesOpened: state.bottlesOpened + 1));
    return b.found ? kBottleCoins : kBottleCoinsSelf;
  }

  FamilyBottle? familyBottle(String id) => state.fromFamily.where((b) => b.id == id).firstOrNull;

  /// Keeps a bottle from family; one with the same id is kept once.
  Future<void> receiveBottle(FamilyBottle bottle) async {
    await ready;
    if (state.fromFamily.any((b) => b.id == bottle.id) || state.claimed.contains(bottleClaimKey(bottle.id))) return;
    await change(state.copyWith(fromFamily: [...state.fromFamily, bottle]));
  }

  Future<void> saveFamilyBottle(String id, BottleGame game) async {
    await change(state.copyWith(fromFamily: [
      for (final b in state.fromFamily)
        b.id == id ? b.copyWith(guesses: game.guesses, done: game.done, found: game.found) : b,
    ]));
  }

  /// Pays an opened bottle from family once, like a fair game (it counts in
  /// the 3 a day), then lets it go.
  Future<int> claimFamilyBottle(String id, DateTime now) async {
    await ready;
    if (familyBottle(id)?.done != true) return 0;
    return _payOnce(
      bottleClaimKey(id),
      now,
      coins: kBridgeCoins,
      also: (s) => s.copyWith(
        bottlesOpened: s.bottlesOpened + 1,
        fromFamily: [for (final x in s.fromFamily) if (x.id != id) x],
      ),
    );
  }

  /// Today's own pond (null when none was started today).
  PondSave? pondOn(DateTime now) => state.pond?.day == pondDayNumber(now) ? state.pond : null;

  Future<PondSave> startPond(DateTime now) async {
    await ready;
    final today = pondOn(now);
    if (today != null) return today;
    final fresh = PondSave(day: pondDayNumber(now));
    await change(state.copyWith(pond: fresh));
    return fresh;
  }

  /// Keeps the word being built and the kept words (leaving halfway keeps them).
  Future<void> savePond(PondSave save) => change(state.copyWith(pond: save));

  /// Pays today's finished pond once, outside the fair's 3 a day.
  Future<int> claimPond() async {
    await ready;
    final p = state.pond;
    if (p == null || !p.done || p.paid) return 0;
    await change(state.copyWith(pond: p.copyWith(paid: true)));
    return kPondCoins;
  }

  Future<void> markPondSeen(int picks) async {
    if (state.pondSeen == picks) return;
    await change(state.copyWith(pondSeen: picks));
  }

  /// An extra pond with Mr. W (one at a time: an unfinished one is reused).
  Future<ExtraPond> startExtraPond(ExtraPond fresh) async {
    await ready;
    for (final e in state.mrWPonds) {
      if (!e.save.done) return e;
    }
    await change(state.copyWith(mrWPonds: [fresh]));
    return fresh;
  }

  Future<void> saveExtraPond(ExtraPond e) => change(state.copyWith(mrWPonds: [for (final x in state.mrWPonds) x.id == e.id ? e : x]));

  /// Pays a finished extra pond once: like a fair game with Mr. W (it counts
  /// in the 3 a day).
  Future<int> claimExtraPond(String id, DateTime now) => _payOnce(
        pondClaimKey(id),
        now,
        coins: kBridgeCoinsMrW,
        also: (s) => s.copyWith(mrWPonds: [for (final x in s.mrWPonds) if (x.id != id || !x.save.done) x]),
      );

  /// Hide the hen and Draw it (play/plays.dart): your coins for a turn that is
  /// over, whichever side of it you were on.
  Future<int> claimPlay(String id, DateTime now) => _payOnce(playClaimKey(id), now, coins: kPlayCoins);

  /// Pass it on and Who said it? (play/rounds.dart): your coins for a round
  /// that is over and that you were in.
  Future<int> claimRound(String id, DateTime now) => _payOnce(roundClaimKey(id), now, coins: kPlayCoins);

  // --- Helter Skelter (spec-28) ---

  /// Your own slide with Mr. W: starts [fresh] when there is none (or it is
  /// finished and [force]); otherwise keeps the open one.
  Future<Slide> startMrWSlide(Slide fresh, {bool force = false}) async {
    await ready;
    final open = state.mrWSlide;
    if (open != null && (!open.done || !force)) return open;
    await change(state.copyWith(
      mrWSlide: fresh,
      mrWSlidePairs: rememberPair(state.mrWSlidePairs, pairKey(fresh)),
    ));
    return fresh;
  }

  /// Keeps the slide with Mr. W after a step.
  Future<void> saveMrWSlide(Slide slide) => change(state.copyWith(mrWSlide: slide));

  /// Notes that you looked at finished slide [id] (so its red number clears).
  Future<void> markSlideSeen(String id) async {
    if (state.slidesSeen.contains(id)) return;
    await change(state.copyWith(slidesSeen: _newest([...state.slidesSeen, id], 60)));
  }

  /// Pays finished slide [id] once, like a fair game: 10 coins (5 with Mr. W),
  /// inside the fair's 3 paid games a day.
  Future<int> claimSlide(String id, {required bool withMrW, required DateTime now}) =>
      _payOnce(slideClaimKey(id), now, coins: _coinsWith(mrW: withMrW));

  // --- Big Balloon (spec-29) ---

  Balloon? get mrWBalloon => state.mrWBalloon;

  /// Keeps your own balloon with Mr. W.
  Future<void> saveMrWBalloon(Balloon balloon) async {
    await ready;
    await change(state.copyWith(mrWBalloon: balloon));
  }

  /// Notes that you saw the lift-off of balloon [id] (so its red number clears).
  Future<void> markBalloonSeen(String id) async {
    await ready;
    if (state.balloonSeen.contains(id)) return;
    await change(state.copyWith(balloonSeen: _newest([...state.balloonSeen, id], 30)));
  }

  /// Pays lift-off [id] once: [kBalloonCoins] each, on top of (never part of)
  /// the fair's 3 paid games a day.
  Future<int> claimBalloon(String id) async {
    await ready;
    final key = balloonClaimKey(id);
    if (state.claimed.contains(key)) return 0;
    await change(state.copyWith(claimed: _newest([...state.claimed, key], 60)));
    return kBalloonCoins;
  }

  /// Keeps today's hand so a restart shows the same letters.
  Future<void> saveBalloonHand(BalloonHandSave hand) async {
    await ready;
    await change(state.copyWith(balloonHand: hand));
  }

  // --- Picture Post (spec-30) ---

  /// Keeps your post with Mr. W (a new one, or after a step).
  Future<void> saveMrWPost(Post post) async {
    await ready;
    await change(state.copyWith(mrWPosts: [...state.mrWPosts.where((p) => p.id != post.id), post]));
  }

  /// Pays finished post [id] once, like a fair game: 10 coins (5 with Mr. W),
  /// inside the fair's 3 paid games a day. Adds its [stars] to the running
  /// total for [pair] and lets a post with Mr. W go.
  Future<int> claimPost(String id,
          {required bool withMrW, required int stars, required String pair, required DateTime now}) =>
      _payOnce(
        postClaimKey(id),
        now,
        coins: _coinsWith(mrW: withMrW),
        also: (s) => s.copyWith(
          postStars: {...s.postStars, pair: (s.postStars[pair] ?? 0) + stars},
          mrWPosts: [for (final p in s.mrWPosts) if (p.id != id) p],
        ),
      );

  Future<void> markBottleSent(DateTime now) => change(state.copyWith(bottleSentDay: utcDayKey(now)));

  /// Pays for finished game [id] once: the coins (0 once today's three are
  /// paid, or if it was paid before). A bridge with a person also adds a
  /// footbridge; a [tug] never does.
  Future<int> claim(String id, {required bool withMrW, required DateTime now, bool tug = false}) => _payOnce(
        tug ? tugClaimKey(id) : id,
        now,
        coins: _coinsWith(mrW: withMrW),
        also: (s) => s.copyWith(
          bridgesBuilt: withMrW || tug ? s.bridgesBuilt : s.bridgesBuilt + 1,
          mrW: tug ? s.mrW : [for (final b in s.mrW) if (b.id != id) b],
          mrWTugs: tug ? [for (final g in s.mrWTugs) if (g.id != id) g] : s.mrWTugs,
        ),
      );
}

/// Coins for today's pond, once a day, outside the fair's 3.
const int kPondCoins = 10;

/// How a finished post is remembered as paid.
String postClaimKey(String id) => 'post:$id';

/// How a finished slide is remembered as paid.
String slideClaimKey(String id) => 'slide:$id';

/// How a balloon's lift-off is remembered as paid.
String balloonClaimKey(String id) => 'balloon:$id';

/// How an extra pond with Mr. W is remembered as paid.
String pondClaimKey(String id) => 'pond:$id';

/// Coins for opening today's bottle, and when it opened itself.
const int kBottleCoins = 10;
const int kBottleCoinsSelf = 5;

/// How a bottle from family is remembered as paid.
String bottleClaimKey(String id) => 'bottle:$id';

/// How a finished tug is remembered as paid. Online tugs and bridges are
/// named the same way, so a tug says it is one.
String tugClaimKey(String id) => 'tug:$id';

final fairProvider = StateNotifierProvider<FairController, FairData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return FairController();
});

