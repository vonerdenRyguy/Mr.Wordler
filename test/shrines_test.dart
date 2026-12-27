import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/explore/shrine_powers.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/life_sheet.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/screens/shrine_card.dart';
import 'package:namer_app/village/village_save.dart';

void main() {
  test('every shrine has a picture of its own, and something that floats in it', () {
    for (final k in ShrineKind.values) {
      expect(kLifeSheet, contains(k.pic));
      expect(kLifeSheet, contains('float_${k.name}'));
      expect(kTownGround, contains(k.pic));
    }
  });

  test('only the shrines you found stand on the planet, where you found them', () {
    final map = IslandMap.letterra(seed: 7, slot: 0);
    expect(shrineSpots(map, {}), isEmpty);
    final spots = shrineSpots(map, {ShrineKind.wind});
    expect(spots.single.pic, 'shrine_wind');
    expect(map.specialAt(spots.single.cell)!.shrine, ShrineKind.wind);
  });

  GlobeVillage village(List<String> rows, {int row = 300, int col = 250, required int shrine}) => GlobeVillage(
        slot: 0,
        name: 'Leo',
        letters: {
          for (var r = 0; r < rows.length; r++)
            for (var c = 0; c < rows[r].length; c++)
              if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
        },
        shrines: [(pic: 'shrine_sight', cell: shrine)],
      );

  test('a shrine stands beside the word that found it, never on its letters', () {
    // Across and down: open grass is behind one, beside the other.
    for (final rows in [
      ['TREE'],
      ['T', 'R', 'E', 'E', 'S'],
    ]) {
      final cell = rows.length == 1 ? 300 * kPlanetBoard + 251 : 302 * kPlanetBoard + 250;
      final v = village(rows, shrine: cell), town = TinyTown.of(v);
      final shrine = town.things.singleWhere((t) => t.isShrine);
      for (final c in v.letters.keys) {
        expect(shrine.holds(TinyTown.spot(c), town.front, town.right), isFalse, reason: '$rows');
      }
      expect((shrine.far - TinyTown.spot(cell)).distance, lessThan(3.2));
    }
  });

  test('a building stands where it hides no letter of the word behind it', () {
    TinyThing well(List<String> rows) {
      final v = village(rows, shrine: 300 * kPlanetBoard + 250), row = 300 + rows.length - 1;
      return TinyTown.of(GlobeVillage(slot: 0, name: 'Leo', letters: v.letters, buildingRuns: [
        (word: 'WELL', cells: [for (var i = 0; i < 4; i++) row * kPlanetBoard + 250 + i]),
      ])).things.singleWhere((t) => t.pic == 'well');
    }

    final alone = well(['WELL']), under = well(['NAME', ' A  ', 'WELL']);
    final front = TinyTown.of(const GlobeVillage(slot: 0, name: 'Leo')).front;
    double back(TinyThing t, int row) {
      final q = t.far - TinyTown.spot(row * kPlanetBoard + 251);
      return -(q.dx * front.dx + q.dy * front.dy);
    }

    expect(back(alone, 300), greaterThan(0), reason: 'the road runs past it');
    expect(back(under, 302), lessThan(0), reason: 'a step forward');
    expect(under.size, lessThan(alone.size));
    expect(under.size * 2.2 + back(under, 302), lessThan(2), reason: 'its roof stays below NAME');
  });

  test('the day a power was used is saved', () {
    final save = VillageSaveData(
      boardCells: List.filled(4, null),
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      shrines: const {ShrineKind.plenty},
      shrineDays: const {'plenty': '2026-12-25'},
    );
    expect(VillageSaveData.fromJson(save.toJson()).shrineDays, {'plenty': '2026-12-25'});
  });

  Future<void> card(WidgetTester tester, ShrineCard card) async {
    tester.view
      ..physicalSize = const Size(411, 891)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));
  }

  testWidgets('the Shrine of Plenty gives the letter you pick', (tester) async {
    String? got;
    await card(tester, ShrineCard(kind: ShrineKind.plenty, ready: true, onLetter: (l) => got = l));
    await tester.tap(find.byKey(const ValueKey('shrine-use')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shrine-letter-Q')));
    expect(got, 'Q');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a used power says to come back tomorrow', (tester) async {
    await card(tester, const ShrineCard(kind: ShrineKind.wind, ready: false));
    expect(find.byKey(const ValueKey('shrine-use')), findsNothing);
    expect(find.text('Come back tomorrow.'), findsOneWidget);
  });
}
