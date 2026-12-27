import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/villager_scenes.dart';

import '../test/town_life_test.dart' show town;
import '../test/widget_test.dart' show loadAppFonts;

// Villager families talking on the planet: build/shots/family-*.png
void main() {
  setUpAll(loadAppFonts);
  testWidgets('families', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      const size = Size(411, 600);
      final v = town(0, 440, 245);
      final people = [
        const TownFolk(id: 'v1', name: 'Pip', partner: 'v2'),
        const TownFolk(id: 'v2', name: 'Moss', partner: 'v1', best: true),
        TownFolk(id: kidId(0, 'v1', 'v2'), name: 'Dot'),
        TownFolk(id: kidId(1, 'v1', 'v2'), name: 'Bo'),
        const TownFolk(id: 'v5', name: 'Fig'),
      ];
      final life = TownLife(TinyTown.of(v), people)
        ..news = TownNews(spelled: const ['CAT', 'HEN', 'PIE', 'APPLE', 'RED', 'BUS', 'LAMP', 'ROSE'], me: 'Sam');
      var shots = 0;
      TownWalker? last;
      for (var t = 0.0; t < 900 && shots < 6; t += 1 / 30) {
        life.tick(1 / 30);
        final pair = life.talking, now = life.talk;
        if (pair == null || now == null || now.t < 0.6 || identical(last, now.who)) continue;
        last = now.who;
        final mid = (pair.$1.at + pair.$2.at) / 2, s = boardToSphere(mid.dy, mid.dx), zoom = kCloseUpMaxZoom * 0.8;
        final proj = GlobeProjection(size: size, centerLon: s.lon, centerLat: s.lat, zoom: zoom, rollBase: harborRollNear(s.lon), closeUp: true);
        final rec = ui.PictureRecorder(), canvas = Canvas(rec)..scale(1.5);
        GlobePainter(
          centerLon: s.lon,
          centerLat: s.lat,
          rollBase: harborRollNear(s.lon),
          zoom: zoom,
          villages: [v],
          takenSlots: kAllHarbors,
          emptyHarbors: kAllHarbors.difference({0}),
          isHushed: (_, __, ___) => false,
          closeUp: true,
          art: GlobeArt.loaded,
          liveTowns: true,
        ).paint(canvas, size);
        paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v], lives: {0: life}, time: t);
        final image = await rec.endRecording().toImage((size.width * 1.5).round(), (size.height * 1.5).round());
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/family-${shots++}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      }
      expect(math.max(shots, 1), shots);
    });
  });
}
