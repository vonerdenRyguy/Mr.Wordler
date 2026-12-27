import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The roads in every region, in every look: build/shots/road-*.png
const _crowd = [
  '   GREET   ',
  '   A  KILL ',
  'LURE  N    ',
  ' A GLOB    ',
  ' M LATE    ',
  '   EREROCK ',
  '   W  R    ',
  ' NIECE     ',
  '   A       ',
  '   MAIN    ',
  'HORSE      ',
];
// The corner of a real village where buildings used to cover words.
const _brocc = [
  '            NAME  ',
  '              A   ',
  '            WELL  ',
  '               A  ',
  '      GREET    D  ',
  ' HUT   M  HIVES   ',
  '  N    A  O    S  ',
  '  I  QUERY  DOCK  ',
  'BOAT U   E    I   ',
  '     E SHELL NIECE',
  '   TEN  O    A    ',
];
const _village = [
  '          W           ',
  '  F    S  E           ',
  ' BARN  H  L    GARDEN ',
  '  R HOUSE LANE A      ',
  '  M    L       T VANS ',
  '   TOP LODGE   E ARENA',
  '   ON    O       NETS ',
  '   E     CABIN     D  ',
  '        BKE   CARE    ',
  '  TAB   O     AREA    ',
  '  ONES  A     REAR    ',
  '     HUT      EARS    ',
];

void main() {
  setUpAll(loadAppFonts);
  testWidgets('town', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      Future<void> shot(String name, List<GlobeVillage> villages, double row, double col, double zoom,
          {bool closeUp = true, double? lat, int fog = 160}) async {
        final s = boardToSphere(row, col);
        final rec = ui.PictureRecorder();
        GlobePainter(
          centerLon: s.lon,
          centerLat: lat ?? s.lat,
          rollBase: closeUp ? harborRollNear(s.lon) : 0,
          zoom: zoom,
          villages: villages,
          takenSlots: {0, 1, 2, 3, 4, 5, 6, 7},
          emptyHarbors: {for (var i = 0; i < 8; i++) if (!villages.any((v) => v.slot == i)) i},
          isHushed: (r, c, _) => (Offset(r.toDouble(), c.toDouble()) - Offset(row, col)).distance > (fog > 40 ? 40 : fog),
          closeUp: closeUp,
          art: GlobeArt.loaded,
        ).paint(Canvas(rec)..scale(2), const Size(411, 780));
        final image = await rec.endRecording().toImage(822, 1560);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/road-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      }

      GlobeVillage village(int slot, String name, int row, int col, List<String> rows) {
        final letters = <int, String>{
          for (var r = 0; r < rows.length; r++)
            for (var c = 0; c < rows[r].length; c++)
              if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
        };
        // Every building word, whatever its region, to see them all.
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

      {
        for (final (n, row) in const [('shore', 440), ('meadow', 425), ('woods', 390), ('river', 356), ('hills', 345), ('mtn', 310), ('cloud', 275)]) {
          final up = village(0, n, row, 239, _village);
          await shot('$n-far', [up], row + 6, 250, kCloseUpMaxZoom * .2);
          await shot(n, [up], row + 6, 250, kCloseUpMaxZoom * .75);
        }
      }
      for (final (n, row) in const [('shore', 450), ('meadow', 428)]) {
        await shot('corner-$n', [village(0, n, row, 241, _brocc)], row + 6, 250, kCloseUpMaxZoom * .6);
      }
      for (final (n, row) in const [('shore', 452), ('meadow', 430), ('woods', 390)]) {
        await shot('crowd-$n', [village(0, n, row, 245, _crowd)], row + 6, 250, kCloseUpMaxZoom * .55);
      }
    });
  });
}

const _words = {
  'WELL', 'FARM', 'BARN', 'HOUSE', 'GARDEN', 'SHELL', 'LODGE', 'CABIN', 'DOCK', 'BOAT', 'HUT', //
};
