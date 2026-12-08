import 'package:flutter/material.dart';

// Mr. W's Shop: what coins buy. Everything here is gentle: nothing runs out
// before you can ever get it back, and nothing is needed to play.

/// What kind of thing an item is.
enum ShopKind {
  /// Used up: you hold a few (a streak freeze).
  stock,

  /// Bought once, then yours: a tile colour.
  unlock,
}

class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.blurb,
    required this.cost,
    required this.kind,
    this.color,
    this.maxHeld = 1,
    this.grant = 1,
    this.icon,
  });

  final String id;
  final String name;
  final String blurb;
  final int cost;
  final ShopKind kind;

  /// Tile face colour for a tile-colour unlock.
  final Color? color;

  /// For stock: the most you can hold at once.
  final int maxHeld;

  /// For stock: how many you get for one purchase.
  final int grant;

  /// For stock: the picture beside it.
  final IconData? icon;
}

/// The streak freeze's id.
const String kStreakFreeze = 'streak_freeze';

/// The Swap pack's id.
const String kSwapPack = 'swap_pack';

/// The classic cream tile (free, always owned).
const String kClassicTile = 'tile_classic';

const List<ShopItem> kShopItems = [
  ShopItem(
    id: kStreakFreeze,
    name: 'Streak freeze',
    blurb: 'Miss one Daily and keep your streak. It melts by itself the next time you finish a Daily.',
    cost: 40,
    kind: ShopKind.stock,
    maxHeld: 2,
    icon: Icons.ac_unit,
  ),
  ShopItem(
    id: kSwapPack,
    name: 'Swap pack',
    blurb: 'Five Swaps for your village rack. They are used after your free Swap and before any coins.',
    cost: 20,
    kind: ShopKind.stock,
    maxHeld: 10,
    grant: 5,
    icon: Icons.swap_horiz,
  ),
  ShopItem(
    id: 'tile_mint',
    name: 'Mint tiles',
    blurb: 'Fresh green letter tiles, in every game.',
    cost: 60,
    kind: ShopKind.unlock,
    color: Color(0xFFCDEFD6),
  ),
  ShopItem(
    id: 'tile_sky',
    name: 'Sky tiles',
    blurb: 'Soft blue letter tiles.',
    cost: 60,
    kind: ShopKind.unlock,
    color: Color(0xFFCDE6F7),
  ),
  ShopItem(
    id: 'tile_rose',
    name: 'Rose tiles',
    blurb: 'Warm pink letter tiles.',
    cost: 60,
    kind: ShopKind.unlock,
    color: Color(0xFFF6D3D8),
  ),
  ShopItem(
    id: 'tile_lilac',
    name: 'Lilac tiles',
    blurb: 'Gentle purple letter tiles.',
    cost: 90,
    kind: ShopKind.unlock,
    color: Color(0xFFE3D8F6),
  ),
];

ShopItem? shopItemById(String id) {
  for (final i in kShopItems) {
    if (i.id == id) return i;
  }
  return null;
}
