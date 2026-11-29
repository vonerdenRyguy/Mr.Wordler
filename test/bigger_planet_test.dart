// spec-22 D: the bigger planet. Villages already on Letterra (v6) slide
// straight out with their harbor, as one piece, and nothing is lost.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';
import 'package:namer_app/villagers/village_book.dart';

const _bw = kPlanetBoard;
int _c(int r, int c) => r * _bw + c;
double _dist(int i) => math.sqrt(math.pow(i ~/ _bw - kLanternRow, 2) + math.pow(i % _bw - kLanternCol, 2));

/// A v6 village of [letters] on harbor [slot], with fog, used squares, a
/// villager and a kept word on its first letters.
VillageSaveData _v6(Map<int, String> letters, {int slot = 0}) {
  final board = List<String?>.filled(_bw * _bw, null);
  letters.forEach((i, l) => board[i] = l);
  final cells = letters.keys.toList()..sort();
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const ['B'],
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: 7,
    saveVersion: 6,
    planetSlot: slot,
    cleared: FogMap.empty().clearAround(cells, radius: 3).toBase64(),
    everUsed: cells.toSet(),
    foundSpecials: const {'s3', 'v0'},
    shrines: const {},
    levelTreats: const {2},
    villagers: VillagerBook([Villager(id: 'v0', name: 'Sage', cell: cells.first, hearts: 2)]),
    keptRuns: [WordRun(cells.take(2).map((i) => letters[i]!).join(), cells.take(2).toList(), true)],
    bandsReached: const {0, 1},
    tidiedLoose: true,
  );
}

Map<int, String> _wordAt(int row, int col, String word) => {
      for (var i = 0; i < word.length; i++) _c(row, col + i): word[i],
    };

