// Hide the hen and Draw it in an online family of three, through the whole app
// on the fake server: what the Family tab hands you, finding, drawing, and the
// drawing hanging in the village. SHOTS=1 also writes build/shots/pf-*.png.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/play/draw_screens.dart';
import 'package:namer_app/play/hen_screens.dart';
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'widget_test.dart' show loadAppFonts;

final _shots = Platform.environment['SHOTS'] == '1';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    if (_shots) {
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
  });
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());
  final ink = InkText.write([
    InkLine(1, [for (var a = 0.0; a < 14; a += .25) (.42 + .021 * a * math.cos(a), .5 + .016 * a * math.sin(a))]),
    const InkLine(3, [(.1, .72), (.25, .745), (.5, .75), (.7, .74), (.84, .71), (.87, .6), (.88, .47), (.84, .36)]),
  ]);

  testWidgets('a hen to find, a picture to draw, and one that hangs', (tester) async {
    late FakeFamily f;
    final today = dailyDateKey(DateTime.now());
    await tester.runAsync(() async {
      f = await fakeFamily(3);
      for (var i = 0; i < 3; i++) {
        final slot = (await f.members[i].claimSlot(f.id))!, a = slotAngle(slot);
        final start = (kLanternRow + (kHarborDistance - 10) * math.cos(a)).round() * kPlanetBoard +
            (kLanternCol + (kHarborDistance - 10) * math.sin(a)).round();
        await f.members[i].putLand(f.id,
            FamilyLand(uid: f.uid(i), slot: slot, letters: {for (final (k, l) in 'BARN'.split('').indexed) start + k: l}, buildings: [
              (word: 'BARN', cells: [for (var k = 0; k < 4; k++) start + k]),
            ]));
        await f.members[i].setSeen(f.id, today);
      }
      final me = f.uid(0), other = f.uid(1);
      await f.members[1].createPlay(f.id,
          PlayTurn.hen(id: playId(PlayKind.hen, me, other, 1), from: other, to: me, place: 'BARN', x: 24, y: -34));
      final drawing = PlayTurn.drawing(
          id: playId(PlayKind.draw, me, other, 1), from: other, to: me, word: 'SNAIL', letters: 'LIANSEBR', ink: ink);
      await f.members[1].createPlay(f.id, drawing);
      await f.members[0].finishPlay(f.id, drawing.id, 1);
    });
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0], neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('BARN').toJson()),
      'wordLevel': 'wordsmith',
      'reduceMotion': true,
      'safetySeen': true,
      // Home played the turns already.
      'tugScenesSeen': ['play:${playId(PlayKind.hen, f.uid(0), f.uid(1), 1)}:sent'],
      'dailyChallengeData': jsonEncode({'lastPlayedDateKey': today, 'streak': 1}),
    });
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          wordsOfTheDayProvider.overrideWith((ref) async => words),
          familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0]),
          wordCheckProvider.overrideWithValue((w) async => w == 'BARN'),
        ],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        if (i % 10 == 0) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      if (!_shots) return;
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/pf-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    Finder at(String k) => find.byKey(ValueKey(k));
    Future<void> tap(Finder what) async {
      await tester.tap(what);
      await settle();
    }

    await settle();
    await goToHomePage(tester, 'Family');
    await settle();
    final name = (await tester.runAsync(() => f.members[0].watchFamily(f.id).first))!.member(f.uid(1))!.name;
    expect(find.text('$name hid the hen in your village!'), findsOneWidget);
    await shot('1-family');

    // Finding her.
    await tap(at('family-do'));
    expect(find.byType(FindHenScreen), findsOneWidget);
    Offset spot(num x, num y) => Offset(411 / 2 + x * 4.11, 891 * .54 + y * 4.11);
    await tester.tapAt(spot(-25, 25));
    await settle();
    expect(find.text('Cold'), findsOneWidget);
    await tester.tapAt(spot(24, -33));
    await settle();
    expect(find.text('Found her! She was behind the barn.'), findsOneWidget);
    expect(find.text('You: 2 looks.'), findsOneWidget);
    expect(at('play-coins'), findsOneWidget);
    await shot('2-found');
    final hen = (await tester.runAsync(() => f.members[1].watchPlays(f.id).first))!.firstWhere((t) => t.kind == PlayKind.hen);
    expect((hen.done, hen.tries), (true, 2));

    // My turn to hide her, in their village.
    await tap(at('hen-my-turn'));
    expect(find.textContaining("This is $name's village."), findsOneWidget);
    await tap(at('hen-spot-1'));
    await tap(at('hen-hide'));
    expect(find.text('Hidden! Now $name has to find her.'), findsOneWidget);
    await tap(at('play-done'));

    // The Family tab has something new to make, for the other one now.
    await shot('3-family');
    final step = tester.widget<Text>(find.descendant(of: at('family-next'), matching: find.byType(Text)).first).data!;
    expect(step, isNot(contains(name)));

    // Somebody's page has both games.
    await tap(at('person-${f.uid(2)}'));
    await shot('4-person');
    await tap(at('plot-draw'));
    expect(find.byType(DrawScreen), findsOneWidget);
    final finger = await tester.startGesture(tester.getCenter(at('draw-paper')));
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(Offset(6 * math.cos(i / 6), 6 * math.sin(i / 6)));
    }
    await finger.up();
    await settle();
    await shot('5-draw');
    // Leaving asks first.
    await tester.tap(find.byTooltip('Back'));
    await settle();
    expect(find.text('Leave your drawing?'), findsOneWidget);
    await tap(find.text('Keep playing'));
    await tap(at('draw-send'));
    expect(find.textContaining('On its way!'), findsOneWidget);
    await tap(at('play-done'));
    await tap(find.byTooltip('Back'));

    // And the Games page.
    await tap(at('play-together'));
    expect(at('fair-card-hen'), findsOneWidget);
    await tester.ensureVisible(at('fair-card-draw'));
    await settle();
    await shot('6-games');
    await tap(at('fair-play-draw'));
    expect(find.text('Who is it for?'), findsOneWidget);
    await tap(at('play-with-${f.uid(2)}'));
    expect(find.text('Still a secret!'), findsOneWidget);
    await tap(find.text('Good to know'));
    await tap(find.byTooltip('Back'));

    // The one I guessed hangs by the barn.
    await goToHomePage(tester, 'Play');
    await settle();
    await tap(at('home-globe'));
    await settle();
    if (find.text('Hooray!').evaluate().isNotEmpty) await tap(find.text('Hooray!'));
    await settle();
    await shot('7-village');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
