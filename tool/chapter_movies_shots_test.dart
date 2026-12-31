import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/story/chapter_movies.dart';
import 'package:namer_app/story/story_cast.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Pictures of the chapter movies (spec-49), to build/shots/ch-*.png:
//   flutter test tool/chapter_movies_shots_test.dart
// --dart-define=STILLS=true: the Lore Book's small pictures to build/story/
// (then tool/story_art/make_stills.py). --dart-define=SMALL=true: a small phone with big text. --dart-define=CLIP=4:
// the frames of chapter 4 to build/shots/clip/.

const _stills = bool.fromEnvironment('STILLS');
const _small = bool.fromEnvironment('SMALL'), _clip = int.fromEnvironment('CLIP');

const _family = <StoryPane>[
  (name: 'Ryan', lit: false, mine: true),
  (name: 'Max', lit: true, mine: false),
  (name: 'Nana', lit: true, mine: false),
  (name: 'Leo', lit: false, mine: false),
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    await loadIcons();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
    await PeopleArt.instance.load(kStoryPeople);
    await StoryCast.load({for (final c in kStoryChapters) ...c.cast});
    MovieScreen.moveInTests = true;
  });

  if (_stills) {
    // The opening story, the eight chapters, the end.
    const best = [(0, 1), (0, 0), (1, 1), (2, 0), (3, 1), (4, 1), (5, 0), (6, 2), (7, 1), (8, 0)];
    testWidgets('stills', (tester) async {
      tester.view
        ..physicalSize = const Size(411, 891)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final (i, (chapter, shot)) in best.indexed) {
        final key = GlobalKey();
        await tester.pumpWidget(MaterialApp(home: RepaintBoundary(key: key, child: ChapterStill(chapter, shot))));
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        await tester.runAsync(() async {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/story/still_$i.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        image.dispose();
      }
    });
    return;
  }

  for (final (i, story) in kStoryChapters.indexed) {
    if (_clip > 0 && _clip != i + 1) continue;
    testWidgets('chapter ${i + 1}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      const size = _small ? Size(360, 640) : Size(411, 891);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: buildWordlerTheme(),
            debugShowCheckedModeBanner: false,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(_small ? 1.5 : 1.15),
                  padding: const EdgeInsets.only(top: _small ? 24 : 34, bottom: _small ? 0 : 16)),
              child: child!,
            ),
            home: MovieScreen(show: chapterShow(story, panes: i == 7 ? _family : kPanesAlone)),
          ),
        ),
      ));
      Future<void> shot(String name) async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: _clip > 0 ? 1.5 : 1.4);
        await tester.runAsync(() async {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/$name.png')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        image.dispose();
      }

      var n = 0;
      for (var s = 0; s < story.lines.length; s++) {
        if (_clip > 0) {
          for (var f = 0; f < 30 * 4; f++) {
            await tester.pump(const Duration(milliseconds: 33));
            if (f.isEven) await shot('clip/${(n++).toString().padLeft(4, '0')}');
          }
        } else {
          for (var f = 0; f < 30; f++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await shot('ch-${i + 1}-${s + 1}');
        }
        expect(tester.takeException(), isNull);
        if (s < story.lines.length - 1) {
          await tester.tap(find.byKey(const ValueKey('news-next')));
          await tester.pump();
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
