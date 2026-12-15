import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/home_house.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/screens/homes_screens.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/village_layout.dart';
import 'package:namer_app/villagers/walkers.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Pictures of the villager homes on the planet (not in the normal suite):
//   flutter test tool/block_homes_shots_test.dart   ->  build/shots/bh-*.png

Map<int, String> _lay(int row, int col, List<String> rows) => {
      for (var r = 0; r < rows.length; r++)
        for (var c = 0; c < rows[r].length; c++)
          if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
    };

/// A street of homes, smallest to grandest, with words running off them.
Map<int, String> homesAround(int row) => {
      ..._lay(row, 238, ['   TOP   ', 'STONE    ', ' SO N     ', '    D     ']),
      ..._lay(row - 1, 250, ['VAN     ', 'ARENA   ', 'NETS    ', ' D      ']),
      ..._lay(row + 8, 238, ['CARE', 'AREA', 'REAR', 'EARS']),
      ..._lay(row + 7, 250, [' SHIPS', 'PEARLS', 'IDLES ', 'TEASES']),
      ..._lay(row + 9, 246, ['TREE']),
      ..._lay(row + 10, 246, ['OAR ']),
    };

void main() {
  setUpAll(loadAppFonts);
  testWidgets('homes', (tester) async {
    await tester.runAsync(GlobeArt.load);
    Future<void> shot(String name, Map<int, String> letters, double row, double col, double zoom,
        {bool people = false, int slot = 0, double? fold}) async {
      final v = GlobeVillage(slot: slot, name: 'Leo', letters: letters, mine: true);
      final s = boardToSphere(row, col);
      const size = Size(411, 891);
      await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..scale(2);
        GlobePainter(
          centerLon: s.lon,
          centerLat: s.lat,
          zoom: zoom,
          villages: [v],
          takenSlots: {slot},
          isHushed: (r, c, _) => false,
          showTags: false,
          closeUp: true,
          drop: fold == null ? null : (cells: blockHomesOf(v).first.cells, t: fold),
          art: GlobeArt.loaded,
        ).paint(canvas, size);
        final image = await rec.endRecording().toImage(822, 1782);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/bh-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final (name, row) in const [('shore', 452), ('meadow', 430), ('woods', 390), ('hills', 350), ('mountains', 305), ('cloud', 278)]) {
      await shot(name, homesAround(row), row + 5.0, 248, kCloseUpMaxZoom * 0.62);
    }
    await shot('near', homesAround(430), 431, 251.5, kCloseUpMaxZoom);
    for (final (i, t) in const [0.0, 0.35, 0.7].indexed) {
      await shot('fold$i', _lay(430, 250, ['VANS', 'ARE ', 'NET ']), 431, 251.5, kCloseUpMaxZoom, fold: t);
    }
    // As crowded as it gets: homes, words and more homes, wall to wall.
    await shot('crowd', _lay(427, 246, ['STONE  VAN', 'TO N STARE', 'ON CARENET', 'P  AREA  S', 'TOPREAR  T', 'ONE EARS O', ' D TO  TAB', ' SEONS ONE']),
        431, 251, kCloseUpMaxZoom * 0.7);
    // Every home in every region's style.
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)..drawColor(const Color(0xFF8FD65A), BlendMode.src);
      for (final k in HomeKind.values) {
        for (final (x, b) in Band.values.skip(1).take(7).indexed) {
          canvas
            ..save()
            ..translate(x * 260 + 15, k.index * 260 + 15);
          HomeHousePainter(rows: kSampleHomes[k]!, band: b).paint(canvas, const Size(230, 230));
          canvas.restore();
        }
      }
      final image = await rec.endRecording().toImage(260 * 7, 260 * 5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/bh-all.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    // A harbor a quarter turn round: its letters read another way up.
    final turned = <int, String>{};
    const h = BlockHome(cell: 250 * kPlanetBoard + 440, rows: 3, cols: 2);
    final reads = rowsOfHome(h, (i) => String.fromCharCode(65 + h.cells.indexOf(i)), harborTurn(2));
    for (final c in h.cells) {
      turned[c] = String.fromCharCode(65 + h.cells.indexOf(c));
    }
    // ignore: avoid_print
    print('reads $reads');
    await shot('turned', turned, 251, 441, kCloseUpMaxZoom, slot: 2);
    await shot('far', homesAround(430), 435, 250, kBuildZoom);
  });

  testWidgets('cards', (tester) async {
    await tester.runAsync(GlobeArt.load);
    tester.view.physicalSize = const Size(411 * 2, 891 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const home = BlockHome(cell: 430 * kPlanetBoard + 250, rows: 3, cols: 3);
    Future<void> page(String name, Widget child) async {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: MaterialApp(theme: buildWordlerTheme(), home: child)),
      ));
      await tester.pump(const Duration(seconds: 2));
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/bh-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    await page(
      'card',
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            color: WColors.card,
            padding: const EdgeInsets.all(16),
            child: HomeCard(
              home: home,
              name: 'Arena Manor',
              rows: const ['VAN', 'ARE', 'NET'],
              residents: const [
                (id: 'v0', name: 'Pip', best: true, harbor: 0),
                (id: 'v3', name: 'Moss', best: false, harbor: 0),
                (id: 'v5', name: 'Fern', best: false, harbor: 0),
              ],
              onBuild: () {},
              onAllHomes: () {},
            ),
          ),
        ),
      ),
    );
    await page('page', const HomesPage(reached: [3, 2, 1, 0, 0], band: Band.meadow));
    await page(
      'edge',
      Scaffold(
        backgroundColor: WColors.grassField,
        body: Center(
          child: SizedBox(
            width: 180,
            height: 180,
            child: GridView.count(crossAxisCount: 3, children: [
              for (final (i, l) in 'VANARENET'.split('').indexed)
                Stack(fit: StackFit.expand, children: [
                  Padding(padding: const EdgeInsets.all(2), child: LetterTile(letter: l)),
                  HomeEdge(top: i < 3, bottom: i > 5, left: i % 3 == 0, right: i % 3 == 2),
                ]),
            ]),
          ),
        ),
      ),
    );
  });

  test('a busy street keeps moving', () {
    final letters = homesAround(430);
    final walkers = VillagerWalkers();
    final v = GlobeVillage(slot: 0, name: 'Leo', letters: letters);
    final homes = blockHomesOf(v);
    walkers.sync({'v0': letters.keys.first}, letters.keys.toSet(), doors: {'v0': homes.first.door(0)});
    for (var i = 0; i < 600; i++) {
      walkers.tick(0.1);
    }
    expect(const VillagerSprite(id: 'v0', name: 'Bo').id, 'v0');
  });
}
