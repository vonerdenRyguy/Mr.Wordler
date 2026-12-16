// spec-22 C: the close-up's buildings and letters.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/town_sheet.dart';
import 'package:namer_app/players/players.dart';

void main() {
  test('each region has its own cottage parts', () {
    for (final s in const ['shore', 'meadow', 'woods', 'river', 'hills', 'mountains', 'clouds']) {
      for (final p in const ['wide', 'wideDoor', 'gable', 'gableDoor', 'chimney', 'dormer', 'hall', 'turret']) {
        expect(kTownSheet, contains('${s}_$p'));
      }
    }
  });

  test('loose letters reach the planet, turned with the village', () {
    const me = Player(id: 'a', name: 'Me', colorIndex: 0);
    const other = Player(id: 'b', name: 'Other', colorIndex: 1);
    const cell = 340 * kPlanetBoard + 252;
    final data = PlanetData.of(
      const PlanetVillage(player: me, slot: 0, letters: {cell: 'A'}, loose: {cell}),
      const [
        PlanetVillage(player: other, slot: 0, letters: {cell: 'B'}, loose: {cell}),
      ],
    );
    for (final v in data.villages) {
      expect(v.loose, isNotEmpty);
      expect(v.letters.keys.toSet(), v.loose);
    }
    expect(data.villages.first.loose, {cell});
  });

  testWidgets('the spot in the middle is kept both ways, at every harbor and near the Lantern', (tester) async {
    for (final cell in [
      for (var slot = 0; slot < kHarborSlots; slot++) harborCell(slot),
      harborCell(0) + 7 * kPlanetBoard + 3,
      harborCell(3) - 20,
      253 * kPlanetBoard + 252,
      250 * kPlanetBoard + 250,
      245 * kPlanetBoard + 251,
    ]) {
      final key = GlobalKey<GlobeViewState>();
      await tester.pumpWidget(MaterialApp(
        home: GlobeView(
          key: key,
          villages: const [],
          takenSlots: const {0},
          focusSlot: 0,
          isHushed: (_, __, ___) => false,
          closeUp: true,
          initialCell: cell,
          initialZoom: kTownZoom,
        ),
      ));
      expect(key.currentState!.centerCell, cell);
    }
  });
}
