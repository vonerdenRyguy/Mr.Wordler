import 'package:flutter/material.dart';

import '../village/decorations.dart';

// Mr. W's Shop: what coins buy. Everything here is gentle: nothing runs out
// before you can ever get it back, and nothing is needed to play. Prices go
// from a treat every day or two up to one dream to save for.

/// What kind of thing an item is.
enum ShopKind {
  /// Used up: you hold a few (a streak freeze).
  stock,

  /// Bought once, then yours: a tile colour.
  unlock,

  /// Bought once, then yours to wear: clothes, a hat, glasses.
  wear,

  /// Something for the grass of your village: as many as you like.
  decor,
}

/// What a [ShopKind.wear] item dresses.
enum WearSpot { clothes, hat, glasses }

class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    this.blurb = '',
    required this.cost,
    required this.kind,
    this.color,
    this.maxHeld = 1,
    this.grant = 1,
    this.icon,
    this.spot,
    this.part = '',
    this.tint,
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

  /// For clothes and decorations: what it is on you, and its name there
  /// (kShopHats and the others in person_look.dart, or kDecorKinds).
  final WearSpot? spot;
  final String part;

  /// For clothes and hats: the colour it is shown and first worn in (a place in
  /// kClothShades): a penguin is grey, a frog is green. Any other can be picked
  /// afterwards in the character maker.
  final int? tint;
}

/// The streak freeze's id.
const String kStreakFreeze = 'streak_freeze';

