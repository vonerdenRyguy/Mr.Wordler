// Pictures of Home's Games badge, the fair and a bridge, to build/shots (not
// in the suite).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/home_test_helpers.dart';
import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);
  testWidgets('fair shots', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'wordLevel': 'sprout'});
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    final rules = BridgeRules(BridgeWords(['CATS', 'COAT', 'CAST', 'COST', 'TACO', 'OATS', 'SCAT']),
        bundled: const [BridgeWord('CATS', 'Furry pets that purr.')]);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [bridgeRulesProvider.overrideWith((ref) async => rules)],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) => tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/fair-$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });

    await settle();
    await shot('home');
    await tester.tap(find.byKey(const ValueKey('planet-carnival')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle();
    await shot('fair');
    await tester.tap(find.byKey(const ValueKey('fair-start-mrw')));
    await settle();
    await tester.tap(find.byKey(const ValueKey('bridge-hand-0')));
    await settle();
    await shot('bridge');
    await tester.pumpWidget(const SizedBox());
  });
}
