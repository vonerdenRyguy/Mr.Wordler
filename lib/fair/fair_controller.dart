import 'dart:convert';
import 'dart:math' show Random;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_easy_words.dart';
import '../dictionary/local_meanings.dart';
import '../dictionary/word_list.dart' show kWordListAsset, loadNotForKids, loadWordList;
import '../online/bridges_online.dart' show nextGameNumber;
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart' show OnlineMember;
import '../online/posts_online.dart';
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
import '../util/keep_unreadable.dart';
import '../daily/new_day.dart';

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

class FairController extends StateNotifier<FairData> {
  FairController() : super(const FairData()) {
    _ready = _load();
  }

  final String _key = PlayerKeys.of('fairData');
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null || !mounted) return;
    try {
      state = FairData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Unreadable: start empty, as if new.
      await keepUnreadable(await SharedPreferences.getInstance(), _key, raw);
    }
  }

  Future<void> _save() async {
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(state.toJson()));
  }

  FairBridge? mrWBridge(String id) {
    for (final b in state.mrW) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// A new bridge with Mr. W (one at a time: an open one is reused).
  Future<FairBridge> startWithMrW(BridgeGame game, DateTime now) async {
    await _ready;
    for (final b in state.mrW) {
      if (!b.game.done) return b;
    }
    final bridge = FairBridge(id: 'w${now.millisecondsSinceEpoch}', game: game);
    state = state.copyWith(mrW: [...state.mrW.where((b) => !b.game.done), bridge]);
    await _save();
    return bridge;
  }

  Future<void> updateMrW(String id, BridgeGame game) async {
    state = state.copyWith(mrW: [for (final b in state.mrW) b.id == id ? FairBridge(id: id, game: game) : b]);
    await _save();
  }

  TugGame? mrWTug(String id) {
    for (final g in state.mrWTugs) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// A new match with Mr. W (one at a time: an open one is reused).
  Future<TugGame> startTugWithMrW(TugGame game) async {
    await _ready;
    for (final g in state.mrWTugs) {
      if (!g.done) return g;
    }
    state = state.copyWith(mrWTugs: [...state.mrWTugs.where((g) => !g.done), game]);
    await _save();
    return game;
  }

  Future<void> updateMrWTug(TugGame game) async {
    state = state.copyWith(mrWTugs: [for (final g in state.mrWTugs) g.id == game.id ? game : g]);
    await _save();
  }

  /// Today's own bottle (null when none was started today).
  BottleSave? bottleOn(DateTime now) => state.bottle?.day == utcDayKey(now) ? state.bottle : null;

  /// Starts (or returns) today's own bottle of [letters] letters.
  Future<BottleSave> startBottle(int letters, DateTime now) async {
    await _ready;
    final today = bottleOn(now);
    if (today != null) return today;
    final fresh = BottleSave(day: utcDayKey(now), letters: letters);
    state = state.copyWith(bottle: fresh);
    await _save();
    return fresh;
  }

  /// Keeps today's guesses (so leaving halfway keeps them).
  Future<void> saveBottle(BottleGame game) async {
    final b = state.bottle;
    if (b == null) return;
    state = state.copyWith(bottle: b.copyWith(guesses: game.guesses, done: game.done, found: game.found));
    await _save();
  }

  /// Pays today's opened bottle once, outside the fair's 3 a day: 10 coins,
  /// 5 if it opened itself. Counts it in "Bottles opened".
  Future<int> claimBottle() async {
    await _ready;
    final b = state.bottle;
    if (b == null || !b.done || b.paid) return 0;
    state = state.copyWith(bottle: b.copyWith(paid: true), bottlesOpened: state.bottlesOpened + 1);
    await _save();
    return b.found ? kBottleCoins : kBottleCoinsSelf;
  }

  FamilyBottle? familyBottle(String id) {
    for (final b in state.fromFamily) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Keeps a bottle from family; one with the same id is kept once.
  Future<void> receiveBottle(FamilyBottle bottle) async {
    await _ready;
    if (state.fromFamily.any((b) => b.id == bottle.id) || state.claimed.contains(bottleClaimKey(bottle.id))) return;
    state = state.copyWith(fromFamily: [...state.fromFamily, bottle]);
    await _save();
  }

  Future<void> saveFamilyBottle(String id, BottleGame game) async {
    state = state.copyWith(fromFamily: [
      for (final b in state.fromFamily)
        b.id == id ? b.copyWith(guesses: game.guesses, done: game.done, found: game.found) : b,
    ]);
    await _save();
  }

  /// Pays an opened bottle from family once, like a fair game (it counts in
  /// the 3 a day), then lets it go.
  Future<int> claimFamilyBottle(String id, DateTime now) async {
    await _ready;
    final key = bottleClaimKey(id);
    final b = familyBottle(id);
    if (b == null || !b.done || state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : kBridgeCoins;
    final claimed = [...state.claimed, key];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
      bottlesOpened: state.bottlesOpened + 1,
      fromFamily: [
        for (final x in state.fromFamily)
          if (x.id != id) x
      ],
    );
    await _save();
    return coins;
  }

  /// Today's own pond (null when none was started today).
  PondSave? pondOn(DateTime now) => state.pond?.day == pondDayNumber(now) ? state.pond : null;

  Future<PondSave> startPond(DateTime now) async {
    await _ready;
    final today = pondOn(now);
    if (today != null) return today;
    final fresh = PondSave(day: pondDayNumber(now));
    state = state.copyWith(pond: fresh);
    await _save();
    return fresh;
  }

  /// Keeps the word being built and the kept words (leaving halfway keeps them).
  Future<void> savePond(PondSave save) async {
    state = state.copyWith(pond: save);
    await _save();
  }

  /// Pays today's finished pond once, outside the fair's 3 a day.
  Future<int> claimPond() async {
    await _ready;
    final p = state.pond;
    if (p == null || !p.done || p.paid) return 0;
    state = state.copyWith(pond: p.copyWith(paid: true));
    await _save();
    return kPondCoins;
  }

  Future<void> markPondSeen(int picks) async {
    if (state.pondSeen == picks) return;
    state = state.copyWith(pondSeen: picks);
    await _save();
  }

  /// An extra pond with Mr. W (one at a time: an unfinished one is reused).
  Future<ExtraPond> startExtraPond(ExtraPond fresh) async {
    await _ready;
    for (final e in state.mrWPonds) {
      if (!e.save.done) return e;
    }
    state = state.copyWith(mrWPonds: [fresh]);
    await _save();
    return fresh;
  }

  Future<void> saveExtraPond(ExtraPond e) async {
    state = state.copyWith(mrWPonds: [for (final x in state.mrWPonds) x.id == e.id ? e : x]);
    await _save();
  }

  /// Pays a finished extra pond once: like a fair game with Mr. W (it counts
  /// in the 3 a day).
  Future<int> claimExtraPond(String id, DateTime now) async {
    await _ready;
    final key = pondClaimKey(id);
    if (state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : kBridgeCoinsMrW;
    final claimed = [...state.claimed, key];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
      mrWPonds: [for (final x in state.mrWPonds) if (x.id != id || !x.save.done) x],
    );
    await _save();
    return coins;
  }

  // --- Helter Skelter (spec-28) ---

  /// Your own slide with Mr. W: starts [fresh] when there is none (or it is
  /// finished and [force]); otherwise keeps the open one.
  Future<Slide> startMrWSlide(Slide fresh, {bool force = false}) async {
    await _ready;
    final open = state.mrWSlide;
    if (open != null && (!open.done || !force)) return open;
    state = state.copyWith(
      mrWSlide: fresh,
      mrWSlidePairs: rememberPair(state.mrWSlidePairs, pairKey(fresh)),
    );
    await _save();
    return fresh;
  }

  /// Keeps the slide with Mr. W after a step.
  Future<void> saveMrWSlide(Slide slide) async {
    state = state.copyWith(mrWSlide: slide);
    await _save();
  }

  /// Notes that you looked at finished slide [id] (so its red number clears).
  Future<void> markSlideSeen(String id) async {
    if (state.slidesSeen.contains(id)) return;
    final seen = [...state.slidesSeen, id];
    state = state.copyWith(slidesSeen: seen.length > 60 ? seen.sublist(seen.length - 60) : seen);
    await _save();
  }

  /// Pays finished slide [id] once, like a fair game: 10 coins (5 with Mr. W),
  /// inside the fair's 3 paid games a day.
  Future<int> claimSlide(String id, {required bool withMrW, required DateTime now}) async {
    await _ready;
    final key = slideClaimKey(id);
    if (state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : (withMrW ? kBridgeCoinsMrW : kBridgeCoins);
    final claimed = [...state.claimed, key];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
    );
    await _save();
    return coins;
  }

  // --- Big Balloon (spec-29) ---

  Balloon? get mrWBalloon => state.mrWBalloon;

  /// Keeps your own balloon with Mr. W.
  Future<void> saveMrWBalloon(Balloon balloon) async {
    await _ready;
    state = state.copyWith(mrWBalloon: balloon);
    await _save();
  }

  /// Notes that you saw the lift-off of balloon [id] (so its red number clears).
  Future<void> markBalloonSeen(String id) async {
    await _ready;
    if (state.balloonSeen.contains(id)) return;
    final seen = [...state.balloonSeen, id];
    state = state.copyWith(balloonSeen: seen.length > 30 ? seen.sublist(seen.length - 30) : seen);
    await _save();
  }

  /// Pays lift-off [id] once: [kBalloonCoins] each, on top of (never part of)
  /// the fair's 3 paid games a day.
  Future<int> claimBalloon(String id) async {
    await _ready;
    final key = balloonClaimKey(id);
    if (state.claimed.contains(key)) return 0;
    final claimed = [...state.claimed, key];
    state = state.copyWith(claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed);
    await _save();
    return kBalloonCoins;
  }

  /// Keeps today's hand so a restart shows the same letters.
  Future<void> saveBalloonHand(BalloonHandSave hand) async {
    await _ready;
    state = state.copyWith(balloonHand: hand);
    await _save();
  }

  // --- Picture Post (spec-30) ---

  /// Keeps your post with Mr. W (a new one, or after a step).
  Future<void> saveMrWPost(Post post) async {
    await _ready;
    state = state.copyWith(mrWPosts: [...state.mrWPosts.where((p) => p.id != post.id), post]);
    await _save();
  }

  /// Pays finished post [id] once, like a fair game: 10 coins (5 with Mr. W),
  /// inside the fair's 3 paid games a day. Adds its [stars] to the running
  /// total for [pair] and lets a post with Mr. W go.
  Future<int> claimPost(String id,
      {required bool withMrW, required int stars, required String pair, required DateTime now}) async {
    await _ready;
    final key = postClaimKey(id);
    if (state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : (withMrW ? kBridgeCoinsMrW : kBridgeCoins);
    final claimed = [...state.claimed, key];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
      postStars: {...state.postStars, pair: (state.postStars[pair] ?? 0) + stars},
      mrWPosts: [for (final p in state.mrWPosts) if (p.id != id) p],
    );
    await _save();
    return coins;
  }

  Future<void> markBottleSent(DateTime now) async {
    state = state.copyWith(bottleSentDay: utcDayKey(now));
    await _save();
  }

  /// Pays for finished game [id] once: the coins (0 once today's three are
  /// paid, or if it was paid before). A bridge with a person also adds a
  /// footbridge; a [tug] never does.
  Future<int> claim(String id, {required bool withMrW, required DateTime now, bool tug = false}) async {
    await _ready;
    final key = tug ? tugClaimKey(id) : id;
    if (state.claimed.contains(key)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : (withMrW ? kBridgeCoinsMrW : kBridgeCoins);
    final claimed = [...state.claimed, key];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
      bridgesBuilt: withMrW || tug ? state.bridgesBuilt : state.bridgesBuilt + 1,
      mrW: [
        for (final b in state.mrW)
          if (tug || b.id != id) b
      ],
      mrWTugs: [
        for (final g in state.mrWTugs)
          if (!tug || g.id != id) g
      ],
    );
    await _save();
    return coins;
  }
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

/// How [player]'s Bottle Words went today, read from their own save (they
/// must have opened it); null if they haven't. The word is worked out from
/// the day, so another length's word can be shown.
Future<BottleResult?> bottleResultOf(Player player, BottleWords words, DateTime now) async {
  final raw = (await SharedPreferences.getInstance()).getString('${player.prefix}fairData');
  if (raw == null) return null;
  try {
    final b = FairData.fromJson(jsonDecode(raw) as Map<String, dynamic>).bottle;
    if (b == null || !b.done || b.day != utcDayKey(now) || !words.answers.containsKey(b.letters)) return null;
    return BottleResult(
      day: b.day,
      letters: b.letters,
      tries: b.guesses.length,
      found: b.found,
      word: bottleWordFor(now, b.letters, words).word,
    );
  } catch (_) {
    return null;
  }
}

/// Puts a bottle in another player's own save (they open it the next time
/// they open the fair). [BottleSend.full] when they already have
/// [kBottlesWaiting] waiting.
Future<BottleSend> sendPhoneBottle({
  required Player from,
  required Player to,
  required String word,
  required DateTime now,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final key = '${to.prefix}fairData';
  var data = const FairData();
  final raw = prefs.getString(key);
  if (raw != null) {
    try {
      data = FairData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return BottleSend.failed;
    }
  }
  if (data.fromFamily.where((b) => !b.done).length >= kBottlesWaiting) return BottleSend.full;
  final bottle = FamilyBottle(
    id: 'b${now.millisecondsSinceEpoch}_${from.id}',
    from: from.id,
    fromName: from.name,
    word: word.toUpperCase(),
  );
  data = data.copyWith(fromFamily: [...data.fromFamily, bottle]);
  await prefs.setString(key, jsonEncode(data.toJson()));
  return BottleSend.sent;
}

/// A level saved for [player] on this phone (null if never chosen).
Future<WordLevel?> savedWordLevelOf(Player player) async =>
    wordLevelFromName((await SharedPreferences.getInstance()).getString('${player.prefix}wordLevel'));

/// Footbridges another player of this phone has built (read from their own
/// save; for their village on the planet).
Future<int> footbridgesOf(Player player) async {
  final raw = (await SharedPreferences.getInstance()).getString('${player.prefix}fairData');
  if (raw == null) return 0;
  try {
    return FairData.fromJson(jsonDecode(raw) as Map<String, dynamic>).bridgesBuilt;
  } catch (_) {
    return 0;
  }
}

final fairProvider = StateNotifierProvider<FairController, FairData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return FairController();
});

/// Open fair games (bridges and tugs together) one person may have at a time.
const int kMaxOpenFairGames = 6;

/// A bridge between two players of this phone. Seat 0 started it and plays
/// first. [paid] lists who has collected the finish; once both have, it goes.
class PhoneBridge {
  const PhoneBridge({required this.id, required this.seats, required this.game, this.paid = const []});
  final String id;
  final List<String> seats;
  final BridgeGame game;
  final List<String> paid;

  int seatOf(String playerId) => seats.indexOf(playerId);
  String partnerOf(String playerId) => seats[1 - seatOf(playerId)];

  /// Waiting on [playerId]: their turn, or finished and not yet collected.
  bool waitingOn(String playerId) =>
      seats.contains(playerId) &&
      (game.done
          ? !paid.contains(playerId)
          // One you started and haven't played yet isn't waiting on you.
          : game.turn == seatOf(playerId) && (game.planks.isNotEmpty || game.triedAgain));

  PhoneBridge copyWith({BridgeGame? game, List<String>? paid}) =>
      PhoneBridge(id: id, seats: seats, game: game ?? this.game, paid: paid ?? this.paid);

  Map<String, Object> toJson() => {'id': id, 'seats': seats, 'game': game.toJson(), 'paid': paid};
  factory PhoneBridge.fromJson(Map<String, dynamic> j) => PhoneBridge(
        id: j['id'] as String,
        seats: [for (final s in j['seats'] as List) s as String],
        game: BridgeGame.fromJson(j['game'] as Map<String, dynamic>),
        paid: [for (final p in (j['paid'] as List? ?? const [])) p as String],
      );
}

/// Bridges between players of this phone, saved once for the phone
/// (`fairPhoneData`), so whoever holds it sees their own turns.
class FairPhoneController extends StateNotifier<List<PhoneBridge>> {
  FairPhoneController() : super(const []) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhoneData';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = [for (final b in jsonDecode(raw) as List) PhoneBridge.fromJson(b as Map<String, dynamic>)];
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  Future<void> _save() async {
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode([for (final b in state) b.toJson()]));
  }

  PhoneBridge? byId(String id) {
    for (final b in state) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// The open bridge between [a] and [b], if any (one per pair).
  PhoneBridge? openBetween(String a, String b) {
    for (final x in state) {
      if (!x.game.done && x.seats.contains(a) && x.seats.contains(b)) return x;
    }
    return null;
  }

  /// A new bridge started by [me] with [partner]; an open one is reused.
  Future<PhoneBridge> start(String me, String partner, BridgeGame game, DateTime now) async {
    await _ready;
    final open = openBetween(me, partner);
    if (open != null) return open;
    final bridge = PhoneBridge(id: 'f${now.millisecondsSinceEpoch}', seats: [me, partner], game: game);
    state = [...state, bridge];
    await _save();
    return bridge;
  }

  Future<void> update(String id, BridgeGame game) async {
    state = [for (final b in state) b.id == id ? b.copyWith(game: game) : b];
    await _save();
  }

  /// [playerId] has collected finished bridge [id]; it goes once both have.
  Future<void> markPaid(String id, String playerId) async {
    state = [
      for (final b in state)
        if (b.id != id)
          b
        else if (b.paid.contains(playerId))
          b
        else if (b.paid.length + 1 < 2)
          b.copyWith(paid: [...b.paid, playerId]),
    ];
    await _save();
  }
}

final fairPhoneProvider = StateNotifierProvider<FairPhoneController, List<PhoneBridge>>((ref) => FairPhoneController());

/// A Tug of Words match between two players of this phone. Seat 0 started it.
/// [paid] lists who has collected the finish; once both have, it goes.
class PhoneTug {
  const PhoneTug({required this.game, this.paid = const []});
  final TugGame game;
  final List<String> paid;

  String get id => game.id;
  bool has(String playerId) => game.seatOf(playerId) >= 0;
  String partnerOf(String playerId) => game.seats[1 - game.seatOf(playerId)].id;

  /// Waiting on [playerId]: their turn, or finished and not yet collected.
  bool waitingOn(String playerId) =>
      has(playerId) && (game.done ? !paid.contains(playerId) : game.waiting(game.seatOf(playerId)));

  Map<String, Object> toJson() => {'game': game.toJson(), 'paid': paid};
  factory PhoneTug.fromJson(Map<String, dynamic> j) => PhoneTug(
        game: TugGame.fromJson(j['game'] as Map<String, dynamic>),
        paid: [for (final p in (j['paid'] as List? ?? const [])) p as String],
      );

  /// Null for a match saved by the turn-based version.
  static PhoneTug? tryParse(Object? json) {
    try {
      return PhoneTug.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

/// Matches between players of this phone, saved once for the phone under its
/// own key (`fairPhoneTugs`), so the bridges' save reads as before.
class FairPhoneTugController extends StateNotifier<List<PhoneTug>> {
  FairPhoneTugController() : super(const []) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhoneTugs';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = [
        for (final t in jsonDecode(raw) as List)
          if (PhoneTug.tryParse(t) case final p?) p,
      ];
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  Future<void> _save() async {
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode([for (final t in state) t.toJson()]));
  }

  PhoneTug? byId(String id) {
    for (final t in state) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The open match between [a] and [b], if any (one per pair).
  PhoneTug? openBetween(String a, String b) {
    for (final t in state) {
      if (!t.game.done && t.has(a) && t.has(b)) return t;
    }
    return null;
  }

  /// Keeps the new match [game]; an open one between the two is reused.
  Future<PhoneTug> start(TugGame game) async {
    await _ready;
    final open = openBetween(game.seats[0].id, game.seats[1].id);
    if (open != null) return open;
    final tug = PhoneTug(game: game);
    state = [...state, tug];
    await _save();
    return tug;
  }

  Future<void> update(TugGame game) async {
    state = [for (final t in state) t.id == game.id ? PhoneTug(game: game, paid: t.paid) : t];
    await _save();
  }

  /// [playerId] has collected finished match [id]; it goes once both have.
  Future<void> markPaid(String id, String playerId) async {
    state = [
      for (final t in state)
        if (t.id != id)
          t
        else if (t.paid.contains(playerId))
          t
        else if (t.paid.length + 1 < 2)
          PhoneTug(game: t.game, paid: [...t.paid, playerId]),
    ];
    await _save();
  }
}

final fairPhoneTugProvider =
    StateNotifierProvider<FairPhoneTugController, List<PhoneTug>>((ref) => FairPhoneTugController());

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

/// Who else picked in today's Duck Pond, by id and name, and how many people
/// are expected to (everyone in the family; 0 when playing alone).
class PondCrowd {
  const PondCrowd({this.others = const [], this.names = const {}, this.expected = 0});
  final List<PondPick> others;
  final Map<String, String> names;
  final int expected;
}

/// Today's kept words of the players of this phone, saved once for the phone
/// under its own key (`fairPhonePonds`): `{day, picks: {playerId: {words,
/// level}}}`. Only today's are kept.
class PhonePonds {
  const PhonePonds({this.day = -1, this.picks = const {}});
  final int day;
  final Map<String, ({List<String> words, WordLevel level})> picks;

  Map<String, Object> toJson() => {
        'day': day,
        'picks': {
          for (final e in picks.entries) e.key: {'words': e.value.words, 'level': e.value.level.index},
        },
      };

  static PhonePonds fromJson(Object? j) {
    if (j is! Map || j['day'] is! int) return const PhonePonds();
    final raw = j['picks'];
    return PhonePonds(day: j['day'] as int, picks: {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value is Map && (e.value as Map)['words'] is List && (e.value as Map)['level'] is int)
            e.key as String: (
              words: [for (final w in (e.value as Map)['words'] as List) w as String],
              level: WordLevel.values[((e.value as Map)['level'] as int).clamp(0, WordLevel.values.length - 1)],
            ),
    });
  }
}

class FairPhonePondController extends StateNotifier<PhonePonds> {
  FairPhonePondController() : super(const PhonePonds()) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhonePonds';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = PhonePonds.fromJson(jsonDecode(raw));
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  /// [playerId] is done with [words]; a new day starts the list afresh.
  Future<void> record(int day, String playerId, List<String> words, WordLevel level) async {
    await _ready;
    final base = state.day == day ? state.picks : const <String, ({List<String> words, WordLevel level})>{};
    state = PhonePonds(day: day, picks: {...base, playerId: (words: words, level: level)});
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode(state.toJson()));
  }
}

final fairPhonePondProvider =
    StateNotifierProvider<FairPhonePondController, PhonePonds>((ref) => FairPhonePondController());

/// The family's picks for today's pond. Alone it is empty; the one-phone
/// family reads the phone's list, an online family the server's.
final pondCrowdProvider = Provider<PondCrowd>((ref) {
  ref.watch(todayKeyProvider);
  final players = ref.watch(playersProvider);
  final me = ref.watch(currentPlayerIdProvider);
  final online = ref.watch(familyOnlineProvider);
  final family = online.family;
  final uid = online.account?.uid;
  if (online.stage == OnlineStage.member && family != null && uid != null) {
    // A family of one is alone: Mr. W picks with them.
    if (family.members.length < 2) return const PondCrowd();
    return PondCrowd(
      others: [
        for (final e in online.pond.entries)
          if (e.key != uid) PondPick(player: e.key, level: e.value.level, words: e.value.words, doneAt: e.value.at),
      ]..sort((a, b) => a.doneAt.compareTo(b.doneAt)),
      names: {for (final m in family.members) m.uid: m.name},
      expected: family.members.length,
    );
  }
  if (players.isFamily) {
    final phone = ref.watch(fairPhonePondProvider);
    final today = pondDayNumber(DateTime.now());
    return PondCrowd(
      others: [
        if (phone.day == today)
          for (final p in players.players)
            if (p.id != me && phone.picks[p.id] != null)
              PondPick(player: p.id, level: phone.picks[p.id]!.level, words: phone.picks[p.id]!.words),
      ],
      names: {for (final p in players.players) p.id: p.name},
      expected: players.players.length,
    );
  }
  return const PondCrowd();
});

/// Duck Pond waiting: today's pond until you are done, then 1 again when
/// someone new has picked since you last looked.
final pondWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final fair = ref.watch(fairProvider);
  final crowd = ref.watch(pondCrowdProvider);
  final today = fair.pond?.day == pondDayNumber(DateTime.now()) ? fair.pond : null;
  if (today == null || !today.done) return 1;
  return crowd.others.length > fair.pondSeen ? 1 : 0;
});

