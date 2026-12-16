// The living town: villagers walk the paths, do things, and go home.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/life_sheet.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/magic_word.dart';

GlobeVillage town(int slot, int row, int col) {
  final letters = <int, String>{}, runs = <({String word, List<int> cells})>[];
  void lay(int r, int c, String word, {bool building = true}) {
    final cells = [for (var i = 0; i < word.length; i++) (row + r) * kPlanetBoard + col + c + i];
    for (var i = 0; i < word.length; i++) {
      letters[cells[i]] = word[i];
    }
    if (building) runs.add((word: word, cells: cells));
  }

  // All of it joined, as a village always is.
  lay(0, 0, 'GARDEN');
  lay(0, 9, 'SHELL');
  lay(4, 0, 'HUT');
  lay(4, 8, 'WELL');
  lay(8, 2, 'SWING');
  lay(8, 10, 'TO', building: false);
  lay(9, 10, 'ON', building: false);
  for (var r = 0; r < 10; r++) {
    letters.putIfAbsent((row + r) * kPlanetBoard + col + 7, () => 'I');
  }
  for (final (r, c) in [(0, 6), (0, 8), (4, 3), (4, 4), (4, 5), (4, 6), (9, 8), (9, 9)]) {
    letters.putIfAbsent((row + r) * kPlanetBoard + col + c, () => 'I');
  }
  return GlobeVillage(
      slot: slot, name: 'Leo', letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word]);
}

GlobeProjection near(Offset at, [double zoom = kHouseZoom]) {
  final s = boardToSphere(at.dy, at.dx);
  return GlobeProjection(
      size: const Size(411, 860), centerLon: s.lon, centerLat: s.lat, zoom: zoom, rollBase: harborRollNear(s.lon), closeUp: true);
}

List<TownFolk> folk(int n, {BlockHome? home}) => [for (var i = 0; i < n; i++) TownFolk(id: 'v$i', name: 'V$i', home: home)];

