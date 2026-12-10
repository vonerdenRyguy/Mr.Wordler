// The Shop's tile colour shows on your own letters everywhere (Ryan,
// 2026-12-10): the rack and Words tiles, Words zoomed out, and your own
// village's plain words on the planet. Other villages keep the usual clay.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/planet_data.dart';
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

  test('the block sheet has a row for the tile colour, and changes with it', () {
    final classic = blockSheet();
    expect(classic.height, ((kTintRow + 1) * kBlockCell).round());
    expect(identical(blockSheet(), classic), isTrue);
    myTileTint = const Color(0xFF9FD8C0);
    expect(identical(blockSheet(), classic), isFalse, reason: 'drawn again in the new colour');
  });

  test('every tile colour in the Shop has a colour to paint', () {
    for (final item in kShopItems.where((i) => i.kind == ShopKind.unlock)) {
      expect(ShopController.tileColorFor(item.id), isNotNull, reason: item.id);
    }
    expect(ShopController.tileColorFor(kClassicTile), isNull);
  });
}
