import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/screens/family_online_screens.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The iPhone's sign-in page (Apple and Google): build/shots/sign-in-*.png
void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The icons, so Apple's logo is in the picture.
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
  });
  for (final (name, size, text) in [('iphone', const Size(390, 844), 1.0), ('small-big-text', const Size(320, 568), 1.6)]) {
    testWidgets(name, (tester) async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          familyBackendFactoryProvider.overrideWithValue((_) async => FakeFamilyBackend(FakeFamilyServer())),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildWordlerTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
              child: child!,
            ),
            home: SignInScreen(now: DateTime(2026, 12, 30)),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      for (final (hint, value) in [('Month', 'January'), ('Year', '2010')]) {
        await tester.tap(find.text(hint).last, warnIfMissed: false);
        await tester.pumpAndSettle();
        if (find.text(value).evaluate().isEmpty) {
          await tester.scrollUntilVisible(find.text(value), 150, scrollable: find.byType(Scrollable).last);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(value).last);
        await tester.pumpAndSettle();
      }
      final apple = find.text('Continue with Apple');
      await tester.ensureVisible(apple);
      await tester.pumpAndSettle();
      expect(apple, findsOneWidget);
      await tester.runAsync(() async {
        final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/sign-in-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
