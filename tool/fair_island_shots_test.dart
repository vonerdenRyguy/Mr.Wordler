import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_island.dart';
import 'package:namer_app/fair/fair_scenes.dart';
import 'package:namer_app/ui/tokens.dart';
import '../test/widget_test.dart' show loadAppFonts;

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/shots').createSync(recursive: true);
    File('build/shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('island and scenes', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 891 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildWordlerTheme(),
      home: Scaffold(
        body: RepaintBoundary(
          key: key,
          child: FairIsland(
            prizesUsed: 1,
            prizesPerDay: 3,
            cards: [
              FairCard(
                  id: 'tug',
                  title: 'Tug of Words',
                  line: 'Race the clock: your words pull the rope.',
                  picture: 'trophy',
                  color: WColors.coralTint,
                  waiting: 1,
                  onPlay: () {},
                  onTap: () {}),
              FairCard(
                  id: 'skelter',
                  title: 'Helter Skelter',
                  line: 'BARN to COIN, 3 steps to go. Your turn!',
                  picture: 'ladder',
                  color: WColors.leafTint,
                  onPlay: () {},
                  onTap: () {}),
            ],
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(FairIsland));
      await precacheImage(const AssetImage(kFairPicture), ctx);
      for (final p in ['trophy', 'ladder']) {
        // ignore: use_build_context_synchronously
        await precacheImage(AssetImage('assets/fair/pictures/$p.png'), ctx);
      }
    });
    await tester.pumpAndSettle();
    await _shot(tester, key, 'fair-island');

    final k2 = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildWordlerTheme(),
      home: Scaffold(
        body: RepaintBoundary(
          key: k2,
          child: Column(children: [
            for (final s in FairScene.values)
              SizedBox(height: 200, width: 411, child: FairSceneView(scene: s)),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await _shot(tester, k2, 'fair-scenes');

    final k3 = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildWordlerTheme(),
      home: Scaffold(
        backgroundColor: Colors.blueGrey,
        body: RepaintBoundary(
          key: k3,
          child: const Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: WColors.card,
              child: FairGameSheet(
                title: 'Tug of Words',
                howTo: ['You both get the same 7 letters.', 'Spell words before the clock runs out; each pulls the rope.', 'Most pulls wins.'],
                prize: 'Finish for 10 coins (5 with Mr. W). 3 prizes a day.',
                status: 'Race the clock: your words pull the rope.',
                actions: [Text('Start a match button')],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await _shot(tester, k3, 'fair-sheet');
  });
}
