import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../letterra/close_up.dart' show myTileTint;
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../util/saved_state.dart';
import 'shop_items.dart';

/// What this player owns from Mr. W's Shop (saved per player).
class ShopData {
  const ShopData({this.held = const {}, this.owned = const {}, this.tile = kClassicTile});

  /// Stock and decorations bought, by item id (streak freezes, benches).
  final Map<String, int> held;

  /// Unlocks bought, by item id.
  final Set<String> owned;

  /// The tile colour in use (an item id, or [kClassicTile]).
  final String tile;

  int heldOf(String id) => held[id] ?? 0;

  /// The clothes, hats or glasses bought, by their part's name.
  Set<String> worn(WearSpot spot) => {
        for (final i in kShopItems)
          if (i.spot == spot && owned.contains(i.id)) i.part,
      };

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

class ShopController extends SavedController<ShopData> {
  ShopController() : super(const ShopData(), saveKey: PlayerKeys.of('shopData'));

  @override
  ShopData fromSaved(Object? json) => ShopData.fromJson(json as Map<String, dynamic>);

  @override
  Object toSaved(ShopData state) => state.toJson();

  @override
  void onReady() => _applyTile();

  /// Gives the tiles the colour in use (or the classic cream).
  void _applyTile() => LetterTile.faceTint = myTileTint = tileColorFor(state.tile);

  static Color? tileColorFor(String id) => id == kClassicTile ? null : shopItemById(id)?.color;

  /// Tries to buy [item], paying from [portfolio]. Null when it worked, else why not.
  ShopRefusal? buy(ShopItem item, PortfolioController portfolio) {
    final once = item.kind == ShopKind.unlock || item.kind == ShopKind.wear;
    if (once && state.owned.contains(item.id)) return ShopRefusal.alreadyOwned;
    if (!once && state.heldOf(item.id) + item.grant > item.maxHeld) return ShopRefusal.holdingMax;
    if (!portfolio.spendCurrency(item.cost)) return ShopRefusal.cantAfford;
    if (once) {
      change(state.copyWith(owned: {...state.owned, item.id}, tile: item.kind == ShopKind.unlock ? item.id : null));
    } else {
      change(state.copyWith(held: {...state.held, item.id: state.heldOf(item.id) + item.grant}));
    }
    _applyTile();
    return null;
  }

  /// Wears an owned tile colour (or the classic one).
  void equipTile(String id) {
    if (id != kClassicTile && !state.owned.contains(id)) return;
    change(state.copyWith(tile: id));
    _applyTile();
  }

  /// Uses one of a held item; false when there is none.
  bool useHeld(String id) {
    if (state.heldOf(id) <= 0) return false;
    change(state.copyWith(held: {...state.held, id: state.heldOf(id) - 1}));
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
  final shop = await readSaved('${player.prefix}shopData', (json) => ShopData.fromJson(json as Map<String, dynamic>));
  return shop == null || shop.tile == kClassicTile ? null : shop.tile;
}

final shopProvider = StateNotifierProvider<ShopController, ShopData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return ShopController();
});
