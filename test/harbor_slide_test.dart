// spec-19 commit 2: villages slide to their family harbors, as one piece, and
// nothing is lost. Uses Ryan's and Paul's real villages from the Pixel.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';
import 'package:namer_app/villagers/village_book.dart';

const _bw = kPlanetBoard;

/// A real village as the last version saved it, brought up to date: letters,
/// fog, used squares, a villager, a kept word and a kept building.
VillageSaveData _village(Map<int, String> letters) {
  final board = List<String?>.filled(_bw * _bw, null);
  letters.forEach((i, l) => board[i] = l);
  final cells = letters.keys.toList()..sort();
  final pair = [cells[0], cells[0] + 1];
  final old = VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const ['B'],
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: 7,
    saveVersion: 6,
    planetSlot: 0,
    cleared: FogMap.empty().clearAround(cells, radius: 3).toBase64(),
    everUsed: cells.toSet(),
    foundSpecials: const {'s3', 'v0'},
    villagers: VillagerBook([Villager(id: 'v0', name: 'Sage', cell: cells.last, hearts: 2)]),
    keptRuns: [WordRun('XX', pair, true)],
    bandsReached: const {0, 1},
    tidiedLoose: true,
  );
  return migrateVillageSave(old, rackSize: 10, planetSlot: 0);
}

Map<String, Map<int, String>> _real() {
  final raw =
      jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final who in raw.keys)
      who: {for (final e in (raw[who] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String},
  };
}

Map<int, String> _letters(VillageSaveData d) => {
      for (var i = 0; i < d.boardCells.length; i++)
        if (d.boardCells[i] != null) i: d.boardCells[i]!,
    };

Set<int> _cleared(VillageSaveData d) {
  final fog = FogMap.fromBase64(d.cleared!);
  return {
    for (var i = 0; i < _bw * _bw; i++)
      if (fog.isCleared(i)) i,
  };
}

/// Checks that [after] is [before] moved as one piece; returns the move.
int _expectSamePiece(VillageSaveData before, VillageSaveData after, {String who = ''}) {
  final a = _letters(before), b = _letters(after);
  expect(b.length, a.length, reason: '$who letters');
  final off = (b.keys.toList()..sort()).first - (a.keys.toList()..sort()).first;
  expect(b, {for (final e in a.entries) e.key + off: e.value}, reason: '$who moved as one piece');
  expect(_cleared(after), {for (final i in _cleared(before)) i + off}, reason: '$who fog');
  expect(after.everUsed, {for (final i in before.everUsed) i + off}, reason: '$who used squares');
  expect([for (final v in after.villagers.villagers) (v.id, v.name, v.hearts, v.cell)],
      [for (final v in before.villagers.villagers) (v.id, v.name, v.hearts, v.cell + off)]);
  List<List<Object>> runs(List<WordRun> list, int by) => [
        for (final r in list) [r.word, r.across, ...r.positions.map((p) => p + by)],
      ];
  expect(runs(after.keptRuns, 0), runs(before.keptRuns, off), reason: '$who kept words');
  expect(runs(after.keptBuildings, 0), runs(before.keptBuildings, off), reason: '$who kept buildings');
  expect(after.foundSpecials, before.foundSpecials);
  expect(after.rackCells, before.rackCells);
  expect(after.pool, before.pool);
  expect(after.lastCashedOutScore, before.lastCashedOutScore);
  expect(after.bandsReached, before.bandsReached);
  return off;
}

bool _touching(Iterable<int> mine, Set<int> theirs) => mine.any((i) => [
      for (var y = -1; y <= 1; y++)
        for (var x = -1; x <= 1; x++) i + y * _bw + x,
    ].any(theirs.contains));

