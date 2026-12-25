import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_game_state.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';

// Infinite Estate's rack rules (balancedRefill, swapRack), plus checks
// that the 10x10 modes' plain rack is untouched.
void main() {
  const config = GridConfig(
    boardWidth: 3,
    boardHeight: 1,
    rackSize: 3,
    refillRackOnPlace: true,
  );
  const balancedConfig = GridConfig(
    boardWidth: 3,
    boardHeight: 1,
    rackSize: 3,
    refillRackOnPlace: true,
    balancedRefill: true,
  );

  ProviderContainer buildContainer([GridConfig c = config]) {
    final container = ProviderContainer(overrides: [gridConfigProvider.overrideWithValue(c)]);
    addTearDown(container.dispose);
    return container;
  }

  List<String> allLetters(GridGameState s) => [
        ...s.boardCells.whereType<String>(),
        ...s.rackCells.whereType<String>(),
        ...s.pool,
        ...s.bag,
      ]..sort();

  test('balanced refill: a consonant-heavy rack refills with a vowel', () {
    final container = buildContainer(balancedConfig);
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: ['X', 'A', 'Y'],
      dealtLetters: ['B', 'C', 'D'],
    );

    controller.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.board, 0));

    final state = container.read(gridGameControllerProvider);
    expect(state.boardCells[0], 'B');
    expect(state.rackCells[0], 'A');
  });

  test('balanced refill: placing a tile never pushes the rack past 2 hard letters', () {
    final container = buildContainer(balancedConfig);
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'Z', 'X'],
      pool: ['J', 'K', 'Q', 'V', 'T'],
      dealtLetters: ['B', 'Z', 'X'],
    );

    controller.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.board, 0));

    expect(container.read(gridGameControllerProvider).rackCells[0], 'T');
  });

  test('swapRack: unpinned base slots get new letters, pinned ones and the bag are kept', () {
    final container = buildContainer(balancedConfig);
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: ['C', null, null],
      rackCells: ['B', 'D', 'F'],
      pool: ['A', 'E', 'I', 'O'],
      dealtLetters: ['C', 'B', 'D', 'F', 'G'],
      bag: ['G'],
    );
    final before = container.read(gridGameControllerProvider);

    expect(controller.swapRack(keepIndices: {1}), isTrue);

    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells[1], 'D');
    expect(state.bag, ['G']);
    expect(state.rackCells.length, 3);
    // The new letters come from the old pool, not the letters just returned.
    expect(['A', 'E', 'I', 'O'], contains(state.rackCells[0]));
    expect(['A', 'E', 'I', 'O'], contains(state.rackCells[2]));
    expect(state.pool, containsAll(['B', 'F']));
    // Nothing created or lost.
    expect(allLetters(state), allLetters(before));
    final dealt = List<String>.from(state.dealtLetters)..sort();
    final onBoardOrRack = [
      ...state.boardCells.whereType<String>(),
      ...state.rackCells.whereType<String>(),
      ...state.bag,
    ]..sort();
    expect(dealt, onBoardOrRack);
  });

  test('swapRack returns false and changes nothing on an empty pool', () {
    final container = buildContainer(balancedConfig);
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'D', 'F'],
      pool: [],
      dealtLetters: ['B', 'D', 'F'],
    );

    expect(controller.swapRack(keepIndices: {}), isFalse);
    expect(container.read(gridGameControllerProvider).rackCells, ['B', 'D', 'F']);
  });

  test('swapRack returns false when every base letter is pinned', () {
    final container = buildContainer(balancedConfig);
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'D', 'F'],
      pool: ['A'],
      dealtLetters: ['B', 'D', 'F'],
    );

    expect(controller.swapRack(keepIndices: {0, 1, 2}), isFalse);
    expect(container.read(gridGameControllerProvider).pool, ['A']);
  });

  test('10x10-style config (no refill flag): placing a tile does not refill', () {
    final container = buildContainer(const GridConfig(boardWidth: 3, boardHeight: 1, rackSize: 3));
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: ['A'],
      dealtLetters: ['B', 'C', 'D'],
    );

    controller.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.board, 0));

    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells, [null, 'C', 'D']);
    expect(state.pool, ['A']);
  });

  test('10x10-style config: tradeIn still swaps 1 letter for 3', () {
    final container = buildContainer(const GridConfig(boardWidth: 3, boardHeight: 1, rackSize: 5));
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['Q', null, null, null, 'B'],
      pool: ['A', 'E', 'I'],
      dealtLetters: ['Q', 'B'],
    );

    expect(controller.tradeIn(0), isTrue);

    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells.whereType<String>().length, 4);
    expect(state.pool.length, 1);
    expect([...state.rackCells.whereType<String>(), ...state.pool]..sort(), ['A', 'B', 'E', 'I', 'Q']);
  });

  // drawBonusLetter used to require an empty rack slot, which a
  // refill-on-place rack (Infinite Estate) never has -- so landmark and
  // Well rewards silently gave nothing. It now adds a bonus slot instead.
  test('bonus letter goes to the bag when the rack is full', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: ['E'],
      dealtLetters: ['B', 'C', 'D'],
    );

    final gotLetter = controller.drawBonusLetter();

    final state = container.read(gridGameControllerProvider);
    expect(gotLetter, isTrue);
    expect(state.rackCells, ['B', 'C', 'D']);
    expect(state.bag, ['E']);
    expect(state.pool, isEmpty);
  });

  test('bonus letter reports false and changes nothing when the pool is empty', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: [],
      dealtLetters: ['B', 'C', 'D'],
    );

    expect(controller.drawBonusLetter(), isFalse);
    expect(container.read(gridGameControllerProvider).rackCells, ['B', 'C', 'D']);
  });

  test('the rack refills from the pool; the bag feeds it only once the pool is empty', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: ['X', 'Y'],
      dealtLetters: ['B', 'C', 'D'],
      bag: ['E', 'F'],
    );

    controller.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.board, 0));

    var state = container.read(gridGameControllerProvider);
    expect(state.rackCells[0], isIn(['X', 'Y']));
    expect(state.bag, ['E', 'F']);
    expect(state.pool, hasLength(1));

    controller.moveTile(const TileLocation(TileZone.rack, 1), const TileLocation(TileZone.board, 1));
    controller.moveTile(const TileLocation(TileZone.rack, 2), const TileLocation(TileZone.board, 2));
    state = container.read(gridGameControllerProvider);
    expect(state.pool, isEmpty);
    expect(state.rackCells[2], 'E');
    expect(state.bag, ['F']);
  });

  test('a bag letter goes straight onto the board, and trades places with a rack letter', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, 'Z', null],
      rackCells: ['B', 'C', 'D'],
      pool: ['X'],
      dealtLetters: ['B', 'C', 'D', 'E', 'F', 'G'],
      bag: ['E', 'F', 'G'],
    );
    controller.moveTile(const TileLocation(TileZone.bag, 1), const TileLocation(TileZone.board, 0));
    var state = container.read(gridGameControllerProvider);
    expect(state.boardCells, ['F', 'Z', null]);
    expect(state.bag, ['E', 'G']);
    expect(state.rackCells, ['B', 'C', 'D']);
    expect(state.pool, ['X'], reason: 'nothing is dealt for it');

    // A taken square refuses it.
    controller.moveTile(const TileLocation(TileZone.bag, 0), const TileLocation(TileZone.board, 1));
    expect(container.read(gridGameControllerProvider).bag, ['E', 'G']);

    controller.moveTile(const TileLocation(TileZone.bag, 0), const TileLocation(TileZone.rack, 2));
    state = container.read(gridGameControllerProvider);
    expect(state.rackCells, ['B', 'C', 'E']);
    expect(state.bag, ['G', 'D']);
    controller.moveTile(const TileLocation(TileZone.rack, 0), const TileLocation(TileZone.bag, 0));
    state = container.read(gridGameControllerProvider);
    expect(state.rackCells, ['G', 'C', 'E']);
    expect(state.bag, ['D', 'B']);
  });

  test('placing a base rack letter refills its slot once the rack is under its size', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: ['X'],
      dealtLetters: ['B', 'C', 'D'],
    );

    controller.moveTile(
      const TileLocation(TileZone.rack, 0),
      const TileLocation(TileZone.board, 0),
    );

    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells, ['X', 'C', 'D']);
  });

  test('a saved rack holding extra letters restores with the extras in the bag', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D', 'E', 'F'],
      pool: [],
      dealtLetters: ['B', 'C', 'D', 'E', 'F'],
      bag: ['G'],
    );

    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells, ['B', 'C', 'D']);
    expect(state.bag, ['G', 'E', 'F']);
  });

  test('a gift takes an empty slot, else waits in the bag; the rack never grows', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: [],
      dealtLetters: ['B', 'C', 'D'],
    );
    expect(controller.addGiftLetter('Q'), -1);
    var state = container.read(gridGameControllerProvider);
    expect(state.rackCells.length, 3);
    expect(state.bag, ['Q']);
  });

  test('the bag stops at 20: the Well waits, a gift swaps out the oldest, board letters go back to the pool', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    GridGameState now() => container.read(gridGameControllerProvider);
    final full = ['A', ...List.filled(kBagSize - 1, 'E')];
    void fill(List<String?> board, List<String> bag) => controller.restoreState(
          boardCells: board,
          rackCells: ['B', 'C', 'D'],
          pool: ['P'],
          dealtLetters: ['B', 'C', 'D', ...bag],
          bag: bag,
        );

    fill([null, null, null], full);
    expect(controller.drawBonusLetter(), isFalse);
    expect(now().bag, full);
    expect(now().pool, ['P']);

    expect(controller.addGiftLetter('Q'), -1);
    expect(now().bag, [...List.filled(kBagSize - 1, 'E'), 'Q']);
    expect(now().pool, ['P', 'A']);

    fill(['X', 'Y', null], full.sublist(1));
    expect(controller.returnCellsToBag({0, 1}), 2);
    expect(now().bag, hasLength(kBagSize));
    expect(now().bag.last, 'X');
    expect(now().pool, ['P', 'Y']);

    // An older, fuller bag loses nothing.
    fill([null, null, null], List.filled(23, 'E'));
    expect(now().bag, hasLength(23));
  });

  test('swapBagWithRack trades a bag letter for a rack letter', () {
    final container = buildContainer();
    final controller = container.read(gridGameControllerProvider.notifier);
    controller.restoreState(
      boardCells: [null, null, null],
      rackCells: ['B', 'C', 'D'],
      pool: [],
      dealtLetters: ['B', 'C', 'D'],
      bag: ['Q', 'Z'],
    );
    expect(controller.swapBagWithRack(1, 0), isTrue);
    final state = container.read(gridGameControllerProvider);
    expect(state.rackCells, ['Z', 'C', 'D']);
    expect(state.bag, ['Q', 'B']);
  });
}
