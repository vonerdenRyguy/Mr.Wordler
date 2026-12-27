// Every special building on its own word in its own region, up close:
// build/shots/sp-<word>.png, and a harbor with a DOCK, a HUT, a SHELL and a BOAT.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/letterra/waves.dart';
import 'package:namer_app/village/magic_word.dart';

import '../test/widget_test.dart' show loadAppFonts;

GlobeVillage _lay(int row, int col, List<String> rows) {
  final letters = {
    for (var r = 0; r < rows.length; r++)
      for (var c = 0; c < rows[r].length; c++)
        if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
  };
  final runs = magicRunsOn(letters);
  return GlobeVillage(slot: 0, name: 'Me', letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word]);
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('special buildings', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      Future<void> shot(String name, GlobeVillage v, double zoom, Offset mid, Size size) async {
        final town = TinyTown.of(v), life = TownLife(town, [const TownFolk(id: 'v2', name: 'B')]);
        for (var t = 0.0; t < 6; t += 1 / 60) {
          life.tick(1 / 60);
        }
        final s = boardToSphere(mid.dy, mid.dx);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)
          ..scale(2)
          ..clipRect(Offset.zero & size);
        final proj = GlobeProjection(
            size: size, centerLon: s.lon, centerLat: s.lat, zoom: zoom, rollBase: harborRollNear(s.lon), closeUp: true);
        final near = proj.cellPixels >= kTownAlive;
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
          liveTowns: near,
          art: GlobeArt.loaded,
        ).paint(canvas, size);
        if (near) paintWaves(canvas, size, proj, [v], 6);
        if (near) paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v], lives: {0: life}, time: 6);
        final image = await rec.endRecording().toImage(size.width.round() * 2, size.height.round() * 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/sp-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      }

      const deep = {
        Band.sunnyShore: 212, Band.meadow: 187, Band.whisperWoods: 143, Band.ribbonRiver: 118, Band.ruinHills: 98, //
        Band.echoMountains: 58, Band.cloudCap: 24,
      };
      for (final w in kMagicWords) {
        final row = 250 + deep[w.band]!, n = w.word.length;
        final v = _lay(row - 2, 250 - n ~/ 2 - 3, ['   ${w.word[0] == 'S' ? 'A' : 'S'}', '   ${'O'}', '   ${w.word}', '   T', '   E', 'STONEPATH']);
        await shot(w.word.toLowerCase(), v, kTownZoom * 1.0, Offset(250.5, row - 0.5), const Size(320, 300));
      }
      await shot('lantern-far', _lay(452, 246, ['CAT']), 1.0, const Offset(250.5, 330), const Size(411, 620));
      await shot('lantern-near', _lay(452, 246, ['CAT']), 3.0, const Offset(250.5, 262), const Size(411, 620));
      final harbor = _lay(455, 238, [
        '     G      C           ',
        ' MAIL O     RAIN        ',
        ' A    BOAT  A   E       ',
        ' N    L     B  TREE     ',
        '    SHELL  HUT  D       ',
        '    A      O     DOCK   ',
        '    FERRY  WAVE  O      ',
        '    E        A   TENT   ',
      ]);
      final town = TinyTown.of(harbor);
      for (final (i, z) in [1.0, 4.0, kStreetZoom * 0.8, kTownZoom * 0.6].indexed) {
        await shot('harbor$i', harbor, z, i == 0 ? const Offset(250.5, 440) : i < 3 ? town.middle + town.front * 6 : town.things.firstWhere((t) => t.pic == 'dock').far, const Size(411, 620));
      }
    });
  });
}