/// The Swap pack's id. No longer sold; bought ones are still used.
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
  ShopItem(
    id: 'tile_peach',
    name: 'Peach tiles',
    blurb: 'Soft orange letter tiles.',
    cost: 60,
    kind: ShopKind.unlock,
    color: Color(0xFFFFD8B5),
  ),
  ShopItem(
    id: 'tile_gold',
    name: 'Golden tiles',
    blurb: 'Letter tiles as gold as the Lantern.',
    cost: 500,
    kind: ShopKind.unlock,
    color: Color(0xFFFFD85E),
  ),
  ShopItem(id: 'clothes_pajamas', name: 'Pajamas', cost: 80, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'pajamas', tint: 5),
  ShopItem(id: 'clothes_bee', name: 'Bee costume', cost: 150, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'bee', tint: 2),
  ShopItem(id: 'clothes_ballet', name: 'Ballet dress', cost: 200, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'ballet', tint: 7),
  ShopItem(id: 'clothes_penguin', name: 'Penguin suit', cost: 250, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'penguin', tint: 8),
  ShopItem(id: 'clothes_dino', name: 'Dinosaur suit', cost: 300, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'dino', tint: 3),
  ShopItem(id: 'clothes_hero', name: 'Superhero', cost: 350, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'hero', tint: 0),
  ShopItem(id: 'clothes_knight', name: "Knight's armor", cost: 350, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'knight', tint: 0),
  ShopItem(id: 'clothes_wizard', name: 'Wizard robe', cost: 600, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'wizard', tint: 6),
  ShopItem(id: 'clothes_space', name: 'Space suit', cost: 1000, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'space', tint: 1),
  ShopItem(id: 'clothes_royal', name: 'Royal robe', cost: 1500, kind: ShopKind.wear, spot: WearSpot.clothes, part: 'royal', tint: 0),
  ShopItem(id: 'hat_cat', name: 'Cat ears', cost: 60, kind: ShopKind.wear, spot: WearSpot.hat, part: 'cat', tint: 8),
  ShopItem(id: 'hat_bunny', name: 'Bunny ears', cost: 80, kind: ShopKind.wear, spot: WearSpot.hat, part: 'bunny', tint: 9),
  ShopItem(id: 'hat_chef', name: "Chef's hat", cost: 80, kind: ShopKind.wear, spot: WearSpot.hat, part: 'chef', tint: 5),
  ShopItem(id: 'hat_duck', name: 'Duck hat', cost: 120, kind: ShopKind.wear, spot: WearSpot.hat, part: 'duck', tint: 2),
  ShopItem(id: 'hat_frog', name: 'Frog hat', cost: 150, kind: ShopKind.wear, spot: WearSpot.hat, part: 'frog', tint: 3),
  ShopItem(id: 'hat_propeller', name: 'Propeller cap', cost: 180, kind: ShopKind.wear, spot: WearSpot.hat, part: 'propeller', tint: 0),
  ShopItem(id: 'hat_mushroom', name: 'Mushroom hat', cost: 200, kind: ShopKind.wear, spot: WearSpot.hat, part: 'mushroom', tint: 0),
  ShopItem(id: 'hat_pirate', name: 'Pirate hat', cost: 300, kind: ShopKind.wear, spot: WearSpot.hat, part: 'pirate', tint: 8),
  ShopItem(id: 'hat_viking', name: 'Viking helmet', cost: 350, kind: ShopKind.wear, spot: WearSpot.hat, part: 'viking', tint: 0),
  ShopItem(id: 'hat_unicorn', name: 'Unicorn horn', cost: 400, kind: ShopKind.wear, spot: WearSpot.hat, part: 'unicorn', tint: 7),
  ShopItem(id: 'hat_space', name: 'Space helmet', cost: 800, kind: ShopKind.wear, spot: WearSpot.hat, part: 'space', tint: 1),
  ShopItem(id: 'glasses_heart', name: 'Heart glasses', cost: 60, kind: ShopKind.wear, spot: WearSpot.glasses, part: 'heart'),
  ShopItem(id: 'glasses_swim', name: 'Swim goggles', cost: 80, kind: ShopKind.wear, spot: WearSpot.glasses, part: 'swim'),
  ShopItem(id: 'decor_flowers', name: 'Flower bed', cost: 40, kind: ShopKind.decor, part: 'flowers', maxHeld: 20),
  ShopItem(id: 'decor_mailbox', name: 'Mailbox', cost: 50, kind: ShopKind.decor, part: 'mailbox', maxHeld: 20),
  ShopItem(id: 'decor_gnome', name: 'Garden gnome', cost: 50, kind: ShopKind.decor, part: 'gnome', maxHeld: 20),
  ShopItem(id: 'decor_lamp', name: 'Street lamp', cost: 60, kind: ShopKind.decor, part: 'lamp', maxHeld: 20),
  ShopItem(id: 'decor_snowman', name: 'Snowman', cost: 60, kind: ShopKind.decor, part: 'snowman', maxHeld: 20),
  ShopItem(id: 'decor_pinwheel', name: 'Pinwheel', cost: 70, kind: ShopKind.decor, part: 'pinwheel', maxHeld: 20),
  ShopItem(id: 'decor_bench', name: 'Garden bench', cost: 80, kind: ShopKind.decor, part: 'bench', maxHeld: 20),
  ShopItem(id: 'decor_picnic', name: 'Picnic', cost: 100, kind: ShopKind.decor, part: 'picnic', maxHeld: 20),
  ShopItem(id: 'decor_beehive', name: 'Beehive', cost: 120, kind: ShopKind.decor, part: 'beehive', maxHeld: 20),
  ShopItem(id: 'decor_topiary', name: 'Bunny bush', cost: 150, kind: ShopKind.decor, part: 'topiary', maxHeld: 20),
  ShopItem(id: 'decor_campfire', name: 'Campfire', cost: 180, kind: ShopKind.decor, part: 'campfire', maxHeld: 20),
  ShopItem(id: 'decor_seesaw', name: 'Seesaw', cost: 250, kind: ShopKind.decor, part: 'seesaw', maxHeld: 20),
  ShopItem(id: 'decor_pond', name: 'Duck pond', cost: 300, kind: ShopKind.decor, part: 'pond', maxHeld: 20),
  ShopItem(id: 'decor_lemonade', name: 'Lemonade stand', cost: 350, kind: ShopKind.decor, part: 'lemonade', maxHeld: 20),
  ShopItem(id: 'decor_fountain', name: 'Fountain', cost: 400, kind: ShopKind.decor, part: 'fountain', maxHeld: 20),
  ShopItem(id: 'decor_slide', name: 'Slide', cost: 450, kind: ShopKind.decor, part: 'slide', maxHeld: 20),
  ShopItem(id: 'decor_bandstand', name: 'Bandstand', cost: 700, kind: ShopKind.decor, part: 'bandstand', maxHeld: 20),
  ShopItem(id: 'decor_rainbow', name: 'Rainbow', cost: 900, kind: ShopKind.decor, part: 'rainbow', maxHeld: 20),
  ShopItem(id: 'decor_treehouse', name: 'Treehouse', cost: 1200, kind: ShopKind.decor, part: 'treehouse', maxHeld: 20),
  ShopItem(id: 'decor_carousel', name: 'Carousel', cost: 1500, kind: ShopKind.decor, part: 'carousel', maxHeld: 20),
];

ShopItem? shopItemById(String id) {
  for (final i in kShopItems) {
    if (i.id == id) return i;
  }
  return null;
}

/// The shop's id of decoration [what] (kDecorKinds).
String decorId(String what) {
  assert(kDecorKinds.containsKey(what));
  return 'decor_$what';
}
