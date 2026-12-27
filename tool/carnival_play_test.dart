// Plays Tug of Words and Helter Skelter from start to end against Mr. W, on
// several phones and text sizes: a picture of every step in build/shots/play-*,
// and every word or button that is cut off, or lies over another, is listed.
//
//     flutter test tool/carnival_play_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/fair/skelter_screen.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'overlaps.dart';

const phones = {
  'a53': (Size(411, 914), 1.0),
  's24': (Size(384, 832), 1.15),
  'small': (Size(360, 640), 1.0),
  'bigtext': (Size(411, 914), 1.6),
};

void main() {
  setUpAll(loadAppFonts);
  final found = <String>[];
  tearDownAll(() {
    // ignore: avoid_print
    print(found.isEmpty ? 'NOTHING OVERLAPS' : found.join('\n'));
  });

  for (final MapEntry(key: phone, value: (size, text)) in phones.entries) {
    late GlobalKey key;
    Future<void> open(WidgetTester tester, Widget Function(WidgetRef ref) page, {String level = 'builder', int players = 1}) async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({
        'wordLevel': level,
        if (players > 1)
          'playersData': jsonEncode({
            'players': [
              for (var i = 1; i <= players; i++) {'id': 'p$i', 'name': i == 2 ? 'Alexandrina' : 'Player $i', 'colorIndex': i - 1},
            ],
            'currentId': 'p1',
            'nextNumber': players + 1,
          }),
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 36, bottom: 40);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildWordlerTheme(),
            home: Consumer(builder: (context, ref, _) => page(ref)),
          ),
        ),
      ));
    }

    Future<void> settle(WidgetTester tester, [int ms = 900]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        if (i < 8) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> look(WidgetTester tester, String name) async {
      found.addAll(overlaps(tester).map((o) => '$phone $name: $o'));
      final wrong = tester.takeException();
      if (wrong != null) found.add('$phone $name: ${'$wrong'.split('\n').first}');
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/play-$phone-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    testWidgets('The carnival on $phone', (tester) async {
      await open(tester, (ref) => const FairScreen());
      await settle(tester, 1500);
      await look(tester, 'carnival');
      expect(find.byKey(const ValueKey('raft-tug')), findsOneWidget);
    });

    testWidgets('Who to pull against on $phone', (tester) async {
      await open(tester, (ref) => const FairScreen(), players: 6);
      await settle(tester, 1500);
      await tester.tap(find.byKey(const ValueKey('fair-play-tug')));
      await settle(tester, 1500);
      await look(tester, 'who');
      expect(find.byKey(const ValueKey('tug-start-p2')), findsOneWidget);
    });

    testWidgets('Tug of Words on $phone', (tester) async {
      late WidgetRef r;
      await open(tester, (ref) {
        r = ref;
        return const SizedBox();
      });
      final (id, rules) = (await tester.runAsync(() async {
        await r.read(fairProvider.notifier).ready;
        return (await startTugWithMrW(r), await r.read(tugRulesProvider.future));
      }))!;
      Navigator.of(key.currentContext!.findDescendantNavigator())
          .push(MaterialPageRoute<void>(builder: (_) => TugScreen(tugId: id, random: Random(2))));
      await settle(tester);
      await look(tester, 'tug1-ready');
      await tester.ensureVisible(find.byKey(const ValueKey('tug-start')));
      await tester.tap(find.byKey(const ValueKey('tug-start')));
      await settle(tester, 400);
      await look(tester, 'tug2-begin');
      final game = r.read(fairProvider.notifier).mrWTug(id)!;
      Future<bool> tap(Finder f) async {
        if (f.evaluate().isEmpty) return false;
        await tester.ensureVisible(f);
        await tester.pump();
        await tester.tap(f);
        await tester.pump(const Duration(milliseconds: 100));
        return true;
      }

      Future<void> spell(String word) async {
        final used = <int>{};
        for (final c in word.split('')) {
          final i = [for (var i = 0; i < game.letters.length; i++) if (game.letters[i] == c && !used.contains(i)) i].first;
          used.add(i);
          await tap(find.byKey(ValueKey('tug-hand-$i')));
        }
      }

      final words = rules.playable(game.letters, {}).toList()..sort((a, b) => b.length - a.length);
      await spell(words.first);
      await look(tester, 'tug3-spelled');
      await tap(find.byKey(const ValueKey('tug-pull')));
      await look(tester, 'tug4-pulled');
      for (final w in words.skip(1).take(9)) {
        await spell(w);
        await tap(find.byKey(const ValueKey('tug-pull')));
        await tester.pump(const Duration(seconds: 2));
      }
      await tap(find.byKey(const ValueKey('tug-hint')));
      await tap(find.byKey(const ValueKey('tug-hint')));
      await settle(tester, 300);
      await look(tester, 'tug5-hint');
      await tap(find.byKey(const ValueKey('tug-pause')));
      await look(tester, 'tug6-paused');
      await tap(find.byKey(const ValueKey('tug-pause')));
      for (var i = 0; i < 620; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester, 2500);
      await look(tester, 'tug7-end');
      expect(find.byKey(const ValueKey('tug-again')), findsOneWidget);
    });

    testWidgets('Helter Skelter on $phone', (tester) async {
      late WidgetRef r;
      await open(tester, (ref) {
        r = ref;
        return const SizedBox();
      });
      final data = (await tester.runAsync(() async {
        await r.read(fairProvider.notifier).ready;
        await r.read(fairPhoneSlideProvider.notifier).ready;
        return r.read(skelterDataProvider.future);
      }))!;
      Navigator.of(key.currentContext!.findDescendantNavigator())
          .push(MaterialPageRoute<void>(builder: (_) => const SkelterScreen()));
      await settle(tester, 1500);
      await look(tester, 'slide1-begin');
      var step = 0;
      for (var turn = 0; turn < 14; turn++) {
        final slide = r.read(skelterTableProvider).slide!;
        if (slide.done) break;
        final h = hint(slide, data.graph(slide.letters))!;
        await tester.ensureVisible(find.byKey(ValueKey('skelter-tile-${h.index}')));
        await tester.tap(find.byKey(ValueKey('skelter-tile-${h.index}')));
        await settle(tester, 300);
        if (step == 0) await look(tester, 'slide2-lifted');
        final k = find.byKey(ValueKey('skelter-key-${h.word[h.index]}'));
        await tester.ensureVisible(k);
        await tester.tap(k);
        await settle(tester, 300);
        if (step == 0) await look(tester, 'slide3-spelled');
        await tester.tap(find.byKey(const ValueKey('skelter-slide')));
        await settle(tester, 300);
        if (step == 0) await look(tester, 'slide4-mrw');
        await settle(tester, 2000);
        if (step == 0) {
          await look(tester, 'slide5-his-step');
          await tester.tap(find.byKey(const ValueKey('skelter-hint')));
          await settle(tester, 300);
          await tester.tap(find.byKey(const ValueKey('skelter-hint')));
          await settle(tester, 300);
          await look(tester, 'slide6-hint');
        }
        step++;
      }
      await settle(tester, 2000);
      await look(tester, 'slide7-end');
      expect(r.read(skelterTableProvider).slide!.done, isTrue);
    });
  }
}

extension on BuildContext {
  BuildContext findDescendantNavigator() {
    BuildContext? found;
    void visit(Element e) {
      if (e.widget is Navigator) {
        e.visitChildren((c) => found ??= c);
        return;
      }
      if (found == null) e.visitChildren(visit);
    }

    visitChildElements(visit);
    return found!;
  }
}
