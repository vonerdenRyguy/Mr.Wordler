import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Pictures of the Me tab's climb, to build/shots/me-*.png:
//   flutter test tool/me_climb_shots_test.dart

String _village() {
  final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
  final open = <int>[];
  for (var i = 0; i < 250000; i++) {
    final b = map.bandAtIndex(i);
    if ((b == Band.sunnyShore || b == Band.meadow || b == Band.whisperWoods) && (i % 500 - 250).abs() < 20 && i > 125000) {
      open.add(i);
    }
  }
  final fog = FogMap.empty().clearCells(open);
  final names = ['Hazel', 'Pip', 'Finn', 'Juno', 'Rusty', 'Bo'];
  final near = [
    for (final band in [Band.sunnyShore, Band.meadow, Band.whisperWoods])
      ...map.villagers.where((v) => map.bandAtIndex(v.cell) == band).take(2),
  ];
  return jsonEncode(VillageSaveData(
    boardCells: List<String?>.filled(250000, null)..[463 * 500 + 250] = 'A',
    rackCells: const [],
    pool: const [],
    dealtLetters: const [],
    lastCashedOutScore: 0,
    planetSlot: 0,
    discoveredWords: const {'HUT', 'DOCK', 'BOAT', 'SHELL', 'WELL', 'FARM', 'BARN', 'HOUSE', 'GARDEN', 'CABIN', 'DEN'},
    cleared: fog.toBase64(),
    villagers: VillagerBook([
      for (final (i, v) in near.indexed) Villager(id: v.id, name: names[i], cell: v.cell, hearts: 5 - i, presentClaimed: i == 0),
    ]),
  ).toJson());
}

void main() {
  setUpAll(loadAppFonts);
  const phone = Size(411, 891);
  for (final (name, saved, size, text, act) in [
    ('new', false, phone, 1.15, null),
    ('climb', true, phone, 1.15, null),
    ('up', true, phone, 1.15, 'up'),
    ('hills', true, phone, 1.15, 'hills'),
    ('down', true, phone, 1.15, 'down'),
    ('whole', true, phone, 1.15, 'pinch'),
    ('list', true, phone, 1.15, 'island-whisperWoods'),
    ('small', true, const Size(360, 640), 1.7, null),
    ('villagers', true, phone, 1.15, 'me-villagers'),
    ('villagers-big', true, const Size(360, 640), 1.7, 'me-villagers'),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({
        SettingsController.homeIntroSeenKey: true,
        'wordLevel': 'wordsmith',
        if (saved) 'infiniteEstateVillageSave': _village(),
      });
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(GlobeArt.load);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp())),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Me').last);
      await tester.pumpAndSettle();
      final list = find.byKey(const ValueKey('climb'));
      if (act == 'up') await tester.drag(list, const Offset(0, 5000));
      if (act == 'hills') await tester.drag(list, const Offset(0, 640));
      if (act == 'down') await tester.drag(list, const Offset(0, -5000));
      if (act == 'pinch') {
        final a = await tester.startGesture(const Offset(200, 300)), b = await tester.startGesture(const Offset(200, 600));
        await a.moveTo(const Offset(200, 400));
        await b.moveTo(const Offset(200, 500));
        await a.up();
        await b.up();
      }
      if (act != null && act.startsWith('island')) {
        await tester.tapAt(tester.getCenter(find.byKey(ValueKey(act))) + const Offset(70, 0));
      } else if (act != null && act.contains('-')) {
        await tester.tap(find.byKey(ValueKey(act)));
      }
      // Pictures decode outside the test's clock.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/me-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
