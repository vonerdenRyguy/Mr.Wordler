import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/block_homes.dart';

Set<int> block(int row, int col, int rows, int cols) => {
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++) (row + r) * kPlanetBoard + col + c,
    };

void main() {
  test('bigger blocks grow grander homes, either way round', () {
    expect(HomeKind.forBlock(1, 9), isNull);
    expect(HomeKind.forBlock(2, 2), HomeKind.cottage);
    expect(HomeKind.forBlock(2, 3), HomeKind.longhouse);
    expect(HomeKind.forBlock(5, 2), HomeKind.longhouse);
    expect(HomeKind.forBlock(3, 3), HomeKind.manor);
    expect(HomeKind.forBlock(4, 3), HomeKind.greatHall);
    expect(HomeKind.forBlock(4, 4), HomeKind.palace);
    expect(HomeKind.forBlock(6, 5), HomeKind.palace);
  });

  test('a lone word, or words crossing, grow no home', () {
    expect(blockHomesOn({...block(10, 10, 1, 6), ...block(8, 12, 5, 1)}), isEmpty);
  });

  test('the block is found inside longer words, and letters are never shared', () {
    // Two words side by side overlapping by three letters.
    final homes = blockHomesOn({...block(10, 10, 1, 5), ...block(11, 12, 1, 5)});
    expect(homes, [const BlockHome(cell: 10 * kPlanetBoard + 12, rows: 2, cols: 3)]);
    // A 3x3 with a 2x2 touching its corner square stays a manor.
    final two = blockHomesOn({...block(20, 20, 3, 3), ...block(22, 22, 2, 2)});
    expect(two.map((h) => h.kind), [HomeKind.manor]);
    final apart = blockHomesOn({...block(20, 20, 3, 3), ...block(30, 20, 2, 2)});
    expect(apart.map((h) => h.kind), [HomeKind.manor, HomeKind.cottage]);
  });

  test('a manor wins over a long thin block through it', () {
    final homes = blockHomesOn({...block(20, 20, 3, 3), ...block(20, 23, 2, 7)});
    expect(homes.first.kind, HomeKind.manor);
  });

  test('a block never wraps round the edge of the board', () {
    expect(blockHomesOn({499, 500, 999, 1000}), isEmpty);
  });

  test('coins pay for growth once, and never for building again', () {
    final cottage = blockHomesOn(block(10, 10, 2, 2));
    final manor = blockHomesOn(block(10, 10, 3, 3));
    expect(newHomeCoins(const [], cottage), 10);
    var paid = homesReached(const [], cottage);
    expect(newHomeCoins(paid, cottage), 0);
    expect(newHomeCoins(paid, manor), 15 + 30);
    paid = homesReached(paid, manor);
    // Taken apart, then built again.
    paid = homesReached(paid, const []);
    expect(newHomeCoins(paid, manor), 0);
    // A second home beside the first does pay.
    expect(newHomeCoins(paid, [...manor, ...blockHomesOn(block(40, 40, 2, 2))]), 10);
  });

  test('villagers take the nearest home with room, in the order they came', () {
    final homes = [...blockHomesOn(block(10, 10, 2, 2)), ...blockHomesOn(block(50, 50, 2, 2))];
    final by = whoLivesWhere(homes, [
      for (var i = 0; i < 5; i++) (id: 'v$i', cell: 11 * kPlanetBoard + 11),
    ]);
    expect(by['v0'], homes[0]);
    expect(by['v1'], homes[0]);
    expect(by['v2'], homes[1]);
    expect(by['v3'], homes[1]);
    expect(by.containsKey('v4'), isFalse);
  });

  test('a home is named after its longest word', () {
    const home = BlockHome(cell: 10 * kPlanetBoard + 10, rows: 2, cols: 2);
    final words = [
      WordRun('STONE', [for (var i = 0; i < 5; i++) 10 * kPlanetBoard + 8 + i], true),
      WordRun('ANCHORS', [for (var i = 0; i < 7; i++) 11 * kPlanetBoard + 11 + i], true), // only one square
    ];
    expect(homeName(home, words), 'Stone Cottage');
    expect(homeName(home, const []), 'Cottage');
  });

  test('the doorstep is in front on every harbor turn', () {
    const home = BlockHome(cell: 10 * kPlanetBoard + 10, rows: 3, cols: 4);
    expect(home.doorstep(0), (row: 12.0, col: 12.0));
    expect(home.doorstep(1), (row: 11.5, col: 13.0));
    expect(home.doorstep(2), (row: 11.0, col: 12.0));
    expect(home.doorstep(3), (row: 11.5, col: 11.0));
    for (var t = 0; t < 4; t++) {
      expect(home.contains(home.door(t)), isTrue);
      expect(home.under(t), isNot(contains(home.door(t))));
      expect(home.wide(t) * home.deep(t), 12);
      expect(home.under(t).length, 12 - home.wide(t));
    }
  });
}
