import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/screens/journey_screen.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  testWidgets('journey shot', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(411 * 2, 2600 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final built = {for (final d in buildingsOf(Band.sunnyShore)) d.word, 'WELL', 'FARM'};
    final save = VillageSaveData(
      boardCells: List<String?>.filled(250000, null),
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      discoveredWords: built,
      planetSlot: 0,
    );
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: buildWordlerTheme(), home: RepaintBoundary(key: key, child: JourneyScreen(save: save))),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/journey.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
