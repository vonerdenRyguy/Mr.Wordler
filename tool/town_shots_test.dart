import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The town made of letters, from the street to the whole planet:
// build/shots/town-*.png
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
        File('build/shots/town-$name.png')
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

      final v = village(0, 'Brocc', 440, 239, _village);
      final other = [
        const GlobeVillage(slot: 1, name: 'Ryan', buildings: ['WELL', 'BARN', 'GARDEN'], letters: {}),
        const GlobeVillage(slot: 7, name: 'Maya', buildings: ['HUT'], letters: {}),
      ];
      // The four shrines, each beside the word that found it.
      final words = village(0, 'Leo', 440, 236, ['STAR   WIND   SONG   GIFT', '  O      O    O        A ', '  A      T    O        R ']);
      final shrines = GlobeVillage(slot: 0, name: 'Leo', letters: words.letters, shrines: [
        for (final (i, k) in ['sight', 'wind', 'songs', 'plenty'].indexed) (pic: 'shrine_$k', cell: 440 * kPlanetBoard + 237 + i * 7),
      ]);
      await shot('shrines', [shrines], 440, 248, kCloseUpMaxZoom * 0.34);
      await shot('shrines-left', [shrines], 440, 241, kCloseUpMaxZoom * 0.62);
      await shot('shrines-right', [shrines], 440, 255, kCloseUpMaxZoom * 0.62);
      await shot('close1', [v], 444.5, 245, kCloseUpMaxZoom * 0.8);
      await shot('close2', [v], 448, 255, kCloseUpMaxZoom * 0.8);
      for (final (i, z) in const [0.5, 0.2, 0.15, 0.11, 0.07, 0.045].indexed) {
        await shot('far${i + 1}', [v, ...other], 446, 250, kCloseUpMaxZoom * z);
      }
      await shot('planet', [v, ...other], 446, 250, 1, lat: 0.42);
      // The far harbors, read their own way up, and a brand-new village.
      final side = village(2, 'Side', 246, 438, _village), back = village(4, 'Back', 40, 239, _village);
      await shot('side', [side], 250, 446, kCloseUpMaxZoom * 0.07);
      await shot('back', [back], 50, 250, kCloseUpMaxZoom * 0.07);
      await shot('new', [const GlobeVillage(slot: 0, name: 'New', buildings: [], letters: {})], 446, 250, 1, closeUp: false, lat: 0.42);
      await shot('home', [v, ...other], 446, 250, 1, closeUp: false, lat: 0.42);
    });
  });
}

const _words = {
  'WELL', 'FARM', 'BARN', 'HOUSE', 'GARDEN', 'SHELL', 'LODGE', 'CABIN', 'DOCK', 'BOAT', 'HUT', //
};
