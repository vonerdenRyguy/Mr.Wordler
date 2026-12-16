// A village seen from afar: its tiny town.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';

GlobeVillage _village(int slot, List<(String, int, int, bool)> words) {
  final letters = <int, String>{};
  final runs = <({String word, List<int> cells})>[];
  final home = harborCell(slot);
  for (final (word, dr, dc, down) in words) {
    final cells = [for (var i = 0; i < word.length; i++) home + dr * kPlanetBoard + dc + i * (down ? kPlanetBoard : 1)];
    for (final (i, c) in cells.indexed) {
      letters[c] = word[i];
    }
    runs.add((word: word, cells: cells));
  }
  return GlobeVillage(
      slot: slot, name: 'Ann', letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word]);
}

const _close = [
  ('BARN', 0, 0, false), ('WELL', 2, 0, false), ('FARM', 4, 0, false), ('HOUSE', 6, 0, false), ('GARDEN', 8, 0, false), //
  ('HUT', 0, 8, false), ('CABIN', 2, 8, false), ('LODGE', 4, 8, false), ('MILL', 6, 8, false), ('DOCK', 8, 8, false), //
  ('BOAT', 10, 8, false),
];

void main() {
  test('houses stand apart, off the beach, with a path to every door', () {
    for (var slot = 0; slot < 8; slot++) {
      final town = TinyTown.of(_village(slot, _close));
      expect(town.things.length, inInclusiveRange(4, 8));
      expect(town.paths.length, town.things.length - 1);
      for (final (i, a) in town.things.indexed) {
        expect(bandAt(a.far.dy.floor(), a.far.dx.floor()), isNot(Band.deep), reason: 'harbor $slot');
        for (final b in town.things.skip(i + 1)) {
          expect((a.far - b.far).distance, greaterThan(11), reason: 'harbor $slot');
        }
      }
    }
  });

  test('DOCK and BOAT are on the water, never a pond in the grass', () {
    final town = TinyTown.of(_village(0, _close));
    expect((town.piers, town.boats), (1, 1));
    expect(town.things.map((t) => t.sprite), isNot(contains(GlobeSprite.dock)));
    expect(town.things.map((t) => t.sprite), isNot(contains(GlobeSprite.boat)));
  });

  test('a new village is one cottage with a road to its pier', () {
    const v = GlobeVillage(slot: 3, name: 'New', buildings: [], letters: {});
    final town = TinyTown.of(v);
    expect(town.things.single.sprite, GlobeSprite.cotShore);
    expect(town.road(0).length, greaterThan(2));
    expect(town.paths, isEmpty);
  });

  test('only a DOCK still leaves a town to look at', () {
    expect(TinyTown.of(_village(0, const [('DOCK', 0, 0, false)])).things, hasLength(1));
  });

  test('tapping any house of the town opens the village', () {
    final v = _village(0, _close), s = boardToSphere(440, 250);
    for (final zoom in [1.0, 1.6]) {
      final proj = GlobeProjection(size: const Size(411, 780), centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true);
      final hit = TinyTown.hit(proj, v)!;
      for (final t in TinyTown.of(v).things) {
        final at = t.at(TinyTown.down(proj));
        expect(hit.contains(boardPoint(proj, at.dy, at.dx, 0).p), isTrue);
      }
    }
  });
}