void main() {
  test('saveVersion 10: the new things start empty and round-trip', () {
    final m = _village(_real()['ryan']!);
    expect(m.saveVersion, 10);
    expect(m.claimedRoads, isEmpty);
    expect(m.wallSeen, isFalse);
    expect(m.lanternSeen, isFalse);
    final back = VillageSaveData.fromJson(
        jsonDecode(jsonEncode(m.copyWith(claimedRoads: {'a_b'}, wallSeen: true, lanternSeen: true, landSlots: {0, 1}).toJson()))
            as Map<String, dynamic>);
    expect(back.claimedRoads, {'a_b'});
    expect(back.wallSeen, isTrue);
    expect(back.lanternSeen, isTrue);
    expect(back.landSlots, {0, 1});
  });

  test("Ryan stays on harbor 0 and Paul slides to harbor 1, next to him, with nothing lost", () {
    final ryan = _village(_real()['ryan']!), paul = _village(_real()['paul']!);
    const family = {0, 1};
    final ryanAfter = moveToHarbor(ryan, 0, landSlots: family);
    expect(_expectSamePiece(ryan, ryanAfter, who: 'ryan'), 0);
    expect(ryanAfter.planetSlot, 0);
    final ryanLetters = _letters(ryanAfter).keys.toSet();

    final paulAfter = moveToHarbor(paul, 1, landSlots: family, familyLetters: ryanLetters);
    _expectSamePiece(paul, paulAfter, who: 'paul');
    expect(paulAfter.planetSlot, 1);
    expect(hasLettersInSea(paulAfter, slot: 1), isFalse);
    expect(hasLettersInSea(ryanAfter, slot: 0), isFalse);
    expect(_touching(_letters(paulAfter).keys, ryanLetters), isFalse);
    // Near its new harbor.
    final h = harborCell(1);
    for (final i in _letters(paulAfter).keys) {
      expect((i ~/ _bw - h ~/ _bw).abs(), lessThan(80));
      expect((i % _bw - h % _bw).abs(), lessThan(80));
    }
    // Running it again changes nothing, and loading it again keeps it there.
    expect(moveToHarbor(paulAfter, 1, landSlots: family, familyLetters: ryanLetters).toJson(), paulAfter.toJson());
    final loaded = migrateVillageSave(paulAfter, rackSize: 10, planetSlot: 1);
    expect(loaded.toJson(), paulAfter.toJson());
  });

  test('both real villages slide to every harbor with every letter, villager and bit of fog', () {
    for (final entry in _real().entries) {
      final village = _village(entry.value);
      for (var slot = 0; slot < kHarborSlots; slot++) {
        final after = moveToHarbor(village, slot, landSlots: {slot});
        // spec-41: harbors with a turn turn the village as it moves (own tests in
        // own_way_up_move_test.dart); the others slide it as one piece, as always.
        if (harborTurn(slot) == 0) {
          _expectSamePiece(village, after, who: '${entry.key} to $slot');
        } else {
          expect(_letters(after).length, _letters(village).length, reason: '${entry.key} to $slot: every letter');
        }
        expect(hasLettersInSea(after, slot: slot), isFalse, reason: '${entry.key} to $slot');
        // And back home again.
        if (harborTurn(slot) == 0) {
          _expectSamePiece(village, moveToHarbor(after, 0, landSlots: {0}), who: '${entry.key} back from $slot');
        }
      }
    }
  });

  test('if family letters are in the way, it slides on along the shore to leave a gap', () {
    final paul = _village(_real()['paul']!);
    final plain = moveToHarbor(paul, 1, landSlots: {0, 1});
    // Family letters standing exactly where Paul would land.
    final inTheWay = _letters(plain).keys.toSet();
    final after = moveToHarbor(paul, 1, landSlots: {0, 1}, familyLetters: inTheWay);
    _expectSamePiece(paul, after, who: 'paul');
    expect(_touching(_letters(after).keys, inTheWay), isFalse);
    expect(hasLettersInSea(after, slot: 1), isFalse);
  });

  test("a family harbor's bay is land for this village, and stays so", () {
    final bay = harborCell(1);
    final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed, familySlots: const {1});
    final alone = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
    expect(alone.isSeaIndex(bay), isTrue);
    expect(map.isSeaIndex(bay), isFalse);
    // The same specials either way.
    expect([for (final s in map.specials) (s.id, s.cell)], [for (final s in alone.specials) (s.id, s.cell)]);
    // A letter built out on a neighbour's shore isn't dragged inland on load.
    final board = List<String?>.filled(_bw * _bw, null);
    board[bay] = 'A';
    board[bay + 1] = 'T';
    final save = VillageSaveData(
        boardCells: board,
        rackCells: List<String?>.filled(10, 'A'),
        pool: const [],
        dealtLetters: const [],
        lastCashedOutScore: 0,
        planetSlot: 0,
        landSlots: const {0, 1});
    expect(migrateVillageSave(save, rackSize: 10, planetSlot: 0).boardCells[bay], 'A');
  });
}
