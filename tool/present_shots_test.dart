import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/letterra/waves.dart';
import 'package:namer_app/screens/present_widgets.dart';
import 'package:namer_app/villagers/presents.dart';
import 'package:namer_app/village/magic_word.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Presents in the town and popping open: build/shots/present-*.png
const _rows = ['GARDEN', '   E  ', ' HUT  ', '      ', ' WELL '];
final _words = {for (final w in kMagicWords) w.word};

GlobeVillage _lay(int row, int col) {
  final letters = <int, String>{
    for (var r = 0; r < _rows.length; r++)
      for (var c = 0; c < _rows[r].length; c++)
        if (_rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: _rows[r][c],
  };
  final runs = <({String word, List<int> cells})>[];
  for (final step in [1, kPlanetBoard]) {
    for (final c in letters.keys) {
      if (letters.containsKey(c - step)) continue;
      final cells = [for (var i = c; letters.containsKey(i); i += step) i];
      final word = cells.map((i) => letters[i]).join();
      if (_words.contains(word)) runs.add((word: word, cells: cells));
    }
  }
  return GlobeVillage(slot: 0, name: 'Brocc', letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word]);
}

Future<ui.Image> _png(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

Future<void> _save(ui.Image image, String name) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File('build/shots/present-$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('presents in the town', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      const size = Size(411, 860);
      final v = _lay(440, 245), town = TinyTown.of(v);
      final hut = town.things.indexWhere((t) => t.pic == 'hut');
      final garden = town.things.indexWhere((t) => t.pic == 'garden');
      final present = await _png(kPresentAsset), lantern = await _png(Keepsake.lantern.asset), pot = await _png(Keepsake.pot.asset);
      final bench = await _png(Keepsake.bench.asset);
      for (final (name, zoom) in [('near', kTownZoom * 0.7), ('street', kStreetZoom)]) {
        final mid = town.things[hut].far - town.front * 2;
        final s = boardToSphere(mid.dy, mid.dx);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..scale(2);
        final proj = GlobeProjection(
            size: size, centerLon: s.lon, centerLat: s.lat, zoom: zoom, rollBase: harborRollNear(s.lon), closeUp: true);
        final life = TownLife(town, [TownFolk(id: 'v1', name: 'Pip', harbor: 0)]);
        for (var t = 0.0; t < 8; t += 1 / 60) {
          life.tick(1 / 60);
        }
        GlobePainter(
          centerLon: s.lon,
          centerLat: s.lat,
          rollBase: harborRollNear(s.lon),
          zoom: zoom,
          villages: [v],
          takenSlots: kAllHarbors,
          emptyHarbors: kAllHarbors.difference({0}),
          isHushed: (r, c, _) => false,
          closeUp: true,
          liveTowns: true,
          art: GlobeArt.loaded,
        ).paint(canvas, size);
        paintWaves(canvas, size, proj, [v], 3);
        paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v], lives: {0: life}, time: 8);
        void put(ui.Image img, int thing, int spot) {
          final r = giftRect(proj, size, town, thing, spot);
          if (r == null) return;
          final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
          final fit = applyBoxFit(BoxFit.contain, src.size, r.size).destination;
          canvas.drawImageRect(img, src, Alignment.center.inscribe(fit, r), Paint()..filterQuality = FilterQuality.medium);
        }

        put(present, hut, 0);
        put(lantern, hut, 1);
        put(pot, garden, 0);
        put(bench, garden, 1);
        await _save(await rec.endRecording().toImage(822, 1720), name);
      }
    });
  });

  testWidgets('a present popping open', (tester) async {
    final p = pickPresent(1, 'v1', 'HUT', DateTime(2026), keepsakeRoom: false);
    final key = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFFFF6E0),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: Container(
                color: const Color(0xFFFFF6E0),
                width: 300,
                height: 220,
                alignment: Alignment.center,
                child: SizedBox(
                  height: 170,
                  child: PresentPop(item: presentItemPicture(p)),
                ),
              ),
            ),
          ),
        ),
      ));
      await precacheImage(const AssetImage(kPresentAsset), tester.element(find.byType(PresentPop)));
    });
    for (final (i, ms) in [0, 250, 600, 820, 1000, 1300, 1900].indexed) {
      if (i > 0) await tester.pump(Duration(milliseconds: ms - [0, 250, 600, 820, 1000, 1300, 1900][i - 1]));
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await _save(await b.toImage(pixelRatio: 2), 'pop$i');
      });
    }
  });
}