/// Every word a pond may be spelled with. Tests override it.
final pondWordsProvider = FutureProvider<Set<String>>((ref) => loadWordList());

/// The 400 ponds, loaded once. Tests override it.
final pondsProvider = FutureProvider<List<Pond>>((ref) async {
  final json = jsonDecode(await rootBundle.loadString('assets/words/duck_ponds.json')) as List;
  return [for (final p in json) Pond.fromJson(p as Map<String, dynamic>)];
});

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
      bottles +
      of(FairGame.pond, pondWaitingProvider) +
      of(FairGame.slide, slideWaitingProvider) +
      of(FairGame.balloon, balloonWaitingProvider) +
      of(FairGame.post, postWaitingProvider);
});

// --- Helter Skelter (spec-28): where the slide comes from ---

/// The seat Mr. W steps from.
const String kMrWSeat = 'mrw';

/// Who a slide is shared with. Alone, you and Mr. W take turns.
enum SkelterMode { mrW, phone, online }

/// The words of each length (3 and 4): everyday words, every real word, and
/// the words a slide may start and end on.
class SkelterData {
  SkelterData({required this.graphs, required this.ends});
  final Map<int, SkelterGraph> graphs;
  final Map<int, List<String>> ends;
  SkelterGraph graph(int letters) => graphs[letters]!;
}

