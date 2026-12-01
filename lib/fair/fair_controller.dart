import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_easy_words.dart';
import '../dictionary/local_meanings.dart';
import '../dictionary/word_list.dart' show kWordListAsset;
import '../online/family_online_controller.dart';
import '../players/players.dart';
import 'tug_of_words.dart';
import 'word_bridge.dart';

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
  });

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
          List<TugGame>? mrWTugs}) =>
      FairData(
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
      };

  factory FairData.fromJson(Map<String, dynamic> j) => FairData(
        mrW: [for (final b in (j['mrW'] as List? ?? const [])) FairBridge.fromJson(b as Map<String, dynamic>)],
        claimed: [for (final c in (j['claimed'] as List? ?? const [])) c as String],
        coinsDay: j['coinsDay'] as String? ?? '',
        coinsCount: j['coinsCount'] as int? ?? 0,
        bridgesBuilt: j['bridgesBuilt'] as int? ?? 0,
        // A match saved by the turn-based version can't be read: it is left
        // out, and everything else in the fair's save stays.
        mrWTugs: [
          for (final g in (j['mrWTugs'] as List? ?? const []))
            if (_readTug(g) case final t?) t,
        ],
      );
}

TugGame? _readTug(Object? json) {
  try {
    return TugGame.fromJson(json as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

String utcDayKey(DateTime now) {
  final d = now.toUtc();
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

/// How a finished tug is remembered as paid. Online tugs and bridges are
/// named the same way, so a tug says it is one.
String tugClaimKey(String id) => 'tug:$id';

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

/// The Games badge's red number.
final fairWaitingProvider = Provider<int>((ref) => ref.watch(fairWaitingGamesProvider).length);

/// The line under the Family page's "Play a game together".
String playTogetherLine(List<FairWaiting> waiting) {
  if (waiting.isEmpty) return 'Word Bridge and Tug of Words';
  if (waiting.length > 1) return '${waiting.length} games are waiting for you';
  final one = waiting.single;
  return one.finished || one.partner == null
      ? '1 game is waiting for you'
      : '${one.partner} has played, your turn to race';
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
  return BridgeRules(BridgeWords(words), bundled: bundled);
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
  return TugRules(words, everyday: everyday, meanings: await loadLocalMeanings());
});

TugWords _tugWords(String text) => TugWords(const LineSplitter().convert(text));
