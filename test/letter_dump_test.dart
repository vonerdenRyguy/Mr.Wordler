import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';

// Sprint 1: the letter-dumping trick (dropping unwanted letters on empty
// squares, in no word, to draw fresh ones from the pool). Each dropped letter
// does draw a new one, but:
// - a dumped letter is in no real word, so it earns nothing (no fog, XP,
//   buildings: only settled runs count);
// - leaving the village tidies it into the bag (spec-17);
// - the bag deals before the pool, so the dumped letters come straight back.
// So dumping only shuffles letters for one visit; it never gets rid of them.
Future<bool> _isWord(String w) async => const {'CAT'}.contains(w);

void main() {
  const config = GridConfig(boardWidth: 6, boardHeight: 3, rackSize: 3, refillRackOnPlace: true);

  test('dumped letters earn nothing, go to the bag, and come back before anything new', () async {
    final c = ProviderContainer(overrides: [gridConfigProvider.overrideWithValue(config)]);
    addTearDown(c.dispose);
    final ctl = c.read(gridGameControllerProvider.notifier);
    ctl.restoreState(
      boardCells: ['C', 'A', 'T', ...List<String?>.filled(15, null)],
      rackCells: ['Q', 'Z', 'X'],
      pool: ['E', 'E', 'E', 'A', 'A', 'A'],
      dealtLetters: const [],
    );

    // Dump all three hard letters on empty squares two rows below CAT.
    ctl.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.board, 12));
    ctl.moveTile(const TileLocation(TileZone.rack, 1), const TileLocation(TileZone.board, 14));
    ctl.moveTile(const TileLocation(TileZone.rack, 2), const TileLocation(TileZone.board, 16));
    var s = c.read(gridGameControllerProvider);
    expect(s.rackCells.whereType<String>().toSet().difference({'E', 'A'}), isEmpty, reason: 'fresh letters drawn');

    // They earn nothing: only CAT is a word, and the three are loose.
    final runs = await ctl.currentWordRuns(isValid: _isWord);
    expect(runs.map((r) => r.word), ['CAT']);
    expect(await ctl.looseCells(isValid: _isWord), {12, 14, 16});

    // Leaving tidies them away. The rack is full, so they wait in the bag.
    expect(await ctl.returnLooseToRack(isValid: _isWord), 3);
    s = c.read(gridGameControllerProvider);
    expect(s.boardCells.whereType<String>().join(), 'CAT');
    expect(s.bag, ['Q', 'Z', 'X']);

    // Next visit: each letter used pulls the dumped ones back first.
    for (var i = 0; i < 3; i++) {
      ctl.moveTile(TileLocation(TileZone.rack, i), TileLocation(TileZone.board, 13 + 2 * i));
    }
    s = c.read(gridGameControllerProvider);
    expect(s.rackCells.toSet(), {'Q', 'Z', 'X'});
    expect(s.bag, isEmpty);
  });
}