/// Loaded once. Tests override it with a small graph.
final skelterDataProvider = FutureProvider<SkelterData>((ref) async {
  final words = await loadWordList();
  final json = jsonDecode(await rootBundle.loadString('assets/words/skelter_words.json')) as Map<String, dynamic>;
  final graphs = <int, SkelterGraph>{};
  final ends = <int, List<String>>{};
  for (final n in [3, 4]) {
    final e = json['$n'] as Map<String, dynamic>;
    graphs[n] = SkelterGraph(
      letters: n,
      everyday: (e['everyday'] as List).cast<String>(),
      all: words.where((w) => w.length == n),
    );
    ends[n] = (e['ends'] as List).cast<String>();
  }
  return SkelterData(graphs: graphs, ends: ends);
});

/// The slide in play as you see it.
class SkelterTable {
  const SkelterTable({
    required this.mode,
    required this.slide,
    required this.me,
    this.names = const {},
    this.recent = const [],
  });
  final SkelterMode mode;
  final Slide? slide;

  /// Your seat on the slide (a player id; a uid online).
  final String me;
  final Map<String, String> names;

  /// "TOP-BOTTOM" pairs used lately (so a new slide differs).
  final List<String> recent;

  bool get withMrW => mode == SkelterMode.mrW;
  String nameOf(String who) => names[who] ?? 'Someone';
}

