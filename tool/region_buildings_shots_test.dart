// Pictures of spec-22 E's cards and Journal, to build/shots/e-*.png (not in
// the suite): `flutter test tool/region_buildings_shots_test.dart`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/village/discovery_journal_view.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/village_cards.dart';

import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, String name, Widget child, {double height = 891}) async {
    await tester.runAsync(GlobeArt.load);
    tester.view.physicalSize = Size(411, height);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildWordlerTheme(),
      home: RepaintBoundary(
        key: key,
        child: Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: child))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/e-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  for (final word in ['CABIN', 'CASTLE', 'IGLOO']) {
    testWidgets('card $word', (tester) async {
      await shoot(
        tester,
        'card-${word.toLowerCase()}',
        BuildingCard(def: magicWordFor(word)!, cardImagePath: null, loadDefinition: (_) async => null),
        height: 420,
      );
    });
  }

  testWidgets('journal', (tester) async {
    await shoot(
      tester,
      'journal',
      DiscoveryJournalView(
        rackCells: const [],
        discoveredWords: const {'HUT', 'WELL', 'FARM', 'BARN'},
        regionsReached: const {0, 1, 2},
      ),
      height: 1800,
    );
  });
}
