import 'dart:io';

// Villager homes on the planet and in the village: taps, going home, saving.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/home_house.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/homes_screens.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/walkers.dart';
import 'package:namer_app/villagers/wish.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<int, String> lay(int row, int col, List<String> rows) => {
      for (var r = 0; r < rows.length; r++)
        for (var c = 0; c < rows[r].length; c++)
          if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
    };

void main() {
  GlobeProjection over(double row, double col, [double zoom = kCloseUpMaxZoom]) {
    final s = boardToSphere(row, col);
    return GlobeProjection(
        size: const Size(411, 891), centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true);
  }

  Offset middle(List<Offset> p) => (p[0] + p[1] + p[2] + p[3]) / 4;

  test('a home is one thing: its letters, its roof and its door are all the home', () {
    for (final (slot, row, col) in const [(0, 430, 250), (2, 250, 430), (4, 70, 250), (6, 250, 70)]) {
      final v = GlobeVillage(slot: slot, name: 'Leo', letters: lay(row, col, ['VAN', 'ARE', 'NET']));
      final proj = over(row + 1.5, col + 1.5);
      final home = blockHomesOf(v).single;
      expect(home.kind, HomeKind.manor);
      final house = HomeHouse.of(proj, v, home)!;
      for (final c in home.cells) {
        expect(streetHit(middle(house.tile(c)), proj, v), isA<StreetHome>(), reason: 'harbor $slot');
      }
      // The ground floor, under the lowest letter.
      final b = house.outline.getBounds();
      expect(streetHit(b.bottomCenter.translate(0, -house.cell * 0.2), proj, v), isA<StreetHome>());
      // It stays on its own squares, give or take the eaves.
      expect(b.width, lessThan(house.cell * 3.3));
    }
  });

  test('the walls read like the block: same rows, same columns, upright', () {
    for (final (slot, row, col) in const [(0, 430, 250), (2, 250, 430), (4, 70, 250), (6, 250, 70)]) {
      final v = GlobeVillage(slot: slot, name: 'Leo', letters: lay(row, col, ['ABC', 'DEF']));
      final home = blockHomesOf(v).single;
      final house = HomeHouse.of(over(row + 1, col + 1.5), v, home)!;
      final reads = rowsOfHome(home, (i) => v.letters[i], house.turn);
      final at = {for (final c in home.cells) v.letters[c]!: house.tile(c)};
      for (var r = 0; r < reads.length; r++) {
        for (var c = 0; c < reads[r].length; c++) {
          final t = at[reads[r][c]]!;
          expect(t[1].dx, greaterThan(t[0].dx));
          expect(t[3].dy, greaterThan(t[0].dy));
          if (c > 0) expect(middle(t).dx, greaterThan(middle(at[reads[r][c - 1]]!).dx));
          if (r > 0) expect(middle(t).dy, greaterThan(middle(at[reads[r - 1][c]]!).dy));
          // Big enough to read: well over half a square tall.
          expect(t[3].dy - t[0].dy, greaterThan(house.cell * 0.55), reason: 'harbor $slot');
        }
      }
    }
  });

  test('every letter of a home stands where its square is, so crossing words run straight in', () {
    for (final (slot, row, col) in const [(0, 430, 250), (2, 250, 430), (4, 70, 250), (6, 250, 70)]) {
      for (final rows in const [['TO', 'ON'], ['VAN', 'ARE', 'NET'], ['CARE', 'AREA', 'REAR', 'EARS']]) {
        final v = GlobeVillage(slot: slot, name: 'Leo', letters: lay(row, col, rows));
        final home = blockHomesOf(v).single;
        for (final zoom in [kCloseUpMaxZoom, kStreetZoom]) {
          for (final rise in [0.0, 0.5, 1.0]) {
            final proj = over(row + 1.5, col + 1.5, zoom);
            final house = HomeHouse.of(proj, v, home, rise: rise)!;
            for (final c in home.cells) {
              expect((middle(house.tile(c)) - middle(blockTop(proj, c)!)).distance, lessThan(house.cell * 0.3));
            }
          }
        }
      }
    }
  });

  test('the house grows round its letters', () {
    final v = GlobeVillage(slot: 0, name: 'Leo', letters: lay(430, 250, ['TO', 'ON']));
    final home = blockHomesOf(v).single, proj = over(431, 251);
    final flat = HomeHouse.of(proj, v, home, rise: 0)!.outline.getBounds();
    final up = HomeHouse.of(proj, v, home)!.outline.getBounds();
    expect(up.top, lessThan(flat.top - 20));
    expect(up.bottom, greaterThan(flat.bottom + 10));
  });

  test('a letter standing before a home is still a letter to the finger', () {
    final v = GlobeVillage(slot: 0, name: 'Leo', letters: lay(430, 250, ['TO', 'ON', 'E ']));
    final proj = over(431, 251);
    expect(blockHomesOf(v), hasLength(1));
    const e = 432 * kPlanetBoard + 250;
    expect(streetHit(middle(blockTop(proj, e)!), proj, v), isA<StreetLetter>().having((h) => h.cell, 'cell', e));
  });

  test('villagers pass a home on the grass before its door', () {
    final v = GlobeVillage(slot: 0, name: 'Leo', letters: lay(430, 250, ['TOP', 'ON ']));
    final home = blockHomesOf(v).single, proj = over(431, 251);
    final house = HomeHouse.of(proj, v, home)!;
    final door = home.door(0);
    final spot = villagerSpot(proj, v, (r: (door ~/ kPlanetBoard) + 0.0, c: (door % kPlanetBoard) + 0.0))!;
    expect(spot.at.dy, greaterThan(house.outline.getBounds().bottom - 1));
    // On an ordinary letter they stand on top of it, as before.
    final p = blockSpot(proj, 430, 252)!;
    expect((villagerSpot(proj, v, (r: 430.0, c: 252.0))!.at - p.at).distance, lessThan(1));
  });

  test('the sample homes are made of real words, both ways', () {
    final words = File('assets/words/words.txt').readAsLinesSync().map((w) => w.trim().toUpperCase()).toSet();
    kSampleHomes.forEach((kind, rows) {
      expect(HomeKind.forBlock(rows.length, rows.first.length), kind);
      for (final r in rows) {
        expect(words, contains(r));
      }
      for (var c = 0; c < rows.first.length; c++) {
        expect(words, contains(rows.map((r) => r[c]).join()));
      }
    });
  });

  test('unsure letters hold up no home', () {
    final letters = lay(430, 250, ['TO', 'ON']);
    expect(blockHomesOf(GlobeVillage(slot: 0, name: 'Leo', letters: letters)), hasLength(1));
    expect(blockHomesOf(GlobeVillage(slot: 0, name: 'Leo', letters: letters, loose: {letters.keys.first})), isEmpty);
  });

  test('villagers go home, stay in a while, and come out again', () {
    final street = lay(430, 240, ['ABCDEFGHIJ']).keys.toSet();
    final door = 430 * kPlanetBoard + 249;
    final walkers = VillagerWalkers(seed: 3)..sync({'v0': street.first}, street, doors: {'v0': door});
    var ins = 0, outs = 0;
    var inside = false;
    for (var i = 0; i < 6000; i++) {
      walkers.tick(0.1);
      if (walkers.isInside('v0') != inside) {
        inside = !inside;
        inside ? ins++ : outs++;
        expect(walkers.cellOf('v0'), door);
      }
    }
    expect(ins, greaterThan(4));
    expect(outs, greaterThan(3));
  });

  test('without a home nobody ever disappears', () {
    final street = lay(430, 240, ['ABCDE']).keys.toSet();
    final walkers = VillagerWalkers(seed: 3)..sync({'v0': street.first}, street);
    for (var i = 0; i < 3000; i++) {
      walkers.tick(0.1);
      expect(walkers.isInside('v0'), isFalse);
    }
    // Their home is taken apart while they are in: out they come.
    walkers.sync({'v0': street.first}, street, doors: {'v0': street.last});
    for (var i = 0; i < 3000 && !walkers.isInside('v0'); i++) {
      walkers.tick(0.1);
    }
    expect(walkers.isInside('v0'), isTrue);
    walkers.sync({'v0': street.first}, street);
    expect(walkers.isInside('v0'), isFalse);
  });

  test('a wish from someone with a home pays a little more', () {
    const v = Villager(id: 'v0', name: 'Pip', cell: 5);
    const g = WishGranted(
        villager: v, wish: Wish.length(4), word: 'WELL', becameBestFriend: false);
    expect(g.withHome(HomeKind.manor.wishBonus).coins, g.coins + 3);
    expect(g.withHome(0).coins, g.coins);
  });

  test('homes paid for are kept in the save, and absent on older ones', () {
    VillageSaveData save(List<int>? paid) => VillageSaveData(
        boardCells: const [null], rackCells: const [], pool: const [], dealtLetters: const [], lastCashedOutScore: 0, homesPaid: paid);
    expect(VillageSaveData.fromJson(save(const [2, 1, 0, 0, 0]).toJson()).homesPaid, [2, 1, 0, 0, 0]);
    expect(VillageSaveData.fromJson(save(null).toJson()).homesPaid, isNull);
    expect(save(const [1, 0, 0, 0, 0]).copyWith(villagers: const VillagerBook()).homesPaid, [1, 0, 0, 0, 0]);
  });

  testWidgets('an old village finds its home once: coins, the moment, its card', (tester) async {
    final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
    lay(440, 250, ['TO', 'ON']).forEach((i, l) => board[i] = l);
    SharedPreferences.setMockInitialValues({
      'homeIntroSeen': true,
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: board,
        rackCells: List.filled(10, 'E'),
        pool: List.filled(50, 'E'),
        dealtLetters: const ['T', 'O', 'O', 'N'],
        lastCashedOutScore: 0,
        planetSlot: 0,
        tidiedLoose: true,
        joinRule: true,
      ).toJson()),
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    Future<void> open() async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [wordCheckProvider.overrideWithValue((w) async => {'TO', 'ON'}.contains(w))],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-my-village')));
      await tester.pumpAndSettle();
    }

    await open();
    final ref = ProviderScope.containerOf(tester.element(find.byType(GlobeView)));
    expect(find.text('A home grew!'), findsOneWidget);
    expect(ref.read(portfolioProvider).currency, 10);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    // Back in Words, the block wears its edge.
    expect(find.byType(HomeEdge), findsNWidgets(4));

    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    final p = tester
        .widgetList<CustomPaint>(find.descendant(of: find.byType(GlobeView), matching: find.byType(CustomPaint)))
        .map((w) => w.painter)
        .whereType<GlobePainter>()
        .first;
    final proj = GlobeProjection(
        size: tester.getSize(find.byType(GlobeView)), centerLon: p.centerLon, centerLat: p.centerLat, zoom: p.zoom, closeUp: true);
    final v = p.villages.first;
    await tester.tapAt(HomeHouse.of(proj, v, blockHomesOf(v).single)!.outline.getBounds().center);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-card')), findsOneWidget);
    expect(find.text('The lamps are lit. Nobody lives here yet.'), findsOneWidget);
    await tester.tap(find.text('All homes'));
    await tester.pumpAndSettle();
    expect(find.byType(HomesPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The next visit: no second moment, no second coins.
    await open();
    expect(find.text('A home grew!'), findsNothing);
    final again = ProviderScope.containerOf(tester.element(find.byType(HomeEdge).first));
    expect(again.read(portfolioProvider).currency, 10);
  });
}