/// The one slide shared by the players of this phone, saved once for the
/// phone (`fairPhoneSlide`), with the last 100 pairs used.
class PhoneSlide {
  const PhoneSlide({this.slide, this.recent = const []});
  final Slide? slide;
  final List<String> recent;

  Map<String, dynamic> toJson() => {if (slide != null) 'slide': slide!.toJson(), 'recent': recent};

  static PhoneSlide fromJson(Object? j) {
    if (j is! Map) return const PhoneSlide();
    return PhoneSlide(
      slide: j['slide'] is Map ? _readSlide(j['slide']) : null,
      recent: [for (final r in (j['recent'] as List? ?? const [])) r as String],
    );
  }
}

class FairPhoneSlideController extends StateNotifier<PhoneSlide> {
  FairPhoneSlideController() : super(const PhoneSlide()) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhoneSlide';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = PhoneSlide.fromJson(jsonDecode(raw));
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  Future<void> _save() async {
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode(state.toJson()));
  }

  /// Keeps the slide after a step.
  Future<void> step(Slide next) async {
    await _ready;
    state = PhoneSlide(slide: next, recent: state.recent);
    await _save();
  }

  /// Starts [fresh]. An open slide is kept unless this is "Next slide" after
  /// a finished one (several players on a phone may all press Next).
  Future<void> startNext(Slide fresh) async {
    await _ready;
    final open = state.slide;
    if (open != null && !open.done) return;
    state = PhoneSlide(slide: fresh, recent: rememberPair(state.recent, pairKey(fresh)));
    await _save();
  }
}

