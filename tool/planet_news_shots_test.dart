import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/planet_news_painter.dart';
import 'package:namer_app/screens/planet_news_show.dart';
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/planet_news.dart';
import 'package:namer_app/villagers/planet_news_stories.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Pictures of Planet News (spec-46), to build/shots/pn-*.png:
//   flutter test tool/planet_news_shots_test.dart --name food
// (one story, all its pictures; "stays" for what is left standing). With
// --dart-define=CLIP=true the frames of a clip go to build/shots/clip/.

const _clip = bool.fromEnvironment('CLIP');

Villager who(String id, String name, bool girl) => Villager(id: id, name: name, cell: 1, hearts: 3, girl: girl);
final villagers = [who('v1', 'Otto', false), who('v2', 'Nova', true), who('v4', 'Tilly', true), who('v5', 'Finn', false)];

const me = Player(id: 'me', name: 'Ryan', colorIndex: 1), max = Player(id: 'max', name: 'Max', colorIndex: 2), ana = Player(id: 'ana', name: 'Ana', colorIndex: 4);

/// A small village at harbor [slot]: [words] in rows going up from the shore.
PlanetVillage village(Player p, int slot, List<String> words) {
  final a = slotAngle(slot), row = (kLanternRow + 190 * math.cos(a)).round(), col = (kLanternCol + 190 * math.sin(a)).round();
  final letters = <int, String>{}, runs = <({String word, List<int> cells})>[];
  for (final (i, w) in words.indexed) {
    final cells = [for (var k = 0; k < w.length; k++) (row - i * 5) * kPlanetBoard + col - 2 + k + (i.isEven ? 0 : 6)];
    for (final (k, c) in cells.indexed) {
      letters[c] = w[k];
    }
    runs.add((word: w, cells: cells));
  }
  const built = {'MILL', 'WELL', 'FARM', 'HOUSE', 'BARN', 'HUT', 'CASTLE'};
  return PlanetVillage(
    player: p,
    slot: slot,
    letters: letters,
    runs: [for (final r in runs) if (built.contains(r.word)) r],
    fog: FogMap.empty().clearAround([...letters.keys], radius: 12),
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
    await PeopleArt.instance.load([me.person, max.person, ana.person]);
  });

  const phone = Size(411, 891), small = Size(360, 640);
  final planet = PlanetData.of(village(me, 0, ['WELL', 'HOUSE', 'EGG']), [village(max, 1, ['FARM', 'BARN', 'FOX']), village(ana, 7, ['HUT', 'LAMP'])]);
  List<NewsPlace> places(bool family) => [
        for (final v in planet.villages)
          if (family || v.mine)
            NewsPlace(
              id: planet.players[v.slot]!.id,
              name: planet.players[v.slot]!.name,
              slot: v.slot,
              me: v.mine,
              buildings: v.buildingRuns,
              words: newsWordsOn(v.letters, harborTurn(v.slot)),
              cleared: v.mine ? 42 : 0,
              people: v.mine ? const [] : [Villager(id: 'v7', name: v.slot == 1 ? 'Gus' : 'Pip', cell: 0)],
            ),
      ];

  for (final (name, story, word, by, family, size, text) in <(String, String, String, String, bool, Size, double)>[
    ('food', 'food', 'EGG', 'max', true, phone, 1.15),
    ('soup', 'food', 'SOUP', 'me', false, phone, 1.15),
    ('animal', 'animal', 'FOX', 'max', true, phone, 1.15),
    ('owl', 'animal', 'OWL', 'me', false, phone, 1.15),
    ('building', 'building', 'BARN', 'max', true, phone, 1.15),
    ('lost', 'lost', 'LAMP', 'ana', true, phone, 1.15),
    ('sports', 'sports', 'PLANETS', 'max', true, phone, 1.15),
    ('noise', 'noise', 'FOX', 'max', true, phone, 1.15),
    ('weather', 'weather', 'SNOW', 'ana', true, phone, 1.15),
    ('nothing', 'nothing', '', '', false, phone, 1.15),
    ('small', 'food', 'CARROT', 'ana', true, small, 1.6),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({});
      MovieScreen.moveInTests = true;
      addTearDown(() => MovieScreen.moveInTests = false);
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final now = DateTime(2027, 1, 3), key = GlobalKey();
      final news = planetNews(
        book: VillagerBook(villagers),
        now: now,
        places: places(family),
        week: NewsWeek(on: newsSaturday(now), story: story, word: word, who: by, votes: family ? const {'max': 'a'} : const {}),
      )!;
      final show = planetNewsShow(
        news: news,
        planet: planet,
        family: family ? const [me, max, ana] : const [me],
        folk: {0: [for (final v in villagers) TownFolk(id: v.id, name: v.name)]},
        vote: (end) => news.week.voting('me', end),
      );
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: MovieScreen(show: show))),
      ));
      Future<void> shoot(String file, double ratio) => tester.runAsync(() async {
            final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('build/shots/$file.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
      var n = 0;
      Future<void> go(double seconds) async {
        for (var i = 0; i < seconds * 12; i++) {
          await tester.pump(const Duration(microseconds: 1000000 ~/ 12));
          if (_clip) await shoot('clip/${'${n++}'.padLeft(4, '0')}', 1);
        }
      }

      final pages = news.pages.length;
      for (var i = 0; i < pages; i++) {
        final shot = news.pages[i].shot;
        await go(shot == PlanetShot.visit ? 3.4 : shot == PlanetShot.silly ? 3.0 : 2.4);
        expect(tester.takeException(), isNull);
        if (!_clip) await shoot('pn-$name-$i', 1);
        if (i < pages - 1) await tester.tapAt(Offset(size.width / 2, size.height * .45));
      }
      await tester.tap(find.byKey(ValueKey('news-gift-${name == 'small' || family ? 'b' : 'a'}')));
      await go(2.6);
      expect(tester.takeException(), isNull);
      if (!_clip) await shoot('pn-$name-$pages', 1);
    });
  }

  testWidgets('stays', (tester) async {
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder(), canvas = Canvas(rec);
      canvas.drawColor(const Color(0xFF9BD46A), BlendMode.src);
      const words = {'food': 'EGG', 'animal': 'OWL', 'building': 'BARN', 'lost': 'LAMP', 'sports': 'PLANETS', 'noise': 'FOX', 'weather': 'SNOW', 'nothing': ''};
      for (final (i, s) in kNewsStories.indexed) {
        for (final (row, end) in [s.two.$1, s.two.$2].indexed) {
          final box = Rect.fromLTWH(20 + i * 200, 20 + row * 200, 170, 160);
          canvas.drawRect(box, Paint()..color = const Color(0x33FFFFFF));
          paintNewsStay(canvas, NewsStay(story: s.id, end: end.id, word: words[s.id]!), box, 1.7);
        }
      }
      final data = await (await rec.endRecording().toImage(1620, 420)).toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/pn-stays.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
