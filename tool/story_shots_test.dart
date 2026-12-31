import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/screens/news_painter.dart';
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/story_lines.dart';
import 'package:namer_app/villagers/story_movies.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Pictures of the movies about two villagers, every step of each one, to
// build/shots/story-*.png:   flutter test tool/story_shots_test.dart

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
  });
  final now = DateTime(2026, 12, 30);
  const at = 455 * kPlanetBoard + 250;
  Villager who(String id, String name, bool girl, {String? partner}) =>
      Villager(id: id, name: name, cell: at, hearts: 3, girl: girl, partner: partner);
  final otto = who('v1', 'Otto', false), nova = who('v2', 'Nova', true);
  BlockHome home(int row, int rows, int cols) => BlockHome(cell: row * kPlanetBoard + 250, rows: rows, cols: cols);
  final cot = home(455, 2, 2), cot2 = home(460, 2, 2), long = home(462, 2, 3);
  final single = VillagerBook([otto, nova]), couple = single.pair('v1', 'v2', now);
  StoryMovie tale(VillagerBook book, List<BlockHome> homes, {bool plot = true}) =>
      storyTale(book: book, now: now, homes: homes, livesIn: book.homesIn(homes))!.movie(plot: plot);
  TownStory story(int steps, {bool kid = false}) =>
      TownStory(a: 'v1', b: 'v2', kid: kid, need: kid ? 7 : 5, steps: steps, told: steps, on: '2020-01-01');
  NewsThing thing(String word, Band band) => NewsThing(key: word, name: word.toLowerCase(), pic: word.toLowerCase(), band: band, big: 5);
  StoryMovie step(int n, {bool kid = false, List<NewsThing> places = const []}) =>
      stepMovie(story(n, kid: kid), otto, nova, now, places: places, band: Band.meadow);
  const phone = Size(411, 891), small = Size(360, 640);
  buildings();

  for (final (name, size, text, movie, pick) in <(String, Size, double, StoryMovie, int)>[
    ('ask', phone, 1.15, tale(single, [cot]), 0),
    ('ask-no', small, 1.6, tale(single, [cot]), 1),
    ('date1', phone, 1.15, step(1, places: [thing('MILL', Band.ribbonRiver)]), 1),
    ('date2', phone, 1.15, step(2), 0),
    ('date3', phone, 1.15, step(3, places: [thing('CASTLE', Band.ruinHills)]), 0),
    ('date4', small, 1.6, step(4, places: [thing('KITE', Band.cloudCap)]), 1),
    ('date5', phone, 1.15, step(5, places: [thing('DOCK', Band.sunnyShore)]), 0),
    ('movein', phone, 1.15, tale(single.begin(story(5)), [cot, cot2]), 0),
    ('movein-one', small, 1.6, tale(single.begin(story(5)), [cot]), 0),
    ('nohouse', phone, 1.15, tale(single.begin(story(5)), []), 1),
    ('small', phone, 1.15, tale(couple, [cot]), 0),
    ('small-small', small, 1.6, tale(couple, [cot], plot: false), 1),
    ('built', phone, 1.15, tale(couple.wanting(const HouseWant(a: 'v1', b: 'v2', kid: true, kind: HomeKind.longhouse)), [long]), 0),
    ('nest1', phone, 1.15, step(1, kid: true), 1),
    ('nest3', phone, 1.15, step(3, kid: true), 0),
    ('nest4', small, 1.6, step(4, kid: true), 1),
    ('little', phone, 1.15, tale(couple.begin(story(7, kid: true)), [long]), 0),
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
      final key = GlobalKey(), show = MovieShow.story(movie, (h) => kRows[h.kind]!);
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: MovieScreen(show: show))),
      ));
      final shots = <ui.Image>[];
      Future<void> shot() async {
        for (var i = 0; i < 22; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async =>
            shots.add(await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1)));
      }

      await shot();
      for (var i = 1; i < movie.pages.length; i++) {
        await tester.tap(find.byKey(const ValueKey('news-next')));
        await shot();
      }
      if (movie.two case (final one, final other)) {
        final choice = pick == 0 ? one : other;
        final after = movie.after!(choice);
        if (after.isNotEmpty) {
          await tester.tap(find.byKey(ValueKey('news-gift-${choice.id}')));
          await shot();
          for (var i = 1; i < after.length; i++) {
            await tester.tap(find.byKey(const ValueKey('news-next')));
            await shot();
          }
        }
      }
      await tester.runAsync(() async {
        final rec = ui.PictureRecorder(), canvas = Canvas(rec);
        for (final (i, s) in shots.indexed) {
          canvas.drawImage(s, Offset(i * (size.width + 8), 0), Paint());
        }
        final all = await rec.endRecording().toImage(((size.width + 8) * shots.length).round(), size.height.round());
        final data = await all.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/story-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}

// Every building as a button shows it.
void buildings() => testWidgets('buildings', (tester) async {
      await tester.runAsync(() async {
        final rec = ui.PictureRecorder(), canvas = Canvas(rec);
        canvas.drawColor(const Color(0xFFFFF6E0), BlendMode.src);
        for (final (i, word) in kPlaceLines.keys.indexed) {
          canvas
            ..save()
            ..translate(20 + (i % 8) * 180, 20 + (i ~/ 8) * 140);
          canvas.drawRect(const Rect.fromLTWH(0, 0, 150, 110), Paint()..color = const Color(0x22000000));
          NewsThingPainter(word.toLowerCase(), building: true).paint(canvas, const Size(150, 110));
          canvas.restore();
        }
        final data = await (await rec.endRecording().toImage(1460, 580)).toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/story-buildings.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    });

const kRows = {
  HomeKind.cottage: ['TO', 'ON'],
  HomeKind.longhouse: ['TAB', 'ONE'],
  HomeKind.manor: ['VAN', 'ARE', 'NET'],
};