final fairPhoneSlideProvider =
    StateNotifierProvider<FairPhoneSlideController, PhoneSlide>((ref) => FairPhoneSlideController());

/// Whether you are in an online family of two or more (they share a slide on
/// the server). A family of one plays with Mr. W.
bool _onlineFamily(FamilyOnlineState online) =>
    online.stage == OnlineStage.member && online.family != null && online.family!.members.length >= 2;

/// Whether the players of one phone share a slide (2+ players, no online family).
bool _phoneFamily(PlayersState players, FamilyOnlineState online) =>
    players.isFamily && !(online.stage == OnlineStage.member && online.family != null);

/// The colour of everyone you may play with: their own.
final pinColorsProvider = Provider<Map<String, Color>>((ref) => {
      for (final p in ref.watch(playersProvider).players) p.id: p.color,
      for (final m in ref.watch(familyOnlineProvider).family?.members ?? const <OnlineMember>[])
        m.uid: Player(id: m.uid, name: m.name, colorIndex: m.colorIndex).color,
    });

final skelterTableProvider = Provider<SkelterTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    final slides = online.slides;
    return SkelterTable(
      mode: SkelterMode.online,
      slide: slides.isEmpty ? null : slides.last,
      me: online.account?.uid ?? '',
      names: {for (final m in online.family!.members) m.uid: m.name},
      recent: [for (final s in slides) pairKey(s)],
    );
  }
  if (_phoneFamily(players, online)) {
    final phone = ref.watch(fairPhoneSlideProvider);
    return SkelterTable(
      mode: SkelterMode.phone,
      slide: phone.slide,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name},
      recent: phone.recent,
    );
  }
  return SkelterTable(
    mode: SkelterMode.mrW,
    slide: fair.mrWSlide,
    me: players.currentId,
    names: {players.currentId: players.current.name, kMrWSeat: 'Mr. W'},
    recent: fair.mrWSlidePairs,
  );
});

/// Saves a step, or starts the next slide, in whichever place the slide lives.
abstract class SkelterActions {
  /// A new slide's id (online they count up: `s1`, `s2`...).
  String newId();

  /// Saves [next] (the slide with your new step). False: somebody else
  /// stepped first, so nothing changed.
  Future<bool> step(Slide next);
  Future<void> startNext(Slide fresh);
}

String _localSlideId() => 'k${DateTime.now().millisecondsSinceEpoch}';

class _MrWSkelterActions implements SkelterActions {
  _MrWSkelterActions(this._fair);
  final FairController _fair;

  @override
  String newId() => _localSlideId();

  @override
  Future<bool> step(Slide next) async {
    await _fair.saveMrWSlide(next);
    return true;
  }

  @override
  Future<void> startNext(Slide fresh) => _fair.startMrWSlide(fresh, force: true);
}

class _PhoneSkelterActions implements SkelterActions {
  _PhoneSkelterActions(this._phone);
  final FairPhoneSlideController _phone;

  @override
  String newId() => _localSlideId();

  @override
  Future<bool> step(Slide next) async {
    await _phone.step(next);
    return true;
  }

  @override
  Future<void> startNext(Slide fresh) => _phone.startNext(fresh);
}

class _OnlineSkelterActions implements SkelterActions {
  _OnlineSkelterActions(this._ref);
  final Ref _ref;

  @override
  String newId() {
    final there = [
      for (final s in _ref.read(familyOnlineProvider).slides)
        int.tryParse(s.id.startsWith('s') ? s.id.substring(1) : s.id) ?? 0,
    ];
    return 's${nextGameNumber(there, DateTime.now())}';
  }

  @override
  Future<bool> step(Slide next) =>
      _ref.read(familyOnlineProvider.notifier).addSlideStep(next.id, next.steps.last, next.steps.length - 1);

  @override
  Future<void> startNext(Slide fresh) => _ref.read(familyOnlineProvider.notifier).startSlide(fresh);
}

final skelterActionsProvider = Provider<SkelterActions>((ref) {
  final table = ref.watch(skelterTableProvider);
  if (table.mode == SkelterMode.online) return _OnlineSkelterActions(ref);
  if (table.mode == SkelterMode.phone) return _PhoneSkelterActions(ref.read(fairPhoneSlideProvider.notifier));
  return _MrWSkelterActions(ref.read(fairProvider.notifier));
});

/// Helter Skelter waiting: a slide to start, your turn on an open one, or a
/// finished one you haven't looked at.
final slideWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(skelterTableProvider);
  final fair = ref.watch(fairProvider);
  final s = table.slide;
  // (Nobody waits on a slide that hasn't been started.)
  if (s == null) return 0;
  if (s.done) return fair.slidesSeen.contains(s.id) ? 0 : 1;
  return s.canStep(table.me, DateTime.now()) ? 1 : 0;
});

/// Whether you can play the slide now: a new one, or your turn on this one.
final slideReadyProvider = Provider<bool>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(skelterTableProvider);
  final s = table.slide;
  return s == null || s.done || s.canStep(table.me, DateTime.now());
});

// --- Big Balloon (spec-29): where the balloon comes from ---

/// Who a balloon is shared with. Alone, you and Mr. W take turns.
enum BalloonMode { mrW, phone, online }

/// The everyday words a balloon deals from, and the dictionary a link is
/// checked against. Tests override [balloonDataProvider].
class BalloonData {
  BalloonData({required this.words, required this.isWord});
  final BalloonWords words;
  final bool Function(String word) isWord;
}

final balloonDataProvider = FutureProvider<BalloonData>((ref) async {
  final list = await loadWordList();
  final json = jsonDecode(await rootBundle.loadString('assets/words/balloon_words.json')) as Map<String, dynamic>;
  return BalloonData(
    words: BalloonWords([for (final v in json.values) ...(v as List).cast<String>()]),
    isWord: (w) => list.contains(w.toLowerCase()),
  );
});

/// The balloon in play as you see it.
class BalloonTable {
  const BalloonTable({
    required this.mode,
    required this.balloon,
    required this.me,
    this.names = const {},
    this.people = 1,
  });
  final BalloonMode mode;
  final Balloon? balloon;

  /// Your seat (a player id; a uid online).
  final String me;
  final Map<String, String> names;

  /// How many people share it (sets the goal when a week starts).
  final int people;

  bool get withMrW => mode == BalloonMode.mrW;
  String nameOf(String who) => who == kBalloonMrW ? 'Mr. W' : (names[who] ?? 'Someone');
}

/// What someone else just did to the balloon, for the fair card: the last link
/// when it is not yours and not the game's own first word. Null when there is
/// nothing to say (or the balloon has lifted off).
String? balloonFeedLine(BalloonTable table) {
  final b = table.balloon;
  if (b == null || b.done || b.links.isEmpty) return null;
  final last = b.links.last;
  if (last.by == kBalloonGame || last.by == table.me) return null;
  final n = last.bags;
  return '${table.nameOf(last.by)} added ${last.word}, +$n ${n == 1 ? 'sandbag' : 'sandbags'}.';
}

