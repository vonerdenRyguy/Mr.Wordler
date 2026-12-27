// A village seen from afar: its tiny town.
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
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

Offset _mid(int cell) => TinyTown.spot(cell);

void main() {
  test('every word is a road on its own squares, at every harbor, and nothing else is', () {
    for (var slot = 0; slot < 8; slot++) {
      final v = _village(slot, _close), town = TinyTown.of(v);
      expect(town.cells, v.letters.keys.toSet(), reason: 'harbor $slot');
      for (final way in town.ways) {
        for (var i = 1; i < way.length; i++) {
          expect((way[i] - way[i - 1]), anyOf(1, kPlanetBoard));
        }
      }
      for (final run in v.buildingRuns) {
        expect(town.ways.any((w) => w.length == run.cells.length && run.cells.every(w.contains)), isTrue, reason: run.word);
      }
    }
  });

  test('a building stands on its own word, and only there', () {
    for (var slot = 0; slot < 8; slot++) {
      final v = _village(slot, _close), town = TinyTown.of(v);
      expect(town.things, hasLength(_close.length));
      for (final t in town.things) {
        final run = v.buildingRuns[t.run!];
        expect(t.pic, run.word.toLowerCase());
        expect(t.cells, run.cells);
        // Its front is at the road of its word.
        final gate = t.far + town.front * max(0.0, t.ground.front);
        expect((gate - (_mid(run.cells.first) + _mid(run.cells.last)) / 2).distance, lessThan(0.8), reason: t.pic);
      }
    }
  });

  test('a house only where a block of letters is a home; ordinary words are only road', () {
    GlobeVillage of(List<String> rows) => GlobeVillage(slot: 0, name: 'Ann', letters: {
          for (final (r, row) in rows.indexed)
            for (var c = 0; c < row.length; c++)
              if (row[c] != ' ') (430 + r) * kPlanetBoard + 245 + c: row[c],
        });
    expect(TinyTown.of(of(['LETTERS', '  O    ', 'CAT    '])).things, isEmpty);
    for (final rows in [
      ['TO', 'ON'],
      ['VAN', 'ARE', 'NET'],
      ['CARE', 'AREA', 'REAR', 'EARS'],
      ['TONES', 'ONSET'],
    ]) {
      final v = of(rows), town = TinyTown.of(v), home = town.things.single;
      expect(home.block, blockHomesOf(v).single);
      expect(home.cells.toSet(), v.letters.keys.toSet());
      for (final p in home.parts) {
        final at = home.far + p.at;
        expect(at.dx, inInclusiveRange(245, 245 + rows.first.length));
        expect(at.dy, inInclusiveRange(430, 430 + rows.length));
      }
    }
  });

  test('letters that are not sure yet are no road', () {
    final v = _village(0, const [('CAT', 0, 0, false)]);
    final unsure = GlobeVillage(slot: 0, name: 'Ann', letters: v.letters, loose: v.letters.keys.toSet());
    expect(TinyTown.of(unsure).cells, isEmpty);
  });

  test('true to size up close, bigger from far off, the same shape always', () {
    final town = TinyTown.of(_village(0, _close)), s = boardToSphere(440, 250);
    double spread(double zoom) => town.spread(
        GlobeProjection(size: const Size(411, 780), centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true));
    expect(spread(kStreetZoom), 1);
    expect(spread(kTownZoom), 1);
    expect(spread(1), greaterThan(2));
    final a = _mid(town.cells.first), b = _mid(town.cells.last);
    final far = town.place(b, 3) - town.place(a, 3);
    expect((far - (b - a) * 3).distance, lessThan(1e-6));
    // Never out over the sea.
    const lantern = Offset(kLanternCol + 0.5, kLanternRow + 0.5);
    for (var slot = 0; slot < 8; slot++) {
      final t = TinyTown.of(_village(slot, _close));
      final edge = t.cells.map((c) => (_mid(c) - lantern).distance).reduce(max);
      for (final c in t.cells) {
        expect((t.place(_mid(c), 4.5) - lantern).distance, lessThan(edge + 4), reason: 'harbor $slot');
      }
    }
  });

  test('a DOCK is one boathouse on its word, a BOAT one on its own word and one at sea', () {
    final town = TinyTown.of(_village(0, _close));
    expect(town.boats, 1);
    expect(town.things.where((t) => t.pic == 'dock'), hasLength(1));
    expect(town.things.where((t) => t.pic == 'boat'), hasLength(1));
    expect(town.things.map((t) => t.pic), isNot(contains('pier')));
  });

  test('a new village has no house and no road yet', () {
    final town = TinyTown.of(const GlobeVillage(slot: 3, name: 'New', buildings: [], letters: {}));
    expect(town.things, isEmpty);
    expect(town.ways, isEmpty);
  });

  test('no tree or lamp stands on a road', () {
    for (var slot = 0; slot < 8; slot++) {
      final town = TinyTown.of(_village(slot, _close));
      expect(town.decor, isNotEmpty);
      for (final d in town.decor) {
        expect(town.cells, isNot(contains(d.at.dy.floor() * kPlanetBoard + d.at.dx.floor())), reason: d.pic);
      }
    }
  });

  test('tapping any house of the town opens the village', () {
    final v = _village(0, _close), s = boardToSphere(440, 250), town = TinyTown.of(v);
    for (final zoom in [1.0, 1.6]) {
      final proj = GlobeProjection(size: const Size(411, 780), centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true);
      final hit = TinyTown.hit(proj, v)!, k = town.spread(proj);
      for (final t in town.things) {
        final at = town.place(t.far, k);
        expect(hit.contains(boardPoint(proj, at.dy, at.dx, 0).p), isTrue);
      }
    }
  });
}
