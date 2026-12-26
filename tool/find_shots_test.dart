// Pictures of what waits to be found, to build/shots/find-*.png (not in the suite).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/find_scene.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';

import '../test/big_test_village.dart';
import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  testWidgets('finds', (tester) async {
    await tester.runAsync(GlobeArt.load);
    tester.view.physicalSize = const Size(411, 620);
    tester.view.devicePixelRatio = 1;
    final map = IslandMap.letterra(seed: 3, slot: 0);
    final marks = [
      for (final (i, sp) in map.specials.indexed)
        GroundMark(sp.cell, Colors.amber,
            seen: i.isEven, find: findScene(sp, map.bandAtIndex(sp.cell), 0)),
    ];
    final letters = closeUpTestLetters();
    final key = GlobalKey();
    var n = 0;
    final seen = <String>{};
    for (final m in marks) {
      if (!seen.add(m.find!.pic)) continue;
      for (final (z, glow) in [(1.0, true), (9.0, true), (40.0, false)]) {
        if (z != 40 && !const {'ruin_sight', 'stuck_hole', 'stuck_bramble', 'find_chest'}.contains(m.find!.pic)) continue;
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            home: GlobeView(
              key: ValueKey(n++),
              villages: [GlobeVillage(slot: 0, name: 'Me', letters: letters, mine: true)],
              takenSlots: const {0},
              focusSlot: 0,
              isHushed: (_, __, ___) => false,
              closeUp: true,
              alwaysPan: true,
              reduceMotion: true,
              initialCell: m.cell,
              initialZoom: z,
              marks: marks,
              glowCells: [if (glow) m.cell],
              onGlowTap: (_) {},
              onStreetTap: (_) {},
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/find-${m.find!.pic}-${z.round()}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }
    debugPrint('$seen $kPlanetBoard');
  });
}
