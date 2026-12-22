import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/screens/climb_view.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The Climb on its own, at four times of day: build/shots/climb-*.png
const _people = [
  ClimbPerson(uid: 'r', name: 'Ryan', color: WColors.sky, band: Band.whisperWoods, played: true, me: true),
  ClimbPerson(uid: 'b', name: 'Leo', color: WColors.sun, band: Band.meadow, played: true),
  ClimbPerson(uid: 'm', name: 'Nana', color: WColors.coral, band: Band.meadow),
  ClimbPerson(uid: 's', name: 'Sam', color: WColors.lilac, band: Band.ruinHills, played: true),
];

Future<void> _shot(WidgetTester tester, String name, Widget child) async {
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: WColors.paper,
      body: SingleChildScrollView(child: RepaintBoundary(key: key, child: child)),
    ),
  ));
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 2.6);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/shots/climb-$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);
  for (final (name, hour) in [('day', 12), ('morning', 6), ('evening', 18), ('night', 22)]) {
    testWidgets('the climb at $name', (tester) async {
      tester.view.physicalSize = const Size(411 * 2.6, 900 * 2.6);
      tester.view.devicePixelRatio = 2.6;
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({'climbSeen': '{"r":1,"b":1,"m":1,"s":3}'});
      await _shot(
        tester,
        name,
        ClimbHero(
          title: 'The Wordlers',
          people: _people,
          streak: 5,
          lanternLit: name == 'night' ? 1 : .4,
          nextLine: 'You\'re in Whisper Woods · next, the Ribbon River: 5-letter words',
          topPadding: 24,
          now: DateTime(2026, 12, 21, hour),
          atTime: 2.3,
          onPerson: (_) {},
          onLantern: () {},
        ),
      );
    });
  }
}
