// spec-21 commit 6: footbridges over the Ribbon River, picture only.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/letterra/footbridge.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/players/players.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every footbridge spans the river: hills at one end, woods at the other', () {
    for (var slot = 0; slot < kHarborSlots; slot++) {
      for (var i = 0; i < kMaxFootbridges; i++) {
        final s = footbridgeSpot(slot, i);
        Band band(double d) {
          final cell = footbridgeCell(d, s.angle);
          return bandAt(cell ~/ kPlanetBoard, cell % kPlanetBoard);
        }

        expect(band(s.from), Band.ruinHills, reason: 'slot $slot bridge $i');
        expect(band((s.from + s.to) / 2), Band.ribbonRiver, reason: 'slot $slot bridge $i');
        expect(band(s.to), Band.whisperWoods, reason: 'slot $slot bridge $i');
      }
    }
  });

  test('the three bridges are apart, the first straight in front of the harbor', () {
    final spots = [for (var i = 0; i < 3; i++) footbridgeSpot(2, i)];
    expect(spots[0].angle, slotAngle(2));
    final cells = {for (final s in spots) footbridgeCell((s.from + s.to) / 2, s.angle)};
    expect(cells, hasLength(3));
  });

  test('the planet gets each village its own footbridges; nothing else changes', () {
    const me = Player(id: 'p1', name: 'Ana', colorIndex: 0);
    const leo = Player(id: 'p2', name: 'Leo', colorIndex: 1);
    final data = PlanetData.of(
      const PlanetVillage(player: me, slot: 0, letters: {1: 'A'}, footbridges: 2),
      [
        const PlanetVillage(player: leo, slot: 0, letters: {2: 'B'}, footbridges: 5)
      ],
    );
    expect(data.villages[0].footbridges, 2);
    expect(data.villages[1].footbridges, 5, reason: 'the painter shows at most $kMaxFootbridges');
    expect(data.villages[0].letters, {1: 'A'});
  });

  test("another player's footbridges are read from their own fair save", () async {
    const leo = Player(id: 'p2', name: 'Leo', colorIndex: 1);
    SharedPreferences.setMockInitialValues({
      'p2_fairData': jsonEncode(const FairData(bridgesBuilt: 2).toJson()),
      'fairData': 'not json',
    });
    expect(await footbridgesOf(leo), 2);
    expect(await footbridgesOf(const Player(id: 'p1', name: 'Ana', colorIndex: 0)), 0);
  });
}
