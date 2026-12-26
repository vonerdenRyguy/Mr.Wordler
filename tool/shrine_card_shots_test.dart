import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/screens/shrine_card.dart';
import 'package:namer_app/ui/tokens.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The four shrine cards and the letter picker: build/shots/shrine-card-*.png
void main() {
  setUpAll(loadAppFonts);
  testWidgets('cards', (tester) async {
    tester.view
      ..physicalSize = const Size(822, 1000)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(GlobeArt.load);
    final key = GlobalKey();
    Future<void> shot(String name) => tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/shrine-card-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
    for (final k in ShrineKind.values) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(k),
        theme: buildWordlerTheme(),
        home: Align(
          alignment: Alignment.bottomCenter,
          child: RepaintBoundary(
            key: key,
            child: Material(
              color: WColors.card,
              child: Padding(
                padding: const EdgeInsets.all(WSize.gap4),
                child: ShrineCard(
                  kind: k,
                  ready: true,
                  onUse: () {},
                  onLetter: k == ShrineKind.plenty ? (_) {} : null,
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await shot(k.name);
    }
    await tester.tap(find.byKey(const ValueKey('shrine-use')));
    await tester.pump(const Duration(milliseconds: 300));
    await shot('letters');
  });
}
