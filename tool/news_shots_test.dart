import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/screens/news_painter.dart';
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Pictures of the villagers' little movies (spec-45), to build/shots/news-*.png:
//   flutter test tool/news_shots_test.dart

Villager who(String id, String name, bool girl) => Villager(id: id, name: name, cell: 1, hearts: 3, girl: girl);
NewsThing thing(String word, Band band, {String? pic}) =>
    NewsThing(key: word, name: word.toLowerCase(), pic: pic ?? word.toLowerCase(), band: band, big: 5);

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
  });
  final otto = who('v1', 'Otto', false), nova = who('v2', 'Nova', true), tilly = who('v4', 'Tilly', true);
  VillageNews news(NewsPage page, {Villager? to, NewsThing? about, Villager? by, (NewsGift, NewsGift)? two}) => VillageNews(
        teller: by ?? otto,
        pages: [page, NewsPage(NewsShot.ask, 'I will go and say hello! What should I bring?', other: to)],
        two: two ?? (kNewsGifts[0], kNewsGifts[1]),
        to: to,
        thing: about ?? page.thing,
        after: const NewsMemory(on: '2026-12-29'),
      );
  final castle = thing('CASTLE', Band.ruinHills), hut = thing('HUT', Band.sunnyShore), mill = thing('MILL', Band.ribbonRiver);
  final cave = thing('CAVE', Band.echoMountains), windmill = thing('WINDMILL', Band.cloudCap), lodge = thing('LODGE', Band.whisperWoods);
  final manor = thing('#manor', Band.meadow, pic: 'cot_meadow2');
  const phone = Size(411, 891), small = Size(360, 640);

  // Name, screen, text size, the movie, taps to go on, the choice, how long in.
  for (final (name, size, text, movie, taps, pick, wait) in <(String, Size, double, VillageNews, int, int?, double)>[
    ('hello', phone, 1.15, news(const NewsPage(NewsShot.hello, 'When I have a bubble, tap me. I tell you the news!')), 0, null, 2),
    ('castle', phone, 1.15, news(NewsPage(NewsShot.thing, 'We have a CASTLE! I bow to everyone now.', thing: castle)), 0, null, 1.4),
    ('hut', phone, 1.15, news(NewsPage(NewsShot.thing, 'A hut on the beach! I am on holiday now.', thing: hut), by: nova), 0, null, 3),
    ('mill', phone, 1.15, news(NewsPage(NewsShot.thing, 'A mill! Round and round. I got dizzy.', thing: mill)), 0, null, 3),
    ('cave', phone, 1.15, news(NewsPage(NewsShot.thing, 'A cave! I shouted my name. It shouted back!', thing: cave), by: tilly), 0, null, 3),
    ('windmill', phone, 1.15, news(NewsPage(NewsShot.thing, 'A windmill! It waves at me all day long.', thing: windmill)), 0, null, 3),
    ('lodge', phone, 1.15, news(NewsPage(NewsShot.thing, 'A lodge! Everyone fits. Even my hat.', thing: lodge)), 0, null, 3),
    ('manor', small, 1.6, news(NewsPage(NewsShot.thing, 'A manor! I knocked on the door. Nobody home yet.', thing: manor)), 0, null, 3),
    ('person', phone, 1.15, news(NewsPage(NewsShot.person, '{b} moved in! She brought eleven socks.'.replaceAll('{b}', 'Nova'), other: nova)), 0, null, 3),
    ('word', phone, 1.15, news(const NewsPage(NewsShot.word, 'CARROT! I smelled it from my bed.', word: 'CARROT')), 0, null, 2.4),
    ('after', phone, 1.15, news(NewsPage(NewsShot.after, 'Nova named the fish Steve. Steve has a hat now.', other: nova, gift: kNewsGifts[1])), 0, null, 3),
    ('ask', phone, 1.15, news(NewsPage(NewsShot.person, '', other: nova), to: nova, about: castle), 1, null, 2),
    ('ask-small', small, 1.6, news(NewsPage(NewsShot.person, '', other: nova), to: nova), 1, null, 2),
    ('give', phone, 1.15, news(NewsPage(NewsShot.person, '', other: nova), to: nova), 1, 0, .8),
    ('get', phone, 1.15, news(NewsPage(NewsShot.person, '', other: nova), to: nova), 1, 1, 3),
    ('picnic', phone, 1.15, news(NewsPage(NewsShot.person, '', other: nova), to: nova, two: (kNewsPlays[0], kNewsPlays[1])), 1, 0, 3),
    ('dance', phone, 1.15, news(NewsPage(NewsShot.person, '', other: nova), to: nova, two: (kNewsPlays[0], kNewsPlays[1])), 1, 1, 3),
    ('alone', phone, 1.15, news(const NewsPage(NewsShot.hello, ''), about: hut, two: (kNewsPlays[0], kNewsPlays[1])), 1, 0, 3),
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
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: MovieScreen(show: MovieShow.news(movie))),
        ),
      ));
      Future<void> go(double seconds) async {
        for (var i = 0; i < seconds * 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await go(.6);
      for (var i = 0; i < taps; i++) {
        await tester.tapAt(Offset(size.width / 2, size.height * .45));
        await go(.6);
      }
      if (pick != null) await tester.tap(find.byKey(ValueKey('news-gift-${(pick == 0 ? movie.two.$1 : movie.two.$2).id}')));
      await go(wait);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/news-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }

  // The girls' hair from all sides.
  testWidgets('hair', (tester) async {
    expect(townThingsMissing(), isEmpty);
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder(), canvas = Canvas(rec);
      canvas.drawColor(const Color(0xFF9BD46A), BlendMode.src);
      const poses = ['idle_f', 'idle_q', 'idle_s', 'idle_b', 'walk_s3', 'wave_f1', 'cheer_f1', 'ear_f2', 'bend_q2', 'rest_f1', 'rest_b0', 'sit_s1', 'dance_f2', 'dance_f5', 'hold_q', 'pair_q1'];
      for (final (row, hair) in const [VillagerHair.pigtails, VillagerHair.bow, VillagerHair.long].indexed) {
        setVillagerLooks({'v1': VillagerLook.born('v1', harbor: 0).copyWith(hair: hair).key});
        for (final (col, pose) in poses.indexed) {
          paintTownPerson(canvas, GlobeArt.loaded!.life, TownWalker.standing(const TownFolk(id: 'v1', name: ''), pose: pose),
              Offset(75 + col * 135, 170 + row * 180), 140, 0);
        }
      }
      setVillagerLooks(const {});
      final data = await (await rec.endRecording().toImage(2180, 560)).toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/news-hair.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}

/// Presents without a picture.
List<String> townThingsMissing() => [
      for (final g in [...kNewsGifts, ...kNewsPlays])
        if (!hasNewsPicture(g.pic)) g.pic,
    ];
