import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';

Band _at(int dRow, int dCol) => bandAt(kLanternRow + dRow, kLanternCol + dCol);

void main() {
  test('band boundaries along an axis', () {
    final edges = {
      Band.northPeak: [0, 11],
      Band.cloudCap: [12, 36],
      Band.echoMountains: [37, 79],
      Band.ruinHills: [80, 115],
      Band.ribbonRiver: [116, 119],
      Band.whisperWoods: [120, 166],
      Band.meadow: [167, 206],
      Band.sunnyShore: [207, 220],
    };
    edges.forEach((band, range) {
      expect(_at(range[0], 0), band, reason: '${band.name} inner edge');
      expect(_at(0, range[1]), band, reason: '${band.name} outer edge');
    });
    expect(_at(221, 0), Band.deep);
  });

  test('bands are round, not square', () {
    expect(_at(160, 160), Band.deep); // Chebyshev 160, Euclidean ~226
    expect(_at(110, 110), Band.whisperWoods); // ~156 away
    expect(_at(135, 135), Band.meadow); // ~191 away
  });

  test('off the board is the Deep', () {
    expect(bandAt(-1, 10), Band.deep);
    expect(bandAt(10, 500), Band.deep);
  });

  test('all 8 harbors sit on the Sunny Shore, distinct', () {
    final cells = <int>{};
    for (var s = 0; s < kHarborSlots; s++) {
      final h = harborCell(s);
      cells.add(h);
      expect(bandAt(h ~/ kPlanetBoard, h % kPlanetBoard), Band.sunnyShore,
          reason: 'slot $s');
    }
    expect(cells.length, 8);
  });

  test('slot 0 is south of the Lantern, slot 4 north', () {
    final h0 = harborCell(0), h4 = harborCell(4);
    expect(h0 ~/ kPlanetBoard, kLanternRow + kHarborDistance);
    expect(h0 % kPlanetBoard, kLanternCol);
    expect(h4 ~/ kPlanetBoard, kLanternRow - kHarborDistance);
  });

  test('slot order for 1-8 members', () {
    // spec-19: neighbours first.
    expect(kSlotOrder, [0, 1, 7, 2, 6, 3, 5, 4]);
    expect(takenSlotsFor(1), {0});
    expect(takenSlotsFor(2), {0, 1});
    expect(takenSlotsFor(3), {0, 1, 7});
    expect(takenSlotsFor(4), {0, 1, 7, 2});
    expect(takenSlotsFor(8).length, 8);
    expect(slotForJoinIndex(2), 7);
    expect(slotForJoinIndex(8), isNull);
  });

  test('bays block only the wedge of empty slots, in Shore and Meadow', () {
    final alone = takenSlotsFor(1);
    final own = harborCell(0), other = harborCell(4);
    expect(isBay(own ~/ kPlanetBoard, own % kPlanetBoard, alone), isFalse);
    expect(isBay(other ~/ kPlanetBoard, other % kPlanetBoard, alone), isTrue);
    var bays = 0;
    for (var s = 0; s < kHarborSlots; s++) {
      final h = harborCell(s);
      if (isBay(h ~/ kPlanetBoard, h % kPlanetBoard, alone)) bays++;
    }
    expect(bays, 7);
    expect(isBay(other ~/ kPlanetBoard, other % kPlanetBoard, takenSlotsFor(8)),
        isFalse);
    // Not in the Woods, even straight above a bay.
    expect(isBay(kLanternRow - 150, kLanternCol, alone), isFalse);
    // Meadow in a bay's wedge is sea.
    expect(isBay(kLanternRow - 190, kLanternCol, alone), isTrue);
    // ~22 degrees off slot 0 is between wedges (16 degrees).
    expect(inAnyWedge(kLanternRow + 194, kLanternCol + 80), isFalse);
  });
}
