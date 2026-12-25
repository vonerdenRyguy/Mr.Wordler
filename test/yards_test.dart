import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';

// Roads show the letters that made them, but not by a house or a building
// (Ryan, 2026-12-25).

void main() {
  // SO over IN is a house (2 by 2), and INTO runs on out of its yard. BARN is a
  // building, and RED crosses it at its R.
  const rows = ['SO   BARN', 'INTO   E ', '       D '];
  const row = 430, col = 245;
  int at(int r, int c) => (row + r) * kPlanetBoard + col + c;
  final v = GlobeVillage(
    slot: 0,
    name: 'Me',
    buildings: const ['BARN'],
    letters: {
      for (var r = 0; r < rows.length; r++)
        for (var c = 0; c < rows[r].length; c++)
          if (rows[r][c] != ' ') at(r, c): rows[r][c],
    },
    buildingRuns: [
      (word: 'BARN', cells: [for (var c = 5; c < 9; c++) at(0, c)]),
    ],
  );

  test('a house turns its letters into a yard; the word goes on outside it', () {
    final town = TinyTown.of(v);
    expect(town.yards, {at(0, 0), at(0, 1), at(1, 0), at(1, 1)});
    expect(town.spelled.intersection(town.yards), isEmpty);
    expect(town.spelled, containsAll([at(1, 2), at(1, 3)]));
  });

  test('a building shows no letters but one it shares with a road', () {
    final town = TinyTown.of(v);
    expect(town.spelled, isNot(contains(at(0, 5))));
    expect(town.spelled, isNot(contains(at(0, 6))));
    expect(town.spelled, containsAll([at(0, 7), at(1, 7), at(2, 7)]));
  });

  test('no lamp stands in front of a letter', () {
    // MAIN sits two rows under NIECE: a lamp behind MAIN would cross NIECE.
    const words = ['NIECE', '     ', ' MAIN', '     ', 'HORSE'];
    final town = TinyTown.of(GlobeVillage(slot: 0, name: 'Me', buildings: const [], letters: {
      for (var r = 0; r < words.length; r++)
        for (var c = 0; c < words[r].length; c++)
          if (words[r][c] != ' ') at(r, c): words[r][c],
    }));
    for (final d in town.decor.where((d) => d.pic == 'lamp')) {
      for (final up in const [0.0, 1.0, 2.0]) {
        final p = d.at - town.front * up;
        expect(town.cells, isNot(contains(p.dy.floor() * kPlanetBoard + p.dx.floor())));
      }
    }
  });
}
