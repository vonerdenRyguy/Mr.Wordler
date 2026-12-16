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

/// How long one drawing of the town takes while the planet is dragged.
void main() {
  testWidgets('town paint time', (tester) async {
    await tester.runAsync(GlobeArt.load);
    const size = Size(411, 860);
    final letters = {for (var i = 0; i < 80; i++) (430 + i ~/ 10) * kPlanetBoard + 245 + i % 10: 'A'};
    final v = GlobeVillage(slot: 0, name: 'Leo', letters: letters, buildings: const []);
    final life = TownLife(TinyTown.of(v), [for (var i = 0; i < 6; i++) TownFolk(id: 'v$i', name: 'A')])..tick(0.1);
    for (final detail in GlobeDetail.values) {
      for (final zoom in [kBuildZoom, kStreetZoom, kTownZoom]) {
        final ground = Stopwatch(), town = Stopwatch();
        const n = 40;
        for (var i = -5; i < n; i++) {
          if (i == 0) {
            ground.reset();
            town.reset();
          }
          final s = boardToSphere(434 + i * 0.3, 250 + i * 0.3);
          final canvas = Canvas(ui.PictureRecorder());
          final painter = GlobePainter(
              centerLon: s.lon, centerLat: s.lat, zoom: zoom, villages: [v], takenSlots: kAllHarbors,
              isHushed: (r, c, l) => r < 380, closeUp: true, liveTowns: true, detail: detail, art: GlobeArt.loaded);
          ground.start();
          painter.paint(canvas, size);
          ground.stop();
          final proj = GlobeProjection(size: size, centerLon: s.lon, centerLat: s.lat, zoom: zoom, closeUp: true);
          town.start();
          paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v], lives: {0: life});
          town.stop();
        }
        // ignore: avoid_print
        print('$detail ${zoom.toStringAsFixed(1)}: ground ${(ground.elapsedMicroseconds / n / 1000).toStringAsFixed(2)}, '
            'town ${(town.elapsedMicroseconds / n / 1000).toStringAsFixed(2)} ms');
      }
    }
  });
}
