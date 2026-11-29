// spec-22 D: the bigger planet. Villages already on Letterra (v6) slide
// straight out with their harbor, as one piece, and nothing is lost.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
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
    expect(m.saveVersion, 7);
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
    expect(VillageSaveData.fromJson(once.toJson()).saveVersion, 7);
  });

  test('a v6 save without a harbor only changes its version', () {
    final data = _v6(_wordAt(250, 248, 'WELL'));
    final noSlot = VillageSaveData.fromJson({...data.toJson()}..remove('planet'));
    expect(noSlot.planetSlot, isNull);
    final m = migrateVillageSave(noSlot, rackSize: 10);
    expect(m.saveVersion, 7);
    expect(m.boardCells[_c(250, 248)], 'W');
  });

  test('zooms that show single squares grew with the planet', () {
    expect(kPlanetGrow, closeTo(213 / 120, 1e-9));
    expect(Band.ribbonRiver.outerEdge - Band.ruinHills.outerEdge, 4, reason: 'one word still crosses the river');
    expect(Band.sunnyShore.outerEdge, kShoreEdge);
  });
}