/// The one balloon shared by the players of this phone, saved once for the
/// phone (`fairPhoneBalloon`).
class PhoneBalloon {
  const PhoneBalloon({this.balloon});
  final Balloon? balloon;

  Map<String, dynamic> toJson() => {if (balloon != null) 'balloon': balloon!.toJson()};

  static PhoneBalloon fromJson(Object? j) {
    if (j is! Map) return const PhoneBalloon();
    return PhoneBalloon(balloon: j['balloon'] is Map ? _readBalloon(j['balloon']) : null);
  }
}

class FairPhoneBalloonController extends StateNotifier<PhoneBalloon> {
  FairPhoneBalloonController() : super(const PhoneBalloon()) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhoneBalloon';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = PhoneBalloon.fromJson(jsonDecode(raw));
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  Balloon? get balloon => state.balloon;

  /// Keeps [next] (after a link, a new week or a new balloon).
  Future<void> save(Balloon next) async {
    await _ready;
    state = PhoneBalloon(balloon: next);
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode(state.toJson()));
  }
}

final fairPhoneBalloonProvider =
    StateNotifierProvider<FairPhoneBalloonController, PhoneBalloon>((ref) => FairPhoneBalloonController());

final balloonTableProvider = Provider<BalloonTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    return BalloonTable(
      mode: BalloonMode.online,
      balloon: online.balloon,
      me: online.account?.uid ?? '',
      names: {for (final m in online.family!.members) m.uid: m.name},
      people: online.family!.members.length,
    );
  }
  if (_phoneFamily(players, online)) {
    final phone = ref.watch(fairPhoneBalloonProvider);
    return BalloonTable(
      mode: BalloonMode.phone,
      balloon: phone.balloon,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name},
      people: players.players.length,
    );
  }
  return BalloonTable(
    mode: BalloonMode.mrW,
    balloon: fair.mrWBalloon,
    me: players.currentId,
    names: {players.currentId: players.current.name},
  );
});

/// Saves a link, rolls the week, or starts the next balloon, in whichever
/// place the balloon lives.
abstract class BalloonActions {
  /// The balloon to show. Starts the first one, carries an unfinished one into
  /// a new week, and starts the next after a lift-off ([afterLiftOff] is true
  /// when this seat may start it now).
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  });

  /// Saves [next] (the balloon with your new link). False: somebody else added
  /// first, so nothing changed.
  Future<bool> add(Balloon next);
}

/// What [BalloonActions.refresh] does to [b] on [now]: null when nothing changes.
Balloon? refreshedBalloon(
  Balloon? b, {
  required DateTime now,
  required BalloonData data,
  required int people,
  required Random rng,
  required bool afterLiftOff,
  required int nextNumber,
  String idStart = 'b',
}) {
  final week = weekKeyOf(now);
  if (b == null) {
    return newBalloon(idStart: idStart, number: nextNumber, weekKey: week, people: people, rng: rng, words: data.words);
  }
  if (b.done) {
    if (afterLiftOff || b.weekKey != week) {
      return newBalloon(idStart: idStart, number: nextNumber, weekKey: week, people: people, rng: rng, words: data.words, prev: b);
    }
    return null;
  }
  return b.weekKey == week ? null : rollWeek(b, week, people: people);
}

class _MrWBalloonActions implements BalloonActions {
  _MrWBalloonActions(this._fair);
  final FairController _fair;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    await _fair.ready;
    final b = _fair.mrWBalloon;
    final next = refreshedBalloon(b,
        now: now, data: data, people: people, rng: rng, afterLiftOff: afterLiftOff, idStart: 'w', nextNumber: (b?.number ?? 0) + 1);
    if (next != null) await _fair.saveMrWBalloon(next);
  }

  @override
  Future<bool> add(Balloon next) async {
    await _fair.saveMrWBalloon(next);
    return true;
  }
}

class _PhoneBalloonActions implements BalloonActions {
  _PhoneBalloonActions(this._phone);
  final FairPhoneBalloonController _phone;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    await _phone.ready;
    final b = _phone.balloon;
    // A phone family waits for Monday after a lift-off, so everyone sees it go.
    final next = refreshedBalloon(b,
        now: now, data: data, people: people, rng: rng, afterLiftOff: false, idStart: 'p', nextNumber: (b?.number ?? 0) + 1);
    if (next != null) await _phone.save(next);
  }

  @override
  Future<bool> add(Balloon next) async {
    await _phone.save(next);
    return true;
  }
}

class _OnlineBalloonActions implements BalloonActions {
  _OnlineBalloonActions(this._ref);
  final Ref _ref;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    // Worked out from the server's balloon, so two phones never start two.
    await _ref.read(familyOnlineProvider.notifier).changeBalloon((current) => refreshedBalloon(current,
        now: now,
        data: data,
        people: people,
        rng: rng,
        afterLiftOff: false,
        nextNumber: (current?.number ?? 0) + 1));
  }

  @override
  Future<bool> add(Balloon next) => _ref.read(familyOnlineProvider.notifier).changeBalloon((current) {
        if (current == null || current.id != next.id || current.links.length != next.links.length - 1) return null;
        return next;
      });
}

final balloonActionsProvider = Provider<BalloonActions>((ref) {
  final table = ref.watch(balloonTableProvider);
  if (table.mode == BalloonMode.online) return _OnlineBalloonActions(ref);
  if (table.mode == BalloonMode.phone) return _PhoneBalloonActions(ref.read(fairPhoneBalloonProvider.notifier));
  return _MrWBalloonActions(ref.read(fairProvider.notifier));
});

/// The lift-off this seat has not seen yet: the balloon itself when it is done,
/// else the one before it. Null when there is none (or you added no link to it).
Balloon? unseenLiftOff(Balloon? b, String me, List<String> seen) {
  if (b == null) return null;
  for (final c in [b, b.prev]) {
    if (c != null && c.done && !seen.contains(c.id) && c.people.contains(me)) return c;
  }
  return null;
}

/// Big Balloon waiting: you can add today's link, or a lift-off is waiting.
/// With no balloon yet, one is waiting to be started.
final balloonWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(balloonTableProvider);
  final fair = ref.watch(fairProvider);
  final b = table.balloon;
  if (b == null) return 1;
  var n = unseenLiftOff(b, table.me, fair.balloonSeen) == null ? 0 : 1;
  if (!b.done && !addedToday(b, table.me, utcDayKey(DateTime.now()))) n++;
  return n > 0 ? 1 : 0;
});

/// Bottle Words' answers and every word a guess may be (4 and 5 letters),
/// loaded once off the main thread. Tests override it.
final bottleWordsProvider = FutureProvider<BottleWords>((ref) async {
  final text = await rootBundle.loadString(kWordListAsset);
  final guesses = await compute(_bottleGuessWords, text);
  final json = jsonDecode(await rootBundle.loadString('assets/words/bottle_words.json')) as Map<String, dynamic>;
  return BottleWords(
    answers: {
      for (final e in json.entries)
        int.parse(e.key): [for (final w in e.value as List) BottleEntry(w['word'] as String, w['meaning'] as String)],
    },
    guesses: guesses,
  );
});

List<String> _bottleGuessWords(String text) => [
      for (final w in const LineSplitter().convert(text))
        if (w.trim().length == 4 || w.trim().length == 5) w.trim(),
    ];