void main() {
  const spots = [(0, 440, 245), (2, 246, 438), (4, 50, 245), (6, 246, 50)];

  test('everyone keeps to the town, is always drawable, and nobody jumps', () {
    var lounged = false;
    for (final (slot, row, col) in spots) {
      final t = TinyTown.of(town(slot, row, col)), life = TownLife(t, folk(5));
      final last = [for (final w in life.walkers) w.at];
      final poses = <String>{}, bubbles = <String>{}, held = <String>{};
      final away = <int>{};
      for (var i = 0; i < 60 * 240; i++) {
        life.tick(1 / 60);
        for (final (n, w) in life.walkers.indexed) {
          // (In at one door and out at another, nobody sees them cross the room.)
          if (!w.hidden) {
            if (!away.remove(n)) {
              expect((w.at - last[n]).distance, lessThan(0.2), reason: 'harbor $slot, ${w.folk.id}, ${w.pose}');
            }
            last[n] = w.at;
          } else {
            away.add(n);
          }
          expect(kLifeJoints, contains(w.pose));
          poses.add(w.pose);
          if (w.bubble case final b?) bubbles.add(b);
          if (w.held case final h?) held.add(h);
          // Always on a word (or stepping up to a door, the well or the flowers).
          final near = t.cells.map((c) => (TinyTown.spot(c) - w.at).distance).reduce((a, b) => a < b ? a : b);
          final sunny = t.things.any((x) => x.seat != null && (x.seat! - w.at).distance < 2.6);
          expect(near, lessThan(sunny ? 3 : 2.1), reason: 'harbor $slot, ${w.at}');
        }
      }
      expect(bubbles, containsAll(['b_flower', 'b_heart', 'b_sun', 'b_music', 'b_drop']));
      expect(held, containsAll(['bunch', 'shellet', 'bag']));
      expect(kLifeSheet.keys, containsAll([...bubbles, ...held]));
      expect(poses, containsAll(['bend_q4', 'ear_f3', 'cheer_f3', 'walk_s0', 'walk_f0', 'walk_b0']));
      lounged |= poses.contains('lounge_l0');
    }
    expect(lounged, isTrue, reason: 'in the sun by the hut');
  });

  test('every building has a picture of its own and something to do there', () {
    final seen = <String>{};
    for (final def in kMagicWords) {
      final word = def.word;
      if (const {'DOCK', 'BOAT', 'CANOE'}.contains(word)) continue; // on the water
      expect(TinyTown.picFor(word), word.toLowerCase());
      for (final down in [false, true]) {
        // A road into and out of it at both ends.
        const at = 400 * kPlanetBoard + 245;
        final step = down ? kPlanetBoard : 1;
        final letters = {for (var i = -4; i < word.length + 4; i++) at + i * step: i < 0 || i >= word.length ? 'A' : word[i]};
        final v = GlobeVillage(slot: 0, name: 'Leo', letters: letters, buildings: [word], buildingRuns: [
          (word: word, cells: [for (var i = 0; i < word.length; i++) at + i * step]),
        ]);
        final t = TinyTown.of(v), life = TownLife(t, folk(3));
        final last = {for (final w in life.walkers) w: w.at};
        final away = <TownWalker>{}, did = <String>{};
        for (var i = 0; i < 60 * 150; i++) {
          life.tick(1 / 60);
          for (final w in life.walkers) {
            expect(kLifeJoints, contains(w.pose), reason: word);
            if (w.held case final h?) expect(kLifeSheet, contains(h), reason: word);
            if (w.bubble case final b?) expect(kLifeSheet, contains(b), reason: word);
            if (w.going == 0) {
              if (w.bubble case final b?) did.add(b);
              if (w.perch != null) did.add('up');
              if (w.hidden) did.add('in');
            }
            // Indoors or up on it nobody sees them cross over.
            if (w.hidden || w.perch != null) {
              away.add(w);
            } else {
              if (!away.remove(w)) expect((w.at - last[w]!).distance, lessThan(0.2), reason: '$word ${w.pose}');
              last[w] = w.at;
              final near = t.cells.map((c) => (TinyTown.spot(c) - w.at).distance).reduce((a, b) => a < b ? a : b);
              expect(near, lessThan(3.3), reason: '$word ${w.at}');
            }
          }
        }
        expect(did, isNotEmpty, reason: word);
        seen.addAll(did);
      }
    }
    expect(seen, containsAll(['up', 'in', 'b_fish', 'b_gem', 'b_snow', 'b_star', 'b_fire']));
  });

  test('nobody is left half way up: whoever goes up comes down by the same spot', () {
    for (final word in const ['SWING', 'BALLOON', 'BRIDGE', 'TOWER']) {
      const at = 400 * kPlanetBoard + 245;
      final v = GlobeVillage(slot: 0, name: 'Leo', letters: {for (var i = 0; i < word.length; i++) at + i: word[i]}, buildings: [word],
          buildingRuns: [(word: word, cells: [for (var i = 0; i < word.length; i++) at + i])]);
      final life = TownLife(TinyTown.of(v), folk(1));
      final w = life.walkers.single;
      Offset? up;
      var downs = 0;
      for (var i = 0; i < 60 * 200; i++) {
        life.tick(1 / 60);
        if (w.perch != null) {
          up ??= w.at;
        } else if (up != null && !w.hidden) {
          // (On the bridge they may walk right over.)
          expect((w.at - up).distance, lessThan(word == 'BRIDGE' ? 3.6 : 0.6), reason: word);
          up = null;
          downs++;
        }
      }
      expect(downs, greaterThan(0), reason: word);
    }
  });

  test('someone with a home of their own goes in there, and nowhere else', () {
    final v = town(0, 440, 245), t = TinyTown.of(v);
    final home = blockHomesOf(v).single;
    final own = t.things.indexWhere((x) => x.block?.cell == home.cell);
    expect(own, isNonNegative);
    final life = TownLife(t, folk(1, home: home));
    final w = life.walkers.single;
    var ins = 0;
    for (var i = 0; i < 60 * 300; i++) {
      life.tick(1 / 60);
      if (!w.hidden) continue;
      if (life.isIn(own)) ins++;
    }
    expect(ins, greaterThan(0));
  });

  // Every square a word: a road through the back, the side or the front of a
  // home, and real boards.
  GlobeVillage of(int slot, int row, int col, List<String> rows) => GlobeVillage(slot: slot, name: 'Ann', letters: {
        for (final (r, line) in rows.indexed)
          for (var c = 0; c < line.length; c++)
            if (line[c] != ' ') (row + r) * kPlanetBoard + col + c: line[c],
      });

  test('a house on the road is no dead end, and nobody walks through a wall', () {
    const boards = [
      ['  C ', '  A ', '  TO', '  ON', '  W ', '  N '],
      ['A     E', 'LOTONES', '  ON  T'],
      ['  C  ', '  A  ', '  VAN', '  ARE', '  NET', '    O'],
      ['CAT   ', '  TONE', '  ON T', '   O  ', '   TO ', '   ON '],
    ];
    final real = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
    final all = [
      for (final b in boards)
        for (final (slot, row, col) in spots) of(slot, row, col, b),
      for (final v in real.values.cast<Map<String, dynamic>>())
        GlobeVillage(slot: 0, name: 'Ann', letters: {for (final l in v.entries) int.parse(l.key): l.value as String}),
    ];
    for (final v in all) {
      final t = TinyTown.of(v), life = TownLife(t, folk(1)), w = life.walkers.single;
      final been = <int>{}, sides = <int>{};
      var wasIn = false, out = w.at, through = 0;
      Offset? before;
      for (var i = 0; i < 60 * 600; i++) {
        life.tick(1 / 60);
        sides.addAll(life.doors.keys.map((d) => d.side.abs()));
        if (w.hidden) {
          before ??= out;
          wasIn = true;
          continue;
        }
        if (wasIn && (w.at - before!).distance > 0.8) through++;
        wasIn = false;
        before = null;
        out = w.at;
        been.add(w.at.dy.floor() * kPlanetBoard + w.at.dx.floor());
        // In the open, or on the way in or out of a door that is open.
        for (final (n, x) in t.things.indexed) {
          if (!x.holds(w.at, t.front, t.right) || x.passing == Passing.around) continue;
          expect(life.doors.keys.any((d) => d.thing == n), isTrue, reason: '${v.letters.values.join()} harbor ${v.slot} ${w.at}');
        }
      }
      // (Turned for another harbor, the same road may pass the front door.)
      if (t.things.isNotEmpty && v.slot == 0) {
        expect(through, greaterThan(0), reason: v.letters.values.join());
        expect(sides, {0, 1});
      }
      if (t.things.isEmpty) continue;
      // Nowhere on their roads is out of reach.
      for (final way in t.ways) {
        for (final c in [way.first, way.last]) {
          if (t.things.any((x) => x.holds(TinyTown.spot(c), t.front, t.right) || x.cells.contains(c))) continue;
          expect(been, contains(c), reason: '${v.letters.values.join()} harbor ${v.slot}');
        }
      }
    }
  });

  test('a village with no word yet has nowhere to walk', () {
    const v = GlobeVillage(slot: 0, name: 'New', buildings: [], letters: {});
    final life = TownLife(TinyTown.of(v), folk(2));
    for (var i = 0; i < 60 * 120; i++) {
      life.tick(1 / 60);
    }
    expect(life.walkers, isEmpty);
  });

  test('a tap on a house, a home or a villager finds it; the sky finds nothing', () {
    for (final (slot, row, col) in spots) {
      final v = town(slot, row, col), t = TinyTown.of(v);
      const size = Size(411, 860);
      for (final x in t.things) {
        final proj = near(x.far);
        final s = standSpot(proj, size, x.far)!;
        final hit = townHit(s.at.translate(0, -s.cell * 0.4), size, proj, v, null);
        if (x.run case final run?) {
          expect(hit, isA<StreetBuilding>().having((h) => h.run, 'run', run), reason: '${x.pic}, harbor $slot');
        } else if (x.block != null) {
          expect(hit, isA<StreetHome>(), reason: 'harbor $slot');
        }
        expect(townHit(const Offset(200, 5), size, proj, v, null), isNull);
      }
      // The road itself is its word.
      final corner = t.ways.firstWhere((w) => w.length == 2).first;
      expect(corner, isNotNull);
      final life = TownLife(t, folk(1)), w = life.walkers.single;
      final proj = near(w.at), s = standSpot(proj, size, w.at)!;
      expect(townHit(s.at.translate(0, -s.cell * 0.5), size, proj, v, life),
          isA<StreetVillager>().having((h) => h.id, 'id', 'v0'));
    }
  });

  test('every look has its parts in the sheet', () {
    for (final pose in kLifeJoints.keys) {
      expect(kLifeSheet, contains('p_${pose}_all'));
      expect(kLifeSheet, contains('p_${pose}_skin'));
    }
    for (final d in ['f', 'q', 's', 'b', 'l', 'n1', 'n2', 'n3', 'n4']) {
      expect(kLifeSheet, contains('h_${d}_skin'));
    }
  });
}
