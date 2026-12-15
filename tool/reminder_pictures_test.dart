// Makes the pictures beside the phone's reminders
// (android/app/src/main/res/drawable-nodpi/notif_*.png) from the game's own
// art, and pictures of the Reminders page into build/shots.
//   flutter test tool/reminder_pictures_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/reminders/reminder_backend.dart';
import 'package:namer_app/reminders/reminder_screens.dart';
import 'package:namer_app/reminders/reminders.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/reminders_test.dart' show FakeReminders;
import '../test/widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  Future<void> save(WidgetTester tester, GlobalKey key, String path, double ratio) => tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(path)
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });

  testWidgets('notification pictures', (tester) async {
    await tester.runAsync(GlobeArt.load);
    const tints = {
      ReminderFace.mrw: WColors.skyTint,
      ReminderFace.lantern: WColors.lilacTint,
      ReminderFace.inky: WColors.skyTint,
      ReminderFace.gulp: WColors.skyTint,
      ReminderFace.lamp: WColors.sunTint,
      ReminderFace.cottage: WColors.leafTint,
    };
    for (final face in ReminderFace.values) {
      final key = GlobalKey();
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: Container(
            width: 96,
            height: 96,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: tints[face], borderRadius: BorderRadius.circular(20)),
            alignment: Alignment.center,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: FacePicture(face, size: face == ReminderFace.cottage ? 112 : 88),
            ),
          ),
        ),
      ));
      await tester.pump();
      await save(tester, key, 'android/app/src/main/res/drawable-nodpi/notif_${face.name}.png', 2);
    }
  });

  testWidgets('the page', (tester) async {
    await tester.runAsync(GlobeArt.load);
    SharedPreferences.setMockInitialValues({'remindersOn': true});
    tester.view.physicalSize = const Size(411 * 2, 1250 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    Future<void> show(Widget home) async {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          key: UniqueKey(),
          overrides: [reminderBackendProvider.overrideWithValue(FakeReminders())],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildWordlerTheme(),
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)), child: child!),
            home: home,
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await show(const RemindersScreen());
    await save(tester, key, 'build/shots/reminders.png', 1);

    SharedPreferences.setMockInitialValues({});
    await show(Consumer(
      builder: (context, ref, _) => Scaffold(
        body: Center(child: TextButton(onPressed: () => askAboutReminders(context, ref), child: const Text('ask'))),
      ),
    ));
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    await save(tester, key, 'build/shots/reminders-ask.png', 1);
  });
}
