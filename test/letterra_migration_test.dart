import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';
import 'package:namer_app/villagers/village_book.dart';

const _bw = 500;
const _oldHome = 250 * _bw + 250;
int _c(int r, int c) => r * _bw + c;

VillageSaveData _v5() {
  final board = List<String?>.filled(_bw * _bw, null);
  // WELL across the old home, and one letter that will land in the sea.
  for (var i = 0; i < 4; i++) {
    board[_c(250, 250 + i)] = 'WELL'[i];
  }
  board[_c(260, 250)] = 'Q'; // 260+213 = 473: 223 from the Lantern, the Deep
  final fog = FogMap.empty().clearAround([_c(250, 250), _c(260, 250)], radius: 3);
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const ['B', 'C'],
    dealtLetters: const ['W', 'E', 'L', 'L', 'Q'],
    lastCashedOutScore: 0,
    saveVersion: 5,
    cleared: fog.toBase64(),
    everUsed: {_c(250, 250), _c(260, 250)},
    foundSpecials: const {'s0'},
    villagers: VillagerBook([
      Villager(id: 'v0', name: 'Pip', cell: _c(252, 252), hearts: 3),
    ]),
    tidiedLoose: true,
  );
}

void main() {
  test('every tile lands at its old cell plus the offset', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    expect(m.saveVersion, VillageSaveData.currentVersion);
    expect(m.planetSlot, 0);
    expect(m.migratedFrom, 5);
    // (+213, 0) to the harbor (spec-22 D's bigger planet, straight away), then
    // 3 rows inland: the Q would have landed in the Deep, so the whole village
    // slides north until nothing is on water.
    final off = harborCell(0) - _oldHome - 3 * _bw;
    expect(off, 210 * _bw);
    for (var i = 0; i < 4; i++) {
      expect(m.boardCells[_c(250, 250 + i) + off], 'WELL'[i]);
      expect(m.boardCells[_c(250, 250 + i)], isNull);
    }
    expect(m.boardCells.whereType<String>().length, 5);
  });

  test('fog and used squares shift with the board', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    final fog = FogMap.fromBase64(m.cleared!);
    expect(fog.isCleared(_c(460, 250)), isTrue);
    expect(fog.isCleared(_c(250, 250)), isFalse);
    expect(m.everUsed, {_c(460, 250), _c(470, 250)});
  });

  test('a found chest stays found and a villager keeps home, name, hearts', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    expect(m.foundSpecials, {'s0'});
    final v = m.villagers.villagers.single;
    expect(v.name, 'Pip');
    expect(v.hearts, 3);
    expect(v.cell, _c(462, 252));
  });

  test('nothing rests on the water: the village slides inland until every letter is on land', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    expect(m.boardCells[_c(470, 250)], 'Q');
    expect(bandAt(470, 250), Band.sunnyShore);
    expect(hasLettersInSea(m, slot: 0), isFalse);
    expect(m.dealtLetters, contains('Q'));
  });

  test('a village an earlier build left on the water is moved onto land on load', () {
    // Already on the bigger planet (v7), with a pier over the Deep.
    final board = List<String?>.filled(_bw * _bw, null);
    for (var i = 0; i < 4; i++) {
      board[_c(474, 250 + i)] = 'IODI'[i];
    }
    final data = VillageSaveData(
      boardCells: board,
      rackCells: List<String?>.filled(10, null),
      pool: const [],
      dealtLetters: const ['I', 'O', 'D', 'I'],
      lastCashedOutScore: 0,
      saveVersion: 7,
      planetSlot: 0,
      tidiedLoose: true,
    );
    expect(hasLettersInSea(data, slot: 0), isTrue);
    final m = migrateVillageSave(data, rackSize: 10, planetSlot: 0);
    expect(hasLettersInSea(m, slot: 0), isFalse);
    expect(m.boardCells.whereType<String>().join(), 'IODI');
    final again = migrateVillageSave(m, rackSize: 10, planetSlot: 0);
    expect(identical(again.boardCells, m.boardCells), isTrue);
  });

  test('loading twice changes nothing', () {
    final once = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    final twice = migrateVillageSave(once, rackSize: 10, planetSlot: 0);
    expect(twice.toJson().toString(), once.toJson().toString());
  });

  test('the current save round-trips the planet block', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 0);
    final back = VillageSaveData.fromJson(m.toJson());
    expect(back.planetSlot, 0);
    expect(back.migratedFrom, 5);
    expect(back.saveVersion, VillageSaveData.currentVersion);
  });

  test('other slots shift to their own harbor', () {
    final m = migrateVillageSave(_v5(), rackSize: 10, planetSlot: 4);
    expect(m.planetSlot, 4);
    expect(m.boardCells[_c(250, 250) - kHarborDistance * _bw], 'W');
  });

  test('a letter that would fall off the board goes back to the pool', () {
    final board = List<String?>.filled(_bw * _bw, null);
    board[_c(450, 250)] = 'Z'; // 450 + 213 > 499
    final data = VillageSaveData(
      boardCells: board,
      rackCells: List<String?>.filled(10, null),
      pool: const [],
      dealtLetters: const ['Z'],
      lastCashedOutScore: 0,
      saveVersion: 5,
      tidiedLoose: true,
    );
    final m = migrateVillageSave(data, rackSize: 10, planetSlot: 0);
    expect(m.boardCells.whereType<String>(), isEmpty);
    expect(m.pool, ['Z']);
    expect(m.dealtLetters, isEmpty);
  });
}
