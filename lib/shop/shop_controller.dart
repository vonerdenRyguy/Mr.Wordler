import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/letter_tile.dart';
import '../letterra/close_up.dart' show myTileTint;
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import 'shop_items.dart';

/// What this player owns from Mr. W's Shop (saved per player).
class ShopData {
  const ShopData({this.held = const {}, this.owned = const {}, this.tile = kClassicTile});

  /// Stock held, by item id (streak freezes).
  final Map<String, int> held;

  /// Unlocks bought, by item id.
  final Set<String> owned;

  /// The tile colour in use (an item id, or [kClassicTile]).
  final String tile;

  int heldOf(String id) => held[id] ?? 0;

  ShopData copyWith({Map<String, int>? held, Set<String>? owned, String? tile}) =>
      ShopData(held: held ?? this.held, owned: owned ?? this.owned, tile: tile ?? this.tile);

  Map<String, dynamic> toJson() => {'held': held, 'owned': owned.toList(), 'tile': tile};

  factory ShopData.fromJson(Map<String, dynamic> j) => ShopData(
        held: {for (final e in (j['held'] as Map? ?? {}).entries) e.key as String: e.value as int},
        owned: {for (final s in (j['owned'] as List? ?? const [])) s as String},
        tile: j['tile'] as String? ?? kClassicTile,
      );
}

/// Why a purchase did not happen.
enum ShopRefusal { cantAfford, alreadyOwned, holdingMax, unknown }

class ShopController extends StateNotifier<ShopData> {
  ShopController() : super(const ShopData()) {
    _ready = _load();
  }

  final String _key = PlayerKeys.of('shopData');
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null && mounted) {
      try {
        state = ShopData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    _applyTile();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(state.toJson()));
  }

  /// Gives the tiles the colour in use (or the classic cream).
  void _applyTile() => LetterTile.faceTint = myTileTint = tileColorFor(state.tile);

  static Color? tileColorFor(String id) => id == kClassicTile ? null : shopItemById(id)?.color;

  /// Tries to buy [item], paying from [portfolio]. Null when it worked, else why not.
  ShopRefusal? buy(ShopItem item, PortfolioController portfolio) {
    if (item.kind == ShopKind.unlock && state.owned.contains(item.id)) return ShopRefusal.alreadyOwned;
    if (item.kind == ShopKind.stock && state.heldOf(item.id) + item.grant > item.maxHeld) return ShopRefusal.holdingMax;
    if (!portfolio.spendCurrency(item.cost)) return ShopRefusal.cantAfford;
    if (item.kind == ShopKind.unlock) {
      state = state.copyWith(owned: {...state.owned, item.id}, tile: item.id);
    } else {
      state = state.copyWith(held: {...state.held, item.id: state.heldOf(item.id) + item.grant});
    }
    _applyTile();
    _save();
    return null;
  }

  /// Wears an owned tile colour (or the classic one).
  void equipTile(String id) {
    if (id != kClassicTile && !state.owned.contains(id)) return;
    state = state.copyWith(tile: id);
    _applyTile();
    _save();
  }

  /// Uses one of a held item; false when there is none.
  bool useHeld(String id) {
    if (state.heldOf(id) <= 0) return false;
    state = state.copyWith(held: {...state.held, id: state.heldOf(id) - 1});
    _save();
    return true;
  }

  /// Uses one streak freeze; false when there is none.
  bool useStreakFreeze() => useHeld(kStreakFreeze);

  /// Uses one bought Swap; false when there is none.
  bool useSwap() => useHeld(kSwapPack);
}

/// The Shop tile colour [player] uses on this phone (null: the classic
/// tiles), for showing their village to the others.
Future<String?> tileOf(Player player) async {
  final raw = (await SharedPreferences.getInstance()).getString('${player.prefix}shopData');
  if (raw == null) return null;
  try {
    final tile = ShopData.fromJson(jsonDecode(raw) as Map<String, dynamic>).tile;
    return tile == kClassicTile ? null : tile;
  } catch (_) {
    return null;
  }
}

final shopProvider = StateNotifierProvider<ShopController, ShopData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return ShopController();
});
