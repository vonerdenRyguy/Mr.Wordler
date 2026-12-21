import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/globe_painter.dart' show magicRunsOn;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/structures.dart';
import 'package:namer_app/village/village_save.dart';

// Ryan, 2026-12-21: a house comes first. A building word spelled inside a
// block of letters is part of the house, and builds only on its own.
void main() {
  const row = 250 + kHarborDistance, col = 248;
  int at(int r, int c) => r * kPlanetBoard + c;
  final dock = WordRun('DOCK', [for (var i = 0; i < 4; i++) at(row, col + i)], true);
  final under = {at(row + 1, col), at(row + 1, col + 1)};

  test('the test row is on the Shore, where DOCK builds', () {
    expect(bandAt(row, col), Band.sunnyShore);
  });

  test('DOCK on its own is a Dock', () {
    final houses = homeCellsOf(blockHomesOn(dock.positions.toSet()));
    expect(houses, isEmpty);
    expect(computeStructures([dock], houseCells: houses).map((s) => s.def.word), ['DOCK']);
  });

  test('DOCK with letters under it makes a house, not a Dock', () {
    final homes = blockHomesOn({...dock.positions, ...under});
    expect(homes, hasLength(1));
    final houses = homeCellsOf(homes);
    expect(houses, containsAll(under));
    expect(computeStructures([dock], houseCells: houses), isEmpty);
    // Even a Dock kept from an older save gives way to the house.
    expect(computeStructures([dock], kept: [dock], houseCells: houses), isEmpty);
    expect(notBuiltLine(magicWordFor('DOCK')!, dock.positions, houses),
        'This DOCK is part of a house. Spell DOCK on its own to build it.');
    expect(wrongRegionNote([dock], {under.first, dock.positions.first}, const [], houseCells: houses),
        'This DOCK is part of a house. Spell DOCK on its own to build it.');
  });

  test('the planet agrees', () {
    final letters = {for (var i = 0; i < 4; i++) dock.positions[i]: 'DOCK'[i]};
    expect(magicRunsOn(letters).map((r) => r.word), ['DOCK']);
    expect(magicRunsOn({...letters, for (final c in under) c: 'A'}), isEmpty);
    // Loose letters hold up no house.
    expect(magicRunsOn({...letters, for (final c in under) c: 'A'}, loose: under).map((r) => r.word), ['DOCK']);
  });

  test('built means standing; an older save falls back to everything ever built', () {
    VillageSaveData save(Set<String>? standing) => VillageSaveData.fromJson(VillageSaveData(
          boardCells: const [null],
          rackCells: const [],
          pool: const [],
          dealtLetters: const [],
          lastCashedOutScore: 0,
          discoveredWords: const {'DOCK', 'WELL'},
          standing: standing,
        ).toJson());
    expect(save(null).builtNow, {'DOCK', 'WELL'});
    expect(save({'WELL'}).builtNow, {'WELL'});
    expect(save(const {}).builtNow, isEmpty);
  });

  test('a house counted from a saved board leaves loose letters out', () {
    final cells = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
    for (final c in [...dock.positions, ...under]) {
      cells[c] = 'A';
    }
    expect(houseCellsOnBoard(cells, null), containsAll(under));
    expect(houseCellsOnBoard(cells, under), isEmpty);
  });
}
