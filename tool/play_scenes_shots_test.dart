// Pictures of Tug of Words' rope and Word Bridge's river, to build/shots:
// flutter test tool/play_scenes_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/play_scenes.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/ui/chunky_card.dart';
import 'package:namer_app/ui/tokens.dart';

import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  testWidgets('rope and river', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2000)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const ana = Player(id: 'a', name: 'Ana', colorIndex: 2), ben = Player(id: 'b', name: 'Ben', colorIndex: 1);
    await tester.pumpWidget(MaterialApp(
      theme: buildWordlerTheme(),
      home: RepaintBoundary(
        key: const ValueKey('all'),
        child: Scaffold(
          backgroundColor: WColors.skyTint,
          body: ListView(padding: const EdgeInsets.all(12), children: [
            for (final p in [0, 3, -4]) ...[
              ChunkyCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TugRopeScene(position: p, goal: 4, them: ben, me: ana),
              ])),
              const SizedBox(height: 10),
            ],
            RiverScene(
              length: 5,
              left: ana,
              right: ben,
              plank: (i, side) => i < 3
                  ? LetterTile(letter: 'BRI'[i], faceColor: i == 1 ? ben.color : ana.color)
                  : Container(color: const Color(0x77FFFFFF)),
            ),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
      final png = await (await box.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/play-scenes.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    expect(tester.takeException(), isNull);
  });
}
