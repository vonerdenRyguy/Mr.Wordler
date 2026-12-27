import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/screens/villager_album.dart';
import 'package:namer_app/screens/villagers_screens.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/wish.dart';
import '../test/widget_test.dart' show loadAppFonts;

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
  void dressVillager(String id, String look) {}

  @override
  void openVillagerCard(String id) {}
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('album shot', (tester) async {
    final map = IslandMap.letterra(seed: 7);
    final vs = map.villagers;
    final names = ['Pip', 'Captain Zed', 'Mabel', 'Otto', 'Juniper'];
    final met = [
      for (var i = 0; i < 5; i++) Villager(id: vs[i].id, name: names[i], cell: vs[i].cell, hearts: i, nextWishOn: null),
    ];
    final host = _Host(map, ValueNotifier(VillagerBook(met)));
    tester.view.physicalSize = const Size(411 * 2, 1500 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(theme: buildWordlerTheme(), home: RepaintBoundary(key: key, child: VillagerAlbumPage(host: host))));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/album.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
