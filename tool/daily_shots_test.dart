import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_steps.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/screens/daily_challenge_screen.dart';
import 'package:namer_app/screens/daily_steps_view.dart';
import 'package:namer_app/screens/daily_test_screen.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/game_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pictures of the Daily round at the phones' size, to build/shots/daily-*.png:
//   flutter test tool/daily_shots_test.dart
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
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (name, level, step, placed, real, size) in [
    ('start', WordLevel.wordsmith, DailyStep.medium, 0, true, const Size(411, 891)),
    ('wrong', WordLevel.wordsmith, DailyStep.medium, 16, false, const Size(411, 891)),
    ('small', WordLevel.wordsmith, DailyStep.medium, 0, true, const Size(360, 640)),
    ('explorer', WordLevel.explorer, DailyStep.medium, 10, true, const Size(411, 891)),
    ('sprout', WordLevel.sprout, DailyStep.medium, 0, true, const Size(411, 891)),
    ('sprout-easy', WordLevel.sprout, DailyStep.easy, 0, true, const Size(411, 891)),
    ('sprout-expert', WordLevel.sprout, DailyStep.expert, 0, true, const Size(360, 640)),
    ('explorer-hard', WordLevel.explorer, DailyStep.hard, 0, true, const Size(360, 640)),
    ('hard', WordLevel.wordsmith, DailyStep.hard, 0, true, const Size(411, 891)),
    ('expert', WordLevel.wordsmith, DailyStep.expert, 0, true, const Size(411, 891)),
    ('expert-small', WordLevel.wordsmith, DailyStep.expert, 0, true, const Size(360, 640)),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        overrides: [wordCheckProvider.overrideWithValue((w) async => real)],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: DailyChallengeScreen(today: DateTime.utc(2026, 12, 23, 12), level: level, step: step),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      final controller =
          ProviderScope.containerOf(tester.element(find.byType(GameLayout))).read(gridGameControllerProvider.notifier);
      final w = dailyRulesFor(level, step).boardSize;
      final spots = [for (int i = 0; i < w; i++) i, for (int r = 1; r < w; r++) r * w];
      for (int i = 0; i < placed; i++) {
        controller.moveTile(TileLocation(TileZone.rack, i), TileLocation(TileZone.board, spots[i]));
      }
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/daily-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }

  // The pages before and after the round.
  const save = '{"steps":{"wordsmith":{"at":"medium","wins":[0,2,0,0]},"sprout":{"at":"hard","wins":[0,3,3,0]}}}';
  const opened = '{"steps":{"wordsmith":{"at":"medium","wins":[0,3,0,0]}}}';
  final day = DateTime.utc(2026, 12, 23, 12);
  for (final (name, saved, page, size, text) in [
    ('stairs', save, DailyChallengeScreen(today: day, level: WordLevel.wordsmith), const Size(411, 891), 1.15),
    ('stairs-sprout', save, DailyChallengeScreen(today: day, level: WordLevel.sprout), const Size(411, 891), 1.15),
    ('stairs-small', save, DailyChallengeScreen(today: day, level: WordLevel.wordsmith), const Size(360, 640), 1.15),
    ('stairs-big', save, DailyChallengeScreen(today: day, level: WordLevel.wordsmith), const Size(411, 891), 1.7),
    (
      'opened',
      opened,
      const StepAskView(level: WordLevel.wordsmith, played: DailyStep.medium, opened: DailyStep.hard),
      const Size(411, 891),
      1.15
    ),
    ('tough', save, const StepAskView(level: WordLevel.wordsmith, played: DailyStep.medium), const Size(411, 891), 1.15),
    ('test', save, const DailyTestScreen(), const Size(411, 891), 1.15),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({'dailyChallengeData': saved});
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        child: RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, home: page)),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/daily-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
