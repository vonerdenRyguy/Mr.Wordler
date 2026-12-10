import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/game/word_landing_banner.dart';
import 'package:namer_app/game/word_runs.dart';

// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

import '../test/widget_test.dart' show loadAppFonts;

// Renders the word banner with its "+N XP" sticker to build/shots/xp-sticker.png.
void main() {
  testWidgets('xp sticker', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await loadAppFonts();
    final key = GlobalKey();
    final container = ProviderContainer(overrides: [
      tileLandingProvider.overrideWith((ref) => TileLandingNotifier((_) async => true)),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF9BC86B),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: Container(
                width: 390,
                height: 160,
                color: const Color(0xFF9BC86B),
                alignment: Alignment.topCenter,
                padding: const EdgeInsets.only(top: 8),
                child: const WordLandingBanner(),
              ),
            ),
          ),
        ),
      ),
    ));
    container.read(tileLandingProvider.notifier).state = const TileLanding(1, 1, [WordRun('BRAIN', [1, 2, 3, 4, 5], true)]);
    await tester.pump();
    container.read(landingXpProvider.notifier).state = (xp: 19, seq: 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/xp-sticker.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
    await tester.pump(const Duration(seconds: 3));
  });
}
