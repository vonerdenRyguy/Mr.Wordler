// A picture of the Duck Pond's ducks, to build/shots:
// flutter test tool/duck_pond_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/duck_pond_screen.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  testWidgets('pond', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(411 * 2, 891 * 2)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ProviderScope(
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: const DuckPondScreen()),
      ),
    ));
    for (var i = 0; i < 20 && find.byKey(const ValueKey('duck-0')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('duck-4')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/duck-pond.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
  });
}
