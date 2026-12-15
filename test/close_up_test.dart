// spec-22 C: the close-up's buildings and letters.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/home_house.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/town_sheet.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/village/village_layout.dart' show VillagerSprite;
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/villagers/walkers.dart';

import 'big_test_village.dart';

const _phone = Size(411, 891);

GlobeProjection _lookAt(int cell, double zoom) {
  final s = boardToSphere(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
  return GlobeProjection(size: _phone, centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true);
}

bool _inside(List<Offset> quad, Offset p) => (Path()..addPolygon(quad, true)).contains(p);

// A village of building words and others, crossing at random.
GlobeVillage _randomVillage(int seed) {
  final random = Random(seed);
  final letters = <int, String>{};
  final words = [for (final m in kMagicWords) m.word, 'CAT', 'STREAM', 'ORCHARD', 'PILLOW'];
  for (var n = 0; n < 40; n++) {
    final word = words[random.nextInt(words.length)];
    final step = random.nextBool() ? 1 : kPlanetBoard;
    // In the Meadow (spec-22 E).
    final start = (420 + random.nextInt(30)) * kPlanetBoard + 230 + random.nextInt(34);
    final cells = [for (var i = 0; i < word.length; i++) start + i * step];
    var ok = !letters.containsKey(start - step) && !letters.containsKey(cells.last + step);
    for (var i = 0; i < cells.length; i++) {
      final there = letters[cells[i]];
      if (there != null && there != word[i]) ok = false;
    }
    if (!ok) continue;
    for (var i = 0; i < cells.length; i++) {
      letters[cells[i]] = word[i];
    }
  }
  return GlobeVillage(slot: 0, name: 'Random $seed', letters: letters, buildingRuns: magicRunsOn(letters));
}

List<GlobeVillage> _villages() => [bigTestVillage().first, for (var i = 0; i < 20; i++) _randomVillage(i)];

void main() {
  test('every building word has its own picture', () {
    // (The Cloud Cap's borrow theirs until the art pass, spec-19.)
    final own = kMagicWords.where((m) => m.band != Band.cloudCap).toList();
    final pictures = {for (final m in own) GlobePainter.spriteForWord(m.word)};
    expect(pictures, hasLength(own.length));
    expect(GlobePainter.spriteForWord('BELL'), GlobeSprite.tower);
    expect(GlobePainter.spriteForWord('WINDMILL'), GlobeSprite.mill);
    expect(pictures, contains(GlobeSprite.farm));
  });

  test('every building word has its own building made of its letters, both ways', () {
    for (final m in kMagicWords) {
      expect(kTownSheet, contains('${m.word}_a'));
      expect(kTownSheet, contains('${m.word}_d'));
    }
    // And each region its own cottages.
    for (final s in const ['shore', 'meadow', 'woods', 'river', 'hills', 'mountains', 'clouds']) {
      for (final p in const ['wide', 'wideDoor', 'gable', 'gableDoor', 'chimney', 'dormer', 'hall', 'turret']) {
        expect(kTownSheet, contains('${s}_$p'));
      }
    }
  });

  test('a building stands on its own letters, each exactly where its square is', () {
    for (final v in _villages()) {
      expect(v.buildingRuns, isNotEmpty);
      for (final zoom in const [7.0, kCloseUpMaxZoom]) {
        for (final run in v.buildingRuns) {
          final proj = _lookAt(run.cells[run.cells.length ~/ 2], zoom);
          final house = WordHouse.of(proj, v, run)!;
          for (final cell in run.cells) {
            final t = house.tile(cell), top = blockTop(proj, cell)!;
            final off = (t[0] + t[1] + t[2] + t[3] - top[0] - top[1] - top[2] - top[3]) / 4;
            expect(off.distance, lessThan(house.cell * 0.3), reason: '${run.word} in ${v.name} at zoom $zoom');
          }
        }
      }
    }
  });

  test('a roof is pressed low when letters stand right behind it', () {
    const row = 440, col = 250;
    final well = [for (var i = 0; i < 4; i++) row * kPlanetBoard + col + i];
    double height(Map<int, String> more) {
      final v = GlobeVillage(slot: 0, name: '', letters: {
        for (final (i, c) in well.indexed) c: 'WELL'[i],
        ...more,
      }, buildingRuns: [
        (word: 'WELL', cells: well)
      ]);
      final h = WordHouse.of(_lookAt(well[1], kCloseUpMaxZoom), v, v.buildingRuns.single)!;
      return (h.at(0, h.foot + 1 + h.crown) - h.at(0, h.foot + 1)).distance / h.cell;
    }

    expect(height({}), greaterThan(0.9));
    // Less than half of the letter behind it.
    expect(height({well[2] - kPlanetBoard: 'E'}), lessThan(0.4));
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

  test("a tap on every letter's middle finds that letter's word, at zoom 7 and 12", () {
    final v = bigTestVillage().first;
    for (final zoom in const [kStreetZoom, kCloseUpMaxZoom]) {
      for (final cell in v.letters.keys) {
        final proj = _lookAt(cell, zoom);
        final top = blockTop(proj, cell)!;
        final hit = streetHit((top[0] + top[1] + top[2] + top[3]) / 4, proj, v);
        switch (hit) {
          case StreetBuilding(:final run):
            expect(v.buildingRuns[run].cells, contains(cell));
          case StreetLetter(cell: final found):
            expect(found, cell);
          case StreetHome(:final home):
            expect(home.contains(cell), isTrue);
          default:
            fail('nothing at $cell');
        }
      }
      for (var i = 0; i < v.buildingRuns.length; i++) {
        final cells = v.buildingRuns[i].cells;
        final proj = _lookAt(cells.last, zoom);
        final t = WordHouse.of(proj, v, v.buildingRuns[i])!.tile(cells.last);
        final hit = streetHit((t[0] + t[1] + t[2] + t[3]) / 4, proj, v);
        // (Where two building words cross, the letter is both.)
        expect(hit, isA<StreetBuilding>().having((h) => v.buildingRuns[h.run].cells, 'cells', contains(cells.last)));
      }
    }
  });

  test('a villager is found ahead of the letter they stand on; open sky finds nothing', () {
    final v = bigTestVillage().first;
    final cell = v.letters.keys.first;
    final proj = _lookAt(cell, kCloseUpMaxZoom);
    final at = blockSpot(proj, cell ~/ kPlanetBoard + 0.0, cell % kPlanetBoard + 0.0)!;
    final hit = streetHit(at.at.translate(0, -at.cell * 0.5), proj, v,
        villagers: {'v0': (r: cell ~/ kPlanetBoard + 0.0, c: cell % kPlanetBoard + 0.0)});
    expect(hit, isA<StreetVillager>());
    expect(streetHit(const Offset(200, 5), proj, v), isNull);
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
          initialZoom: kCloseUpMaxZoom,
        ),
      ));
      expect(key.currentState!.centerCell, cell);
    }
  });

  Future<VillagerWalkers> streets(WidgetTester tester, {required bool reduceMotion}) async {
    const cell = 340 * kPlanetBoard + 250;
    final walkers = VillagerWalkers(seed: 3)..sync({'v0': cell}, {for (var i = 0; i < 8; i++) cell + i});
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: StreetVillagers(
          proj: _lookAt(cell, kCloseUpMaxZoom),
          walkers: walkers,
          sprites: const [VillagerSprite(id: 'v0', name: 'Pip')],
        ),
      ),
    ));
    return walkers;
  }

  testWidgets('villagers stroll along the blocks, and stop when the streets are out of view', (tester) async {
    final walkers = await streets(tester, reduceMotion: false);
    var moved = 0;
    walkers.addListener(() => moved++);
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(moved, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    moved = 0;
    await tester.pump(const Duration(seconds: 10));
    expect(moved, 0);
  });

  testWidgets('with Reduce motion villagers stand still', (tester) async {
    final walkers = await streets(tester, reduceMotion: true);
    final at = walkers.positionOf('v0');
    await tester.pump(const Duration(seconds: 8));
    expect(walkers.positionOf('v0'), at);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
