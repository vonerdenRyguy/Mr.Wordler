// The Shop's tile colour shows on your own letters everywhere (Ryan,
// 2026-12-10): the rack and Words tiles, Words zoomed out, and your own
// village's plain words on the planet. The family sees it too: it travels
// with your land, and their villages show in their own colour.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/online/land_sync.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/shop/shop_controller.dart';
import 'package:namer_app/shop/shop_items.dart';

void main() {
  tearDown(() {
    myTileTint = null;
    LetterTile.faceTint = null;
  });

  test('only your own village is marked for the tile colour on the planet', () {
    const me = Player(id: 'p1', name: 'Ryan', colorIndex: 0);
    const leo = Player(id: 'p2', name: 'Leo', colorIndex: 1);
    final data = PlanetData.of(
      const PlanetVillage(player: me, slot: 0, letters: {1000: 'A'}),
      [const PlanetVillage(player: leo, slot: 1, letters: {2000: 'B'})],
    );
    expect([for (final v in data.villages) (v.name, v.mine)], [('Ryan', true), ('Leo', false)]);
    // Visiting Leo: his village leads the picture but isn't yours.
    final visit = PlanetData.of(const PlanetVillage(player: leo, slot: 1, letters: {2000: 'B'}, yours: false));
    expect(visit.villages.single.mine, isFalse);
  });

  test('the block sheet has a row for each Shop tile colour', () {
    final colours = [for (final i in kShopItems) if (i.color != null) i.color!];
    expect(blockSheet().height, ((kTintRow + colours.length) * kBlockCell).round());
    expect(tintRowFor(null), 0);
    expect(tintRowForTile(null), 0);
    expect(tintRowForTile('tile_nothing'), 0);
    for (var i = 0; i < colours.length; i++) {
      expect(tintRowFor(colours[i]), kTintRow + i);
    }
    expect(tintRowForTile('tile_sky'), tintRowFor(ShopController.tileColorFor('tile_sky')));
    myTileTint = colours.first;
    expect(identical(blockSheet(), blockSheet()), isTrue, reason: 'one sheet for every colour');
  });

  test("a family member's tile colour travels with their land to the planet", () {
    const land = FamilyLand(uid: 'u1', slot: 1, letters: {2000: 'B'}, tile: 'tile_sky');
    expect(land.toData()['tile'], 'tile_sky');
    expect(FamilyLand.fromData('u1', land.toData())!.tile, 'tile_sky');
    // Classic tiles write nothing new, so the land looks just as before.
    const classic = FamilyLand(uid: 'u1', slot: 1, letters: {2000: 'B'});
    expect(classic.toData().containsKey('tile'), isFalse);
    expect(FamilyLand.fromData('u1', classic.toData())!.tile, isNull);
    expect(land.sameLand(classic), isFalse, reason: 'a new colour is sent again');
    expect(land.sentAt(5).tile, 'tile_sky');

    const me = Player(id: 'p1', name: 'Brocc', colorIndex: 0);
    const ryan = Player(id: 'p2', name: 'Ryan', colorIndex: 1);
    final data = PlanetData.of(
      const PlanetVillage(player: me, slot: 0, letters: {1000: 'A'}),
      [const PlanetVillage(player: ryan, slot: 1, letters: {2000: 'B'}, tile: 'tile_sky')],
    );
    expect([for (final v in data.villages) (v.name, v.tile)], [('Brocc', null), ('Ryan', 'tile_sky')]);
    // Visiting Ryan shows his colour, not yours.
    final visit = PlanetData.of(
        const PlanetVillage(player: ryan, slot: 1, letters: {2000: 'B'}, yours: false, tile: 'tile_sky'));
    expect(visit.villages.single.tile, 'tile_sky');
    expect(visit.villages.single.mine, isFalse);
  });

  test('every tile colour in the Shop has a colour to paint', () {
    for (final item in kShopItems.where((i) => i.kind == ShopKind.unlock)) {
      expect(ShopController.tileColorFor(item.id), isNotNull, reason: item.id);
    }
    expect(ShopController.tileColorFor(kClassicTile), isNull);
  });
}