/// The line under the Family page's "Play a game together".
String playTogetherLine(List<FairWaiting> waiting) {
  if (waiting.isEmpty) return 'Tug of Words and Helter Skelter';
  if (waiting.length > 1) return '${waiting.length} games are waiting for you';
  final one = waiting.single;
  return one.finished || one.partner == null
      ? '1 game is waiting for you'
      : '${one.partner} has played, your turn';
}

/// The bridge rules with the whole dictionary, loaded once (off the main
/// thread). Tests override it.
final bridgeRulesProvider = FutureProvider<BridgeRules>((ref) async {
  final text = await rootBundle.loadString(kWordListAsset);
  final words = await compute(_lengthWords, text);
  final bundled = [
    for (final e in jsonDecode(await rootBundle.loadString('assets/words/bridge_words.json')) as List)
      BridgeWord(e['word'] as String, e['meaning'] as String),
  ];
  return BridgeRules(BridgeWords(words), bundled: bundled, hidden: await loadNotForKids());
});

List<String> _lengthWords(String text) => [
      for (final w in const LineSplitter().convert(text))
        if (w.length >= 4 && w.length <= 7) w,
    ];

/// Tug of Words rules with every word a hand could spell, indexed once (off
/// the main thread). Tests override it.
final tugRulesProvider = FutureProvider<TugRules>((ref) async {
  final text = await rootBundle.loadString(kWordListAsset);
  final words = await compute(_tugWords, text);
  final everyday = <String>{
    for (final e in jsonDecode(await rootBundle.loadString('assets/words/bridge_words.json')) as List)
      e['word'] as String,
    for (final list in kEasyWords.values)
      for (final e in list) e.word,
  };
  return TugRules(words,
      everyday: everyday, meanings: await loadLocalMeanings(), hidden: await loadNotForKids());
});

TugWords _tugWords(String text) => TugWords(const LineSplitter().convert(text));

// --- Picture Post (spec-30): where the posts come from ---

/// Who a post is shared with. Alone, you and Mr. W post to each other.
enum PostMode { mrW, phone, online }

/// The clue words and pictures, loaded once. Tests override it.
final postDataProvider = FutureProvider<PostData>((ref) async => PostData.fromJson(
      await rootBundle.loadString('assets/fair/post_words.json'),
      await rootBundle.loadString('assets/fair/pictures.json'),
    ));

/// The dictionary a guess is checked against. Tests override it.
final postIsWordProvider = FutureProvider<bool Function(String)>((ref) async {
  final list = await loadWordList();
  return (w) => list.contains(w.toLowerCase());
});

/// The posts you are part of, as you see them.
class PostTable {
  const PostTable({required this.mode, required this.me, this.names = const {}, this.posts = const []});
  final PostMode mode;

  /// Your seat (a player id; a uid online).
  final String me;
  final Map<String, String> names;
  final List<Post> posts;

  bool get withMrW => mode == PostMode.mrW;
  String nameOf(String who) => who == kPostMrW ? 'Mr. W' : (names[who] ?? 'Someone');

  /// Everyone you can post to (Mr. W when you are alone).
  List<String> get partners =>
      [for (final id in names.keys) if (id != me && id != kPostMrW) id, kPostMrW];

  Post? byId(String id) {
    for (final p in posts) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// A post [partner] sent you that you have yet to spell.
  Post? incoming(String partner) {
    for (final p in posts) {
      if (p.from == partner && p.to == me && p.isSent && !p.done) return p;
    }
    return null;
  }

  /// Your post to [partner] that you have started and not yet sent.
  Post? draft(String partner) {
    for (final p in posts) {
      if (p.from == me && p.to == partner && !p.isSent && !p.done) return p;
    }
    return null;
  }

  /// Your post to [partner] that they are yet to spell.
  Post? outgoing(String partner) {
    for (final p in posts) {
      if (p.from == me && p.to == partner && p.isSent && !p.done) return p;
    }
    return null;
  }

  /// A finished post with [partner] whose result you haven't collected.
  Post? result(String partner, Set<String> claimed) {
    for (final p in posts) {
      if (p.done && !claimed.contains(postClaimKey(p.id)) && ((p.from == me && p.to == partner) || (p.to == me && p.from == partner))) {
        return p;
      }
    }
    return null;
  }
}

final postTableProvider = Provider<PostTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    final uid = online.account?.uid ?? '';
    return PostTable(
      mode: PostMode.online,
      me: uid,
      names: {for (final m in online.family!.members) m.uid: m.name, kPostMrW: 'Mr. W'},
      posts: [
        for (final p in online.posts) p.post,
        ...ref.watch(onlinePostDraftsProvider),
        ...fair.mrWPosts,
      ],
    );
  }
  if (_phoneFamily(players, online)) {
    return PostTable(
      mode: PostMode.phone,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name, kPostMrW: 'Mr. W'},
      posts: [for (final x in ref.watch(fairPhonePostProvider)) x.post, ...fair.mrWPosts],
    );
  }
  return PostTable(
    mode: PostMode.mrW,
    me: players.currentId,
    names: {players.currentId: players.current.name, kPostMrW: 'Mr. W'},
    posts: fair.mrWPosts,
  );
});

/// Posts an online player has started and not yet sent. They live only here:
/// a post goes to the server when it is sent.
final onlinePostDraftsProvider = StateProvider<List<Post>>((ref) => const []);

/// A post between two players of this phone. [paid] lists who has collected
/// the finish; once both have, it goes.
class PhonePost {
  const PhonePost({required this.post, this.paid = const []});
  final Post post;
  final List<String> paid;

  Map<String, Object> toJson() => {'post': post.toJson(), 'paid': paid};

  static PhonePost? tryParse(Object? j) {
    try {
      final m = Map<String, dynamic>.from(j as Map);
      return PhonePost(
        post: Post.fromJson(Map<String, dynamic>.from(m['post'] as Map)),
        paid: [for (final p in (m['paid'] as List? ?? const [])) p as String],
      );
    } catch (_) {
      return null;
    }
  }
}

/// Posts between players of this phone, saved once for the phone under its own
/// key (`fairPhonePosts`), so whoever holds it sees their own.
class FairPhonePostController extends StateNotifier<List<PhonePost>> {
  FairPhonePostController() : super(const []) {
    _ready = _load();
  }

  static const prefsKey = 'fairPhonePosts';
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = [
        for (final x in jsonDecode(raw) as List)
          if (PhonePost.tryParse(x) case final p?) p,
      ];
    } catch (_) {
      // Unreadable: start empty, as if new.
    }
  }

  Future<void> _save() async {
    await (await SharedPreferences.getInstance()).setString(prefsKey, jsonEncode([for (final x in state) x.toJson()]));
  }

  /// Keeps [post] (new, or after a step).
  Future<void> save(Post post) async {
    await _ready;
    final old = state.where((x) => x.post.id == post.id).firstOrNull;
    state = [
      for (final x in state)
        if (x.post.id != post.id) x,
      PhonePost(post: post, paid: old?.paid ?? const []),
    ];
    await _save();
  }

  /// [playerId] has collected finished post [id]; it goes once both have.
  Future<void> markPaid(String id, String playerId) async {
    await _ready;
    state = [
      for (final x in state)
        if (x.post.id != id)
          x
        else if (x.paid.contains(playerId))
          x
        else if (x.paid.length + 1 < 2)
          PhonePost(post: x.post, paid: [...x.paid, playerId]),
    ];
    await _save();
  }
}

