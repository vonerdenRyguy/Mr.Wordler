import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../players/players.dart';
import 'word_bridge.dart';

// The Letter Fair's own save (spec-21), per player: bridges with Mr. W, which
// finished bridges have paid, today's coin count and the footbridges built.
// Missing keys read as empty; no other save changes.

/// Coins for a finished bridge: with a person, with Mr. W.
const int kBridgeCoins = 10;
const int kBridgeCoinsMrW = 5;

/// Finished bridges that pay each UTC day.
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
  });

  final List<FairBridge> mrW;

  /// Finished bridges already paid (last 60).
  final List<String> claimed;
  final String coinsDay;
  final int coinsCount;

  /// Footbridges on the planet (finished with a person; at most 3 shown).
  final int bridgesBuilt;

  FairData copyWith({List<FairBridge>? mrW, List<String>? claimed, String? coinsDay, int? coinsCount, int? bridgesBuilt}) =>
      FairData(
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
      };

  factory FairData.fromJson(Map<String, dynamic> j) => FairData(
        mrW: [for (final b in (j['mrW'] as List? ?? const [])) FairBridge.fromJson(b as Map<String, dynamic>)],
        claimed: [for (final c in (j['claimed'] as List? ?? const [])) c as String],
        coinsDay: j['coinsDay'] as String? ?? '',
        coinsCount: j['coinsCount'] as int? ?? 0,
        bridgesBuilt: j['bridgesBuilt'] as int? ?? 0,
      );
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

  /// Pays for finished bridge [id] once: the coins (0 once today's three are
  /// paid, or if it was paid before). With a person it also adds a footbridge.
  Future<int> claim(String id, {required bool withMrW, required DateTime now}) async {
    await _ready;
    if (state.claimed.contains(id)) return 0;
    final day = utcDayKey(now);
    final count = state.coinsDay == day ? state.coinsCount : 0;
    final coins = count >= kPaidBridgesPerDay ? 0 : (withMrW ? kBridgeCoinsMrW : kBridgeCoins);
    final claimed = [...state.claimed, id];
    state = state.copyWith(
      claimed: claimed.length > 60 ? claimed.sublist(claimed.length - 60) : claimed,
      coinsDay: day,
      coinsCount: count + 1,
      bridgesBuilt: withMrW ? state.bridgesBuilt : state.bridgesBuilt + 1,
      mrW: [for (final b in state.mrW) if (b.id != id) b],
    );
    await _save();
    return coins;
  }
}

final fairProvider = StateNotifierProvider<FairController, FairData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return FairController();
});

/// Bridges waiting for you to play (the Games badge's red number).
final fairWaitingProvider = Provider<int>((ref) {
  final fair = ref.watch(fairProvider);
  return fair.mrW.where((b) => !b.game.done && b.game.turn == 0 && b.game.planks.isNotEmpty).length;
});

/// The bridge rules with the whole dictionary, loaded once (off the main
/// thread). Tests override it.
final bridgeRulesProvider = FutureProvider<BridgeRules>((ref) async {
  final text = await rootBundle.loadString('lib_assests/words.txt');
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
