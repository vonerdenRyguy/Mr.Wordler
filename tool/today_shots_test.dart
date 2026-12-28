import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/daily/today_list.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/home_test_helpers.dart' show todayOpener;

// Pictures of the Today bar, its list and the present, to build/shots/today-*.png:
//   flutter test tool/today_shots_test.dart
void main() {
  setUpAll(() async {
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
      }
      await loader.load();
    }

    await load('LilitaOne', ['assets/fonts/LilitaOne-Regular.ttf']);
    await load('Atkinson',
        ['assets/fonts/AtkinsonHyperlegible-Regular.ttf', 'assets/fonts/AtkinsonHyperlegible-Bold.ttf']);
    final flutter = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
    final icons = '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await load('MaterialIcons', [icons]);
  });

  final today = dailyDateKey(DateTime.now());
  final played = jsonEncode({'lastPlayedDateKey': today, 'streak': 4});
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());
  const three = ['CAT', 'DOG', 'HEN'];
  for (final (name, daily, list, earned, open, page, size, text) in [
    ('bar', false, const <String>[], false, false, 'Play', const Size(411, 891), 1.15),
    ('list', false, const ['CAT'], false, true, 'Play', const Size(411, 891), 1.15),
    ('list-done', true, three, true, true, 'Play', const Size(411, 891), 1.15),
    ('present', true, three, false, false, 'Play', const Size(411, 891), 1.15),
    ('all-done', true, three, true, false, 'Play', const Size(411, 891), 1.15),
    ('small', true, const ['CAT'], false, false, 'Play', const Size(360, 640), 1.15),
    ('list-small-big', false, const ['CAT'], false, true, 'Play', const Size(360, 640), 1.7),
    ('village-done', false, three, false, false, 'Play', const Size(411, 891), 1.15),
    ('a53', false, const <String>[], false, false, 'Play', const Size(384, 853), 1.1),
    ('small-big', false, const ['CAT'], false, false, 'Play', const Size(360, 640), 1.7),
    ('me', false, const <String>[], false, false, 'Me', const Size(411, 891), 1.15),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({
        SettingsController.homeIntroSeenKey: true,
        'wordLevel': 'wordsmith',
        if (daily) 'dailyChallengeData': played,
        'todayListData': jsonEncode(TodayData(day: today, words: list, earned: earned).toJson()),
      });
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [wordsOfTheDayProvider.overrideWith((ref) async => words)],
          child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
        ),
      ));
      await tester.pumpAndSettle();
      if (page != 'Play') await tester.tap(find.text(page).last);
      if (open) await tester.tap(todayOpener());
      // Pictures decode outside the test's clock.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/today-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
