import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';

import '../test/big_test_village.dart';
import '../test/widget_test.dart' show loadAppFonts;

// spec-41: the close-up of a village on each of the 8 harbors, laid the way
// moveToHarbor turns a village (not in the normal suite). build/shots/uw-N.png
void main() {
  setUpAll(loadAppFonts);
  testWidgets('all eight harbors', (tester) async {
    await tester.runAsync(GlobeArt.load);
    final base = closeUpTestLetters();
    final h0 = harborCell(0);
    for (var slot = 0; slot < 8; slot++) {
      final t = harborTurn(slot);
      final hs = harborCell(slot);
      final letters = <int, String>{};
      base.forEach((i, l) {
        var dr = i ~/ kPlanetBoard - h0 ~/ kPlanetBoard, dc = i % kPlanetBoard - h0 % kPlanetBoard;
        for (var k = 0; k < t; k++) {
          final nr = -dc;
          dc = dr;
          dr = nr;
        }
        letters[(hs ~/ kPlanetBoard + dr) * kPlanetBoard + hs % kPlanetBoard + dc] = l;
      });
      final runs = magicRunsOn(letters, turn: t);
      final village = GlobeVillage(slot: slot, name: 'H$slot', letters: letters, buildingRuns: runs, mine: false);
      // Look at the middle of the village.
      final rows = letters.keys.map((i) => i ~/ kPlanetBoard), cols = letters.keys.map((i) => i % kPlanetBoard);
      final mr = (rows.reduce((a, b) => a < b ? a : b) + rows.reduce((a, b) => a > b ? a : b)) / 2;
      final mc = (cols.reduce((a, b) => a < b ? a : b) + cols.reduce((a, b) => a > b ? a : b)) / 2;
      final s = boardToSphere(mr, mc);
      await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..scale(2);
        GlobePainter(
          centerLon: s.lon,
          centerLat: s.lat,
          zoom: 9,
          villages: [village],
          takenSlots: {slot},
          isHushed: (r, c, _) => false,
          showTags: false,
          closeUp: true,
          rollBase: harborRollNear(s.lon),
          art: GlobeArt.loaded,
        ).paint(canvas, const Size(411, 891));
        final bytes = await (await rec.endRecording().toImage(822, 1782)).toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/uw-$slot.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  });
}
