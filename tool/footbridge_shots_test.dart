// Renders footbridges on the planet to build/shots/fb-*.png (not in the suite).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/footbridge.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';

void main() {
  int c(int r, int col) => r * kPlanetBoard + col;
  final letters = <int, String>{
    for (var i = 0; i < 4; i++) c(kLanternRow + kHarborDistance - 6, 248 + i): 'WELL'[i],
  };
  final spot = footbridgeSpot(0, 0);
  final river = footbridgeCell((spot.from + spot.to) / 2, spot.angle);

  Future<void> shot(WidgetTester tester, String name, double zoom, {int? cell, int focus = 0}) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(411, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RepaintBoundary(
          key: key,
          child: GlobeView(
            villages: [
              GlobeVillage(slot: 0, name: 'Me', buildings: const ['WELL'], letters: letters, footbridges: 3),
              const GlobeVillage(slot: 4, name: 'Nana', footbridges: 1),
            ],
            takenSlots: const {0, 4},
            focusSlot: focus,
            initialZoom: zoom,
            initialCell: cell,
            isHushed: (r, col, lon) => false,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('shots', (tester) async {
    await tester.runAsync(GlobeArt.load);
    await shot(tester, 'fb-1-planet', 1);
    await shot(tester, 'fb-2-river', 2.5, cell: river);
    await shot(tester, 'fb-3-close', 4.5, cell: river);
    // spec-22 D: an empty harbor under its mist.
    await shot(tester, 'fb-4-empty-harbor', 2.2, focus: 2);
  });
}
