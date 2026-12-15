import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/story/opening_story.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Renders each scene of the opening story early and late to build/shots/story-*.png:
// flutter test tool/story_shots_test.dart
void main() {
  setUpAll(loadAppFonts);
  testWidgets('story shots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: OpeningStory(onDone: () {})),
      ),
    ));
    Future<void> run(double seconds) async {
      for (var i = 0; i < seconds * 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> shot(String name) => tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final data = await (await b.toImage()).toByteData(format: ui.ImageByteFormat.png);
          Directory('build/shots').createSync(recursive: true);
          File('build/shots/story-$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
    for (var scene = 1; scene <= 5; scene++) {
      await run(1.6);
      await shot('$scene-a');
      await run(2.6);
      await shot('$scene-b');
      if (scene < 5) await tester.tapAt(const Offset(200, 300));
    }
  });
}