final fairPhonePostProvider =
    StateNotifierProvider<FairPhonePostController, List<PhonePost>>((ref) => FairPhonePostController());

/// Saves a post, and pays for a finished one, in whichever place posts live.
abstract class PostActions {
  /// A new post's id.
  String newId(String from, String to);

  /// Saves [post] (new, or after a step).
  Future<void> save(Post post);

  /// Pays finished [post] to you once; returns the coins.
  Future<int> collect(Post post, {required DateTime now});

  /// [who]'s word level (what their word and letters are made for).
  Future<WordLevel> levelOf(String who);
}

String _localPostId(String from, String to) => 'q${DateTime.now().millisecondsSinceEpoch}_${from.hashCode.abs() % 997}';

class _MrWPostActions implements PostActions {
  _MrWPostActions(this._fair, this._me, this._level);
  final FairController _fair;
  final String _me;
  final WordLevel _level;

  @override
  String newId(String from, String to) => _localPostId(from, to);

  @override
  Future<void> save(Post post) => _fair.saveMrWPost(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) =>
      _fair.claimPost(post.id, withMrW: true, stars: post.stars, pair: postPairId(_me, kPostMrW), now: now);

  @override
  Future<WordLevel> levelOf(String who) async => _level;
}

class _PhonePostActions implements PostActions {
  _PhonePostActions(this._ref, this._phone, this._fair, this._me);
  final Ref _ref;
  final FairPhonePostController _phone;
  final FairController _fair;
  final String _me;

  @override
  String newId(String from, String to) => _localPostId(from, to);

  @override
  Future<void> save(Post post) => _phone.save(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) async {
    final partner = post.from == _me ? post.to : post.from;
    final coins = await _fair.claimPost(post.id,
        withMrW: false, stars: post.stars, pair: postPairId(_me, partner), now: now);
    await _phone.markPaid(post.id, _me);
    return coins;
  }

  @override
  Future<WordLevel> levelOf(String who) async {
    final player = _ref.read(playersProvider).byId(who);
    return (player == null ? null : await savedWordLevelOf(player)) ?? WordLevel.wordsmith;
  }
}

class _OnlinePostActions implements PostActions {
  _OnlinePostActions(this._ref, this._fair, this._me);
  final Ref _ref;
  final FairController _fair;
  final String _me;

  @override
  String newId(String from, String to) {
    final online = _ref.read(familyOnlineProvider);
    final there = [
      for (final p in [...online.posts.map((x) => x.post), ..._ref.read(onlinePostDraftsProvider)])
        if ((p.from == from && p.to == to) || (p.from == to && p.to == from)) onlinePostNumber(p.id),
    ];
    return onlinePostId(from, to, nextGameNumber(there, DateTime.now()));
  }

  void _setDraft(Post post, {required bool keep}) {
    final drafts = _ref.read(onlinePostDraftsProvider);
    _ref.read(onlinePostDraftsProvider.notifier).state = [
      for (final d in drafts)
        if (d.id != post.id) d,
      if (keep) post,
    ];
  }

  @override
  Future<void> save(Post post) async {
    final controller = _ref.read(familyOnlineProvider.notifier);
    if (!post.isSent) {
      _setDraft(post, keep: true);
      return;
    }
    final there = controller.post(post.id);
    if (there == null) {
      final sent = await controller.sendPost(post);
      // Couldn't reach the family: the choice stays to send again.
      _setDraft(sent == null ? post.copyWith(sent: const []) : post, keep: sent == null);
    } else {
      await controller.stepPost(there.post, post);
    }
  }

  @override
  Future<int> collect(Post post, {required DateTime now}) {
    final partner = post.from == _me ? post.to : post.from;
    return _fair.claimPost(post.id, withMrW: false, stars: post.stars, pair: postPairId(_me, partner), now: now);
  }

  @override
  Future<WordLevel> levelOf(String who) async =>
      _ref.read(familyOnlineProvider).family?.member(who)?.level ?? WordLevel.wordsmith;
}

/// Posts with Mr. W live in your own save; the rest go where the family's do.
class _RoutedPostActions implements PostActions {
  _RoutedPostActions(this._mrW, this._other);
  final PostActions _mrW;
  final PostActions _other;

  bool _withMrW(Post p) => p.from == kPostMrW || p.to == kPostMrW;

  @override
  String newId(String from, String to) =>
      (from == kPostMrW || to == kPostMrW ? _mrW : _other).newId(from, to);

  @override
  Future<void> save(Post post) => (_withMrW(post) ? _mrW : _other).save(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) => (_withMrW(post) ? _mrW : _other).collect(post, now: now);

  @override
  Future<WordLevel> levelOf(String who) => (who == kPostMrW ? _mrW : _other).levelOf(who);
}

final postActionsProvider = Provider<PostActions>((ref) {
  final table = ref.watch(postTableProvider);
  final fair = ref.read(fairProvider.notifier);
  final mrW = _MrWPostActions(fair, table.me, ref.read(settingsProvider).wordLevel);
  if (table.mode == PostMode.online) {
    return _RoutedPostActions(mrW, _OnlinePostActions(ref, fair, table.me));
  }
  if (table.mode == PostMode.phone) {
    return _RoutedPostActions(mrW, _PhonePostActions(ref, ref.read(fairPhonePostProvider.notifier), fair, table.me));
  }
  return mrW;
});

/// Picture Post waiting: a post to spell, or a finished one to collect.
final postWaitingProvider = Provider<int>((ref) {
  final table = ref.watch(postTableProvider);
  final claimed = ref.watch(fairProvider).claimed.toSet();
  var n = 0;
  for (final p in table.posts) {
    if (p.done) {
      if (!claimed.contains(postClaimKey(p.id)) && (p.from == table.me || p.to == table.me)) n++;
    } else if (p.isSent && p.to == table.me) {
      n++;
    }
  }
  return n;
});

/// Alone, Mr. W spells what you sent him and has a post for you. Called when
/// the fair opens.
Future<void> ensureMrWPosts(WidgetRef ref) async {
  final fairNotifier = ref.read(fairProvider.notifier);
  await fairNotifier.ready;
  await ref.read(settingsProvider.notifier).ready;
  final table = ref.read(postTableProvider);
  final data = await ref.read(postDataProvider.future);
  final rng = Random();
  for (final p in ref.read(fairProvider).mrWPosts) {
    if (p.to == kPostMrW && p.isSent && !p.done) {
      // The dictionary is only needed when Mr. W has something to spell.
      final isWord = await ref.read(postIsWordProvider.future);
      await fairNotifier.saveMrWPost(mrWSpell(data, p, isWord, rng));
    }
  }
  if (FairGame.post.isOpen && table.withMrW && !ref.read(fairProvider).mrWPosts.any((p) => p.from == kPostMrW)) {
    final level = ref.read(settingsProvider).wordLevel;
    final draft = newRound(data,
        id: _localPostId(kPostMrW, table.me), from: kPostMrW, to: table.me, spellerLevel: level, rng: rng);
    await fairNotifier.saveMrWPost(mrWSend(data, draft, rng));
  }
}
