import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/letterra/waves.dart';
import 'package:namer_app/village/magic_word.dart';
import '../test/widget_test.dart' show loadAppFonts;

const _village = [
  '        S         K       ',
  '  TRAIN T         I       ',
  '      E O    PLANTS       ',
  '      STONE      E        ',
  '  F   T  A    W  E  P     ',
  ' BARN    S    E  D  L     ',
  '  R  HOUSE    L  SPOON    ',
  '  MAT        BLUE   W     ',
  '    R            GARDEN   ',
  '  LEAVES  CARE   R        ',
  '      H   AREA   A        ',
  '      E   REAR   SAIL     ',
  '      LANES      S  O     ',
  '  HUT L   TAB       D     ',
  '  A    BOAT         GATE  ',
  '  TIDE    E          O    ',
  '             DOCK    P    ',
];
final _words = {for (final w in kMagicWords) w.word};
// The planet from far off to up close (spec-42): build/shots/far-*.png
GlobeVillage _lay(int slot, String name, int row, int col, List<String> rows) {
  final letters = <int, String>{
    for (var r = 0; r < rows.length; r++)
      for (var c = 0; c < rows[r].length; c++)
        if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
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
  return GlobeVillage(slot: slot, name: name, letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word]);
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('the far view', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      for (final (f, n) in const [('AtkinsonHyperlegible', 'AtkinsonHyperlegible-Bold'), ('LilitaOne', 'LilitaOne-Regular')]) {
        final b = File('assets/fonts/$n.ttf').readAsBytesSync();
        await (FontLoader(f)..addFont(Future.value(ByteData.sublistView(b)))).load();
      }
      final v = _lay(0, 'You', 436, 238, _village);
      final o = _lay(7, 'Max', 385, 88, const ['  WELL ', '   A   ', 'CAT    ', ' N     ', 'HUT    ']);
      const size = Size(390, 845);
      final town = TinyTown.of(v);
      final life = TownLife(town, [for (var i = 0; i < 6; i++) TownFolk(id: 'v$i', name: 'V$i', harbor: 0, best: i == 2)]);
      for (var t = 0.0; t < 9; t += 1 / 60) {
        life.tick(1 / 60);
      }
      Future<void> shot(String name, double zoom, {bool home = false, double up = 0}) async {
        final mid = town.middle;
        final s = boardToSphere(mid.dy, mid.dx);
        final lat = home ? 0.42 : s.lat + up;
        final proj = GlobeProjection(size: size, centerLon: s.lon, centerLat: lat, zoom: zoom, rollBase: home ? 0 : harborRollNear(s.lon), closeUp: !home);
        final near = proj.cellPixels >= kTownAlive;
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..scale(2.5);
        GlobePainter(
          centerLon: s.lon, centerLat: lat, rollBase: home ? 0 : harborRollNear(s.lon), zoom: zoom, villages: [v, o],
          takenSlots: kAllHarbors, emptyHarbors: kAllHarbors.difference({0, 7}),
          isHushed: (r, c, _) => (Offset(c.toDouble(), r.toDouble()) - town.middle).distance > 75 && (Offset(c.toDouble(), r.toDouble()) - const Offset(91, 387)).distance > 40,
          closeUp: !home, liveTowns: near, art: GlobeArt.loaded,
        ).paint(canvas, size);
        if (near) {
          paintWaves(canvas, size, proj, [v, o], 9);
          paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v, o], lives: {0: life}, time: 9);
        }
        // ignore: avoid_print
        print('$name: ${proj.cellPixels.toStringAsFixed(1)} px a square');
        final image = await rec.endRecording().toImage(975, 2113);
        File('build/shots/far-$name.png')..createSync(recursive: true)..writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      }
      await shot('home', 1, home: true);
      await shot('1', 1.0, up: 0.25);
      await shot('2', 2.2, up: 0.05);
      await shot('25', 3.1);
      await shot('3', 4.5);
      await shot('4', 7);
    });
  });
}
