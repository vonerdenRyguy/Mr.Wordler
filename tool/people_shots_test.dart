import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_view.dart';
import 'package:namer_app/players/player_summary.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/climb_view.dart';
import 'package:namer_app/screens/person_maker.dart';
import 'package:namer_app/screens/players_screens.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Pictures of the characters and their maker, to build/shots/people-*.png:
//   flutter test tool/people_shots_test.dart

const _phone = Size(411, 891), _little = Size(360, 640);
const _me = Player(id: 'p1', name: 'Ryan', colorIndex: 1, look: '1,short,2,smile,none,tile,5,cap,0,none');
const _names = ['Ryan', 'Brocc', 'Max', 'Nana', 'Leo', 'Pop', 'Zoe', 'Ana'];

Future<void> _shot(WidgetTester tester, String name, Widget app, Size size, double text,
    {Future<void> Function()? act}) async {
  tester.view.physicalSize = size * 2.5;
  tester.view.devicePixelRatio = 2.5;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: app));
  await tester.pump(const Duration(seconds: 1));
  await act?.call();
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(tester.takeException(), isNull);
  await tester.runAsync(() async {
    final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/shots/people-$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _app(Widget home) =>
    ProviderScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: home));

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    PeopleArt.enabled = true;
    SharedPreferences.setMockInitialValues({});
  });

  for (final (name, tab, size, text) in [
    ('people', 'people', _phone, 1.15),
    ('hair', 'hair', _phone, 1.15),
    ('face', 'face', _phone, 1.15),
    ('clothes', 'clothes', _phone, 1.15),
    ('hats', 'hat', _phone, 1.15),
    ('glasses', 'glasses', _phone, 1.15),
    ('little', 'hat', _little, 1.7),
  ]) {
    testWidgets('maker $name', (tester) async {
      await _shot(tester, 'maker-$name', _app(PersonMaker(player: _me, onRename: () async => null)), size, text,
          act: () => tester.tap(find.byKey(ValueKey('person-tab-$tab'))));
    });
  }

  testWidgets('round', (tester) async {
    final r = math.Random(4);
    await _shot(
        tester,
        'round',
        _app(Scaffold(
          body: SafeArea(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (i, n) in _names.indexed)
                PlayerAvatar(player: Player(id: 'x$i', name: n, colorIndex: i % 6), size: 84),
              for (var i = 0; i < 16; i++)
                PlayerAvatar(
                    player: Player(id: 'y$i', name: 'S', colorIndex: i % 6, look: PersonLook.surprise(r).code), size: 84),
              for (final (i, n) in _names.indexed)
                PlayerAvatar(player: Player(id: 'x$i', name: n, colorIndex: i % 6), size: 34),
            ]),
          ),
        )),
        _phone,
        1);
  });

  testWidgets('family climb', (tester) async {
    final r = math.Random(9);
    await _shot(
        tester,
        'climb',
        _app(Scaffold(
          body: ClimbHero(
            title: 'Our family',
            topPadding: 60,
            streak: 3,
            lanternLit: .4,
            reduceMotion: true,
            nextLine: 'Next: Ribbon River',
            onPerson: (_) {},
            people: [
              for (final (i, n) in _names.take(6).indexed)
                ClimbPerson(
                    uid: n,
                    name: i == 0 ? 'You' : n,
                    letter: n[0],
                    look: i == 0 ? _me.person : PersonLook.surprise(r),
                    color: kPlayerColors[i % 6],
                    band: const [Band.whisperWoods, Band.meadow, Band.sunnyShore, Band.meadow, Band.ruinHills, Band.ribbonRiver][i],
                    played: i.isEven,
                    me: i == 0),
            ],
          ),
        )),
        _phone,
        1.15);
  });

  testWidgets('add player', (tester) async {
    await _shot(tester, 'add', _app(const AddPlayerScreen(editing: _me)), _phone, 1.15);
  });

  for (final (name, tab) in [('home', null), ('me', 'Me')]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({
        SettingsController.homeIntroSeenKey: true,
        PlayersController.prefsKey: jsonEncode({'players': [_me.toJson()], 'currentId': 'p1', 'nextNumber': 2}),
        'wordLevel': 'wordsmith',
      });
      await tester.runAsync(GlobeArt.load);
      await _shot(tester, name,
          ProviderScope(child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp())), _phone, 1.15,
          act: () async {
        await tester.pump(const Duration(seconds: 1));
        if (tab != null) await tester.tap(find.text(tab).last);
      });
    });
  }
}
