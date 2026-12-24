// Renders the village's Words screen: flutter test tool/village_words_shots_test.dart
// -> build/shots/words-*.png
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/home_test_helpers.dart';
import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  for (final (name, size, text, inset) in [
    ('phone', const Size(411, 891), 1.15, 24.0),
    ('new', const Size(411, 891), 1.15, 24.0),
    ('small', const Size(360, 640), 1.0, 0.0),
    ('big-text', const Size(411, 891), 1.75, 24.0),
    ('tablet', const Size(800, 1200), 1.0, 0.0),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.view.padding = FakeViewPadding(top: 48, bottom: inset * 2);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
      final home = harborCell(0);
      for (var i = 0; i < 3; i++) {
        board[home + i] = 'HUT'[i];
      }
      final save = VillageSaveData(
        boardCells: board,
        rackCells: 'BOATSEINRL'.split(''),
        pool: List.filled(200, 'A'),
        dealtLetters: const [],
        lastCashedOutScore: 0,
        discoveredWords: const {'HUT'},
        standing: const {'HUT'},
        cleared: FogMap.empty().clearAround([home], radius: 12).toBase64(),
        tidiedLoose: true,
        joinRule: true,
        starDone: true,
      );
      SharedPreferences.setMockInitialValues(
          {if (name != 'new') 'infiniteEstateVillageSave': jsonEncode(save.toJson())});
      await skipHomeIntro();
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [wordCheckProvider.overrideWithValue((w) async => w.toUpperCase() == 'HUT')],
          child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-my-village')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/words-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
