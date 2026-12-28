import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Pictures of the Me tab's map, to build/shots/me-*.png:
//   flutter test tool/me_map_shots_test.dart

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

/// The icons, which tests draw as empty squares otherwise.
Future<void> loadIcons() async {
  var dir = File(Platform.resolvedExecutable).parent;
  File font() => File('${dir.path}/material_fonts/materialicons-regular.otf');
  while (!font().existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
    if (Directory('${dir.path}/artifacts').existsSync()) dir = Directory('${dir.path}/artifacts');
  }
  if (!font().existsSync()) return;
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(font().readAsBytesSync().buffer)))).load();
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    PeopleArt.enabled = true;
  });
  const phone = Size(411, 891);
  for (final (name, saved, size, text, act) in [
    ('new', false, phone, 1.15, null),
    ('climb', true, phone, 1.15, null),
    ('next', true, phone, 1.15, '1'),
    ('later', true, phone, 1.15, '2'),
    ('lantern', true, phone, 1.15, '5'),
    ('before', true, phone, 1.15, '-1'),
    ('turning', true, phone, 1.15, 'half'),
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
      final steps = int.tryParse(act ?? '');
      for (var i = 0; i < (steps ?? 0).abs(); i++) {
        await tester.tap(find.byKey(ValueKey(steps! > 0 ? 'map-on' : 'map-back')));
        await tester.pumpAndSettle();
      }
      if (act == 'half') {
        final finger = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('map-swipe'))));
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(-24, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      if (act != null && act.startsWith('island')) {
        await tester.tapAt(tester.getCenter(find.byKey(ValueKey(act))) + const Offset(-60, 30));
      } else if (act != null && steps == null && act.contains('-')) {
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
