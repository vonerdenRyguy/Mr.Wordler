// The whole app as one person of an online family on the fake server, for tests
// that play through it. SHOTS=1 also writes pictures to build/shots.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart' show dailyDateKey;
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'widget_test.dart' show loadAppFonts;

final shots = Platform.environment['SHOTS'] == '1';

/// For setUpAll.
Future<void> loadForShots() async {
  await loadAppFonts();
  if (!shots) return;
  TestWidgetsFlutterBinding.ensureInitialized();
  await GlobeArt.load();
  await GlobeArt.loadCloseUp();
  PeopleArt.enabled = true;
  var dir = File(Platform.resolvedExecutable).parent;
  while (!File('${dir.path}/material_fonts/materialicons-regular.otf').existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
    if (Directory('${dir.path}/artifacts').existsSync()) dir = Directory('${dir.path}/artifacts');
  }
  final icons = File('${dir.path}/material_fonts/materialicons-regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)))).load();
  }
}

class FamilyApp {
  FamilyApp(this.tester, this.f, this.who, this.pictures);

  final WidgetTester tester;
  final FakeFamily f;

  /// Whose phone it is.
  final int who;

  /// What the pictures' names start with.
  final String pictures;
  final _key = GlobalKey();

  Future<void> open({Map<String, Object> saved = const {}, double text = 1.15}) async {
    final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[who], neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('BARN').toJson()),
      'wordLevel': 'wordsmith',
      'reduceMotion': true,
      'dailyChallengeData': jsonEncode({'lastPlayedDateKey': dailyDateKey(DateTime.now()), 'streak': 1}),
      ...saved,
    });
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(RepaintBoundary(
      key: _key,
      child: ProviderScope(
        overrides: [
          wordsOfTheDayProvider.overrideWith((ref) async => words),
          familyBackendFactoryProvider.overrideWithValue((id) async => f.members[who]),
          wordCheckProvider.overrideWithValue((w) async => w == 'BARN'),
        ],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ),
    ));
    await settle();
    await family();
  }

  Future<void> family() async {
    // (Home may play a turn as a scene first.)
    if (find.text('Later').evaluate().isNotEmpty) await tap(find.text('Later'));
    await goToHomePage(tester, 'Family');
    await settle();
  }

  Future<void> settle() async {
    for (var i = 0; i < 30; i++) {
      if (i % 10 == 0) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(String name) async {
    if (!shots) return;
    await tester.runAsync(() async {
      final image = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/$pictures-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Finder at(String k) => find.byKey(ValueKey(k));

  Future<void> tap(Finder what) async {
    await tester.tap(what);
    await settle();
  }

  Future<void> type(Finder box, String text) async {
    await tester.enterText(box, text);
    await tester.pump();
  }

  /// Something the others do, or a look at the server.
  Future<T> away<T>(Future<T> Function() what) async => (await tester.runAsync(what)) as T;

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  }
}
