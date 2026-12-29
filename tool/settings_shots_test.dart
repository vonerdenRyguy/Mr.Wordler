import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/settings_screen.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// Settings and Help: build/shots/settings-*.png
void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
  });
  for (final (name, page, size, text) in <(String, Widget, Size, double)>[
    ('main', const SettingsScreen(), const Size(411, 891), 1.15),
    ('help', const HelpScreen(), const Size(411, 891), 1.15),
    ('little', const SettingsScreen(), const Size(360, 640), 1.0),
    ('big', const SettingsScreen(), const Size(411, 891), 1.7),
  ]) {
    testWidgets('settings $name', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
            child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: page)),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final view = tester.widget<Scrollable>(find.byType(Scrollable).first).controller?.position ??
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      debugPrint('$name: ${view.maxScrollExtent.round()} px more to scroll');
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/settings-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
