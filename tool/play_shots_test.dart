import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/turn_news.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/play/draw_screens.dart';
import 'package:namer_app/play/hen_screens.dart';
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/play/plays.dart';
import 'package:namer_app/screens/turn_scene.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;
import 'planet_news_shots_test.dart' show max, me, village;

// Pictures of Hide the hen and Draw it, to build/shots/pl-*.png:
//   flutter test tool/play_shots_test.dart

/// Everybody has a village, and nothing is sent anywhere.
class _Actions implements PlayActions {
  @override
  Future<PlayVillage?> villageOf(String who) async =>
      PlayVillage(who == me.id ? village(me, 0, ['WELL', 'BARN', 'EGG']) : village(max, 1, ['FARM', 'HOUSE', 'FOX']));
  @override
  Future<int> finish(PlayTurn turn, int tries) async => 10;
  @override
  Future<int> collect(PlayTurn turn) async => 10;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  Future<bool> hideHen(String to, {required String place, required int x, required int y}) async => true;
}

/// A snail as somebody would draw it.
String snailInk() => InkText.write([
      InkLine(1, [for (var a = 0.0; a < 14; a += .25) (.42 + .021 * a * math.cos(a), .5 + .016 * a * math.sin(a))]),
      const InkLine(3, [(.1, .72), (.25, .745), (.5, .75), (.7, .74), (.84, .71), (.87, .6), (.88, .47), (.84, .36)]),
      const InkLine(3, [(.88, .47), (.95, .37)]),
      const InkLine(0, [(.84, .345)]),
      const InkLine(0, [(.955, .355)]),
    ]);

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
    await PeopleArt.instance.load([me.person, max.person]);
  });

  final hen = PlayTurn.hen(id: 'hen_max_me_3', from: max.id, to: me.id, place: 'BARN', x: 24, y: -34);
  final drawing = PlayTurn.drawing(
      id: 'draw_max_me_3',
      from: max.id,
      to: me.id,
      word: 'SNAIL',
      letters: 'LOITEBRP'.replaceRange(0, 5, 'LIANS'),
      ink: snailInk());
  final old = PlayTurn.hen(id: 'hen_max_me_2', from: me.id, to: max.id, place: 'BARN', x: 0, y: 30, at: 1).finished(9);

  const phone = Size(411, 891), small = Size(360, 640);
  Future<void> shot(WidgetTester tester, String name, Widget screen,
      {Size size = phone, double text = 1.15, Future<void> Function()? act}) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'reduceMotion': true});
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          playActionsProvider.overrideWithValue(_Actions()),
          playTableProvider.overrideWithValue(PlayTable(online: false, me: me, people: const [max], turns: [hen, old, drawing])),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildWordlerTheme(),
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: screen,
        ),
      ),
    ));
    Future<void> wait() async {
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await wait();
    if (act != null) {
      await act();
      await wait();
    }
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.6);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/pl-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  // A turn flying in on Home, on its way and arrived.
  for (final t in [hen, drawing]) {
    for (final ms in const [2450, 5200]) {
      testWidgets('scene-${t.kind.name}-$ms', (tester) async {
        SharedPreferences.setMockInitialValues({}); // ignore: invalid_use_of_visible_for_testing_member
        tester.view.physicalSize = phone * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: ProviderScope(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildWordlerTheme(),
              home: Scaffold(
                body: SizedBox.expand(
                    child: TurnScene(
                  news: PlayNews(turn: t, partner: max),
                  data: PlanetData.of(village(me, 0, ['WELL', 'BARN']), [
                    village(max, 1, ['FARM', 'HOUSE'])
                  ]),
                  theirSlot: 1,
                  me: me,
                  skyHeight: 700,
                  turning: false,
                  reduceMotion: false,
                  alive: false,
                  badge: () => null,
                  onCover: (_) {},
                  onPull: () {},
                  onHome: () {},
                  onDone: () {},
                )),
              ),
            ),
          ),
        ));
        for (var i = 0; i < ms; i += 50) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.6);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/pl-scene-${t.kind.name}-$ms.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }

  for (final (tag, size, text) in const [('', phone, 1.15), ('-small', small, 1.0), ('-big', phone, 1.6)]) {
    Offset spot(num x, num y) => Offset(size.width / 2 + x * size.width / 100, size.height * .54 + y * size.width / 100);
    testWidgets('find$tag', (tester) async {
      await shot(tester, 'find$tag', FindHenScreen(turn: hen), size: size, text: text, act: () async {
        await tester.tapAt(spot(-20, 20));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tapAt(spot(-8, -6));
      });
    });
    testWidgets('found$tag', (tester) async {
      await shot(tester, 'found$tag', FindHenScreen(turn: hen), size: size, text: text, act: () async {
        await tester.tapAt(spot(-20, 20));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tapAt(spot(24, -33));
      });
    });
    testWidgets('hide$tag', (tester) async {
      await shot(tester, 'hide$tag', const HideHenScreen(to: max), size: size, text: text, act: () async {
        await tester.tap(find.byKey(const ValueKey('hen-spot-3')));
      });
    });
    testWidgets('hidden$tag', (tester) async {
      await shot(tester, 'hidden$tag', const HideHenScreen(to: max), size: size, text: text, act: () async {
        await tester.tap(find.byKey(const ValueKey('hen-spot-1')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('hen-hide')));
      });
    });
    testWidgets('guess$tag', (tester) async {
      await shot(tester, 'guess$tag', GuessScreen(turn: drawing), size: size, text: text, act: () async {
        for (final i in [4, 3, 2]) {
          await tester.tap(find.byKey(ValueKey(i < 4 ? 'guess-letter-$i' : 'guess-letter2-${i - 4}')));
          await tester.pump();
        }
      });
    });
    testWidgets('framed$tag', (tester) async {
      await shot(tester, 'framed$tag', GuessScreen(turn: drawing.finished(0)), size: size, text: text);
    });
  }
}
