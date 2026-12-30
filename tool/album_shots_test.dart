import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/screens/villager_album.dart';
import 'package:namer_app/screens/villagers_screens.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/wish.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Pictures of the villagers' page and their moments, to build/shots/album-*.png:
//   flutter test tool/album_shots_test.dart

class _Host implements VillagerHost {
  _Host(this.map, this.book);
  final IslandMap map;
  final ValueNotifier<VillagerBook> book;
  @override
  ValueListenable<VillagerBook> get villagerBook => book;
  @override
  IslandMap get islandMap => map;
  @override
  WordLevel get wordLevel => WordLevel.wordsmith;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    PeopleArt.enabled = true;
  });
  final map = IslandMap.letterra(seed: 7), vs = map.villagers;
  final names = ['Pip', 'Captain Zed', 'Mabel', 'Otto', 'Juniper'];
  final a = vs[3].id, b = vs[4].id;
  final story = TownStory(a: a, b: b, need: kDates, steps: 2, told: 2, on: '2020-01-01');
  final nest = TownStory(a: a, b: b, kid: true, need: 7, steps: 4, told: 4, on: '2020-01-01');
  var book = VillagerBook([
    for (var i = 0; i < 5; i++)
      Villager(
          id: vs[i].id, name: names[i], cell: vs[i].cell, hearts: i, part: i ~/ 2, wish: const Wish.topic('animals')),
  ]).pack(vs[6].id, 'CAT', DateTime(2020)).begin(story);
  final zed = book.byId(a)!, ju = book.byId(b)!;

  for (final (name, size, text, show) in <(String, Size, double, void Function(BuildContext)?)>[
    ('page', const Size(411, 1100), 1.15, null),
    ('card', const Size(411, 891), 1.15, (c) => showVillagerCard(c, _Host(map, ValueNotifier(book)), a)),
    ('card-kid', const Size(411, 891), 1.15, (c) => showVillagerCard(c, _Host(map, ValueNotifier(book.pair(a, b, DateTime(2026)))), a)),
    ('card-small', const Size(360, 640), 1.7, (c) => showVillagerCard(c, _Host(map, ValueNotifier(book)), vs[2].id)),
    ('rename', const Size(411, 891), 1.15, (c) => showRenameVillager(c, book.byId(vs[2].id)!, canTurn: true)),
    ('naming', const Size(411, 891), 1.15, (c) => showDialog<String>(context: c, builder: (_) => NameVillagerDialog(villager: book.byId(vs[2].id)!, choices: const ['Mabel', 'Rosie', 'Nova', 'Ivy']))),
    ('packing', const Size(411, 891), 1.15, (c) => showPacking(c, vs[6].id, 'CAT')),
    ('heart', const Size(411, 891), 1.15, (c) => showNewHeart(c, zed)),
    ('ask', const Size(411, 891), 1.15, (c) => showStoryStart(c, zed, ju, story)),
    ('date', const Size(411, 891), 1.15, (c) => showStoryStep(c, zed, ju, story)),
    ('ask-kid', const Size(411, 891), 1.15, (c) => showStoryStart(c, zed, ju, nest, home: 'cottage')),
    ('nest', const Size(360, 640), 1.7, (c) => showStoryStep(c, zed, ju, nest)),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({'reduceMotion': true});
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildWordlerTheme(),
              home: VillagerAlbumPage(host: _Host(map, ValueNotifier(book)))),
        ),
      ));
      await tester.pumpAndSettle();
      if (show != null) show(tester.element(find.byType(VillagerAlbumPage)));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/album-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
