import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/fair/fair_island.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/play/hung_drawings.dart' show DrawPicture;
import 'package:namer_app/play/play_widgets.dart' show HenPicture;
import 'package:namer_app/ui/tokens.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// The Carnival's page, to build/shots/cp-*.png:
//   flutter test tool/carnival_page_shots_test.dart
void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
  });
  for (final (name, size, text, wait, all) in const [
    ('quiet', Size(411, 891), 1.15, false, true),
    ('waiting', Size(411, 891), 1.15, true, true),
    ('alone', Size(411, 891), 1.15, false, false),
    ('small', Size(360, 640), 1.0, true, true),
    ('bottle', Size(411, 823), 1.15, true, true), // (A53, three buttons at the bottom)
    ('big', Size(411, 891), 1.6, true, true),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      FairCard card(String id, String title, String line, Color color, {FairGame? game, Widget? art, int waiting = 0}) => FairCard(
          id: id, title: title, line: line, color: color, picture: game?.art ?? '', art: art, waiting: waiting, onPlay: () {}, onTap: () {});
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildWordlerTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), padding: const EdgeInsets.only(top: 24)), child: child!),
          home: Scaffold(
            body: FairIsland(prizesUsed: wait ? 2 : 0, prizesPerDay: 3, onGame: (_) {}, going: [
              if (name == 'bottle')
                Container(
                    height: 78,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(20)),
                    child: const Text('A bottle from Ryan', style: WText.bodyBold)),
            ], cards: [
              card('tug', 'Tug of Words', 'Spell words to pull the rope.', WColors.coralTint, game: FairGame.tug),
              card('skelter', 'Helter Skelter', wait ? 'Turn CHOP into CHIP.' : 'Change one letter at a time.', WColors.lilacTint,
                  game: FairGame.slide, waiting: wait ? 1 : 0),
              if (all) ...[
                card('hen', 'Hide the hen', wait ? 'Max hid the hen in your village!' : 'Hide her for someone to find.', WColors.leafTint,
                    art: const HenPicture(size: 84), waiting: wait ? 1 : 0),
                card('draw', 'Draw it', 'Draw a word. They guess it.', WColors.skyTint, art: const DrawPicture(size: 84)),
              ],
            ]),
          ),
        )),
      ));
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/cp-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    });
  }
}