void main() {
  test('a village on harbor 0 moves 93 rows out with everything on it', () {
    final old = _v6(_wordAt(kLanternRow + 110, 248, 'WELL'));
    final m = migrateVillageSave(old, rackSize: 10, planetSlot: 0);
    const off = 93 * _bw;
    expect(harborCell(0) - oldHarborCell(0), off);
    expect(m.saveVersion, VillageSaveData.currentVersion);
    for (var i = 0; i < 4; i++) {
      expect(m.boardCells[_c(kLanternRow + 110, 248 + i) + off], 'WELL'[i]);
    }
    expect(m.boardCells.whereType<String>().join(), 'WELL');
    expect(m.everUsed, {for (final i in old.everUsed) i + off});
    expect(m.villagers.villagers.single.cell, old.villagers.villagers.single.cell + off);
    expect(m.villagers.villagers.single.hearts, 2);
    expect(m.keptRuns.single.positions, [for (final p in old.keptRuns.single.positions) p + off]);
    final fog = FogMap.fromBase64(m.cleared!);
    expect(fog.isCleared(_c(kLanternRow + 110, 248) + off), isTrue);
    expect(fog.isCleared(_c(kLanternRow + 110, 248)), isFalse);
    // Kept by name, not by square: unchanged.
    expect(m.foundSpecials, {'s3', 'v0'});
    expect(m.bandsReached, {0, 1});
    expect(m.levelTreats, {2});
    expect(m.lastCashedOutScore, 7);
    expect(m.rackCells, old.rackCells);
    expect(m.pool, old.pool);
  });

  test('every harbor: the letter at the old harbor lands on the new one, on land', () {
    for (var s = 0; s < kHarborSlots; s++) {
      final h = oldHarborCell(s);
      final m = migrateVillageSave(_v6({h: 'A', h + 1: 'T'}, slot: s), rackSize: 10, planetSlot: s);
      expect(m.boardCells[harborCell(s)], 'A', reason: 'slot $s');
      expect(hasLettersInSea(m, slot: s), isFalse, reason: 'slot $s');
    }
  });

  test('every letter moves out as far as its harbor did (give or take a square)', () {
    final old = _v6({
      ..._wordAt(kLanternRow + 106, 240, 'GARDEN'),
      ..._wordAt(kLanternRow + 118, 250, 'BARN'),
    });
    final m = migrateVillageSave(old, rackSize: 10, planetSlot: 0);
    for (var i = 0; i < m.boardCells.length; i++) {
      if (m.boardCells[i] == null) continue;
      final before = i - 93 * _bw;
      expect(old.boardCells[before], m.boardCells[i]);
      expect(_dist(i) - _dist(before), closeTo(kHarborDistance - kOldHarborDistance, 1.5));
    }
  });

  test("Ryan's and Paul's real villages (Pixel, 2026-11-28): every letter, on land", () {
    final real =
        jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
    for (final who in real.keys) {
      final letters = {
        for (final e in (real[who] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String,
      };
      final m = migrateVillageSave(_v6(letters), rackSize: 10, planetSlot: 0);
      final after = {
        for (var i = 0; i < m.boardCells.length; i++)
          if (m.boardCells[i] != null) i: m.boardCells[i]!,
      };
      expect(after.length, letters.length, reason: who);
      expect(after, {for (final e in letters.entries) e.key + 93 * _bw: e.value}, reason: '$who moved as one piece');
      expect(hasLettersInSea(m, slot: 0), isFalse, reason: who);
      for (final i in after.keys) {
        final band = bandAt(i ~/ _bw, i % _bw);
        expect(band == Band.meadow || band == Band.sunnyShore, isTrue, reason: '$who $i is ${band.name}');
      }
    }
  });

  test('loading twice changes nothing; v5 saves go straight to the new harbor', () {
    final once = migrateVillageSave(_v6(_wordAt(kLanternRow + 110, 248, 'WELL')), rackSize: 10, planetSlot: 0);
    final twice = migrateVillageSave(once, rackSize: 10, planetSlot: 0);
    expect(twice.toJson().toString(), once.toJson().toString());
    expect(VillageSaveData.fromJson(once.toJson()).saveVersion, VillageSaveData.currentVersion);
  });

  test('a v6 save without a harbor only changes its version', () {
    final data = _v6(_wordAt(250, 248, 'WELL'));
    final noSlot = VillageSaveData.fromJson({...data.toJson()}..remove('planet'));
    expect(noSlot.planetSlot, isNull);
    final m = migrateVillageSave(noSlot, rackSize: 10);
    expect(m.saveVersion, VillageSaveData.currentVersion);
    expect(m.boardCells[_c(250, 248)], 'W');
  });

  test('zooms that show single squares grew with the planet', () {
    expect(kPlanetGrow, closeTo(213 / 120, 1e-9));
    expect(Band.ribbonRiver.outerEdge - Band.ruinHills.outerEdge, 4, reason: 'one word still crosses the river');
    expect(Band.sunnyShore.outerEdge, kShoreEdge);
  });

  group('more to find (commit 3)', () {
    test('20 villagers: the first 12 as before, 8 more in the Hills and Mountains', () {
      final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
      final v = map.villagers;
      expect([for (final s in v) s.id], [for (var i = 0; i < 20; i++) 'v$i']);
      Map<Ring, int> rings(Iterable<SpecialTile> list) {
        final out = <Ring, int>{};
        for (final s in list) {
          out[map.ringAtIndex(s.cell)] = (out[map.ringAtIndex(s.cell)] ?? 0) + 1;
        }
        return out;
      }

      expect(rings(v.take(12)), {Ring.meadow: 1, Ring.forest: 4, Ring.hills: 4, Ring.mountains: 3});
      expect(rings(v.skip(12)), {Ring.hills: 4, Ring.mountains: 4});
    });

    test('old ids keep their kinds, so whatever was found stays found as the same thing', () {
      final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
      const c = SpecialKind.chest, g = SpecialKind.goldenSquare, b = SpecialKind.boulder;
      const sh = SpecialKind.shrine, l = SpecialKind.landmark;
      final old = [
        c, // meadow
        sh, l, c, c, c, c, g, g, g, g, g, g, b, b, b, // forest
        l, // river
        sh, sh, l, c, c, c, c, c, c, g, g, g, g, g, g, b, b, b, // hills
        sh, l, c, c, c, c, g, g, g, g, g, g, b, b, b, // mountains
      ];
      final byId = {for (final s in map.specials) s.id: s.kind};
      for (var i = 0; i < old.length; i++) {
        expect(byId['s$i'], old[i], reason: 's$i');
      }
      final chests = map.specials.where((s) => s.kind == c).length;
      final golden = map.specials.where((s) => s.kind == g).length;
      expect(chests, greaterThanOrEqualTo(3 * 15));
      expect(golden, greaterThanOrEqualTo(3 * 18));
    });

    test(
        'on every harbor, something to find all the way up: something about every 12 squares on average (no gap over 32)',
        () {
      for (var slot = 0; slot < kHarborSlots; slot++) {
        final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed, slot: slot);
        final cells = [
          for (final s in map.specials)
            if (!map.isSeaIndex(s.cell)) s.cell
        ];
        final a = slotAngle(slot);
        var worst = 0.0, sum = 0.0, n = 0;
        for (var d = Band.cloudCap.outerEdge + 1.0; d <= Band.meadow.outerEdge; d++) {
          final r = kLanternRow + d * math.cos(a), col = kLanternCol + d * math.sin(a);
          var best = double.infinity;
          for (final i in cells) {
            best = math.min(best, math.sqrt(math.pow(i ~/ _bw - r, 2) + math.pow(i % _bw - col, 2)));
          }
          worst = math.max(worst, best);
          sum += best;
          n++;
        }
        expect(worst, lessThanOrEqualTo(32), reason: 'slot $slot');
        expect(sum / n, lessThanOrEqualTo(13), reason: 'slot $slot');
        final path = map.specials.where((s) => s.id.startsWith('m')).toList();
        expect(path, hasLength(4), reason: 'slot $slot');
        for (final s in path) {
          expect(map.ringAtIndex(s.cell), Ring.meadow, reason: 'slot $slot ${s.id}');
        }
      }
    });
  });

  group('mist on empty harbors (commit 4)', () {
    Widget globe(Set<int> taken, {bool reduce = false}) => MaterialApp(
          home: SizedBox(
            width: 400,
            height: 700,
            child: GlobeView(
              villages: [for (final s in taken) GlobeVillage(slot: s, name: 'P$s')],
              takenSlots: taken,
              focusSlot: 0,
              isHushed: (r, c, lon) => false,
              reduceMotion: reduce,
            ),
          ),
        );
    GlobePainter painter(WidgetTester tester) =>
        tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((c) => c.painter).whereType<GlobePainter>().first;

    testWidgets('empty harbors wait under mist; when someone joins, theirs lifts once', (tester) async {
      await tester.pumpWidget(globe({0}));
      expect(painter(tester).emptyHarbors, kAllHarbors.difference({0}));
      expect(painter(tester).liftingMist, isEmpty);
      await tester.pumpWidget(globe({0, 4}));
      await tester.pump(const Duration(milliseconds: 500));
      final left = painter(tester).liftingMist[4]!;
      expect(left, inExclusiveRange(0, 1));
      expect(painter(tester).emptyHarbors.contains(4), isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(painter(tester).liftingMist, isEmpty);
    });

    testWidgets('with Reduce motion the mist just goes', (tester) async {
      await tester.pumpWidget(globe({0}, reduce: true));
      await tester.pumpWidget(globe({0, 4}, reduce: true));
      await tester.pump(const Duration(milliseconds: 500));
      expect(painter(tester).liftingMist, isEmpty);
    });
  });
}
