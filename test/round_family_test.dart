// Pass it on in an online family of four, through the whole app on the fake
// server: a drawing to guess, handing it on, how it went round, and starting a
// new one from the Carnival. SHOTS=1 also writes build/shots/rf-*.png.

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
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/play/round_game.dart';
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

  testWidgets('a drawing goes round the whole family', (tester) async {
    late FakeFamily f;
    final today = dailyDateKey(DateTime.now());
    await tester.runAsync(() async {
      await loadWordList();
      await loadNotForKids();
      f = await fakeFamily(4);
      final order = [for (final i in [1, 0, 2, 3]) f.uid(i)];
      await f.members[1].changeRound(
          f.id, 'pass_1', (_) => PassRound(id: 'pass_1', order: order, word: 'SNAIL', steps: [PassStep.drew(f.uid(1), ink)]));
    });
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0], neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('BARN').toJson()),
      'wordLevel': 'wordsmith',
      'reduceMotion': true,
      // Home played the turn already.
      'tugScenesSeen': ['round:pass_1:turn1'],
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
        File('build/shots/rf-$name.png')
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
    expect(find.text('$name passed you a drawing!'), findsOneWidget);
    await shot('1-family');
    await tap(at('family-do'));
    expect(find.text('What did I draw?'), findsOneWidget);
    await shot('2-guess');

    // Only real words go on.
    await tester.enterText(find.byType(TextField), 'xqzzy');
    await tester.pump();
    await tap(at('pass-send'));
    expect(find.textContaining("I don't know that word"), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'swirl');
    await tester.pump();
    await tap(at('pass-send'));
    expect(find.textContaining('On its way!'), findsOneWidget);
    await shot('3-waiting');
    await tap(at('play-done'));

    // The others go on, and it comes back as a surprise.
    await tester.runAsync(() async {
      final now = await f.members[2].changeRound(
          f.id, 'pass_1', (r) => (r! as PassRound).withStep(PassStep.drew(f.uid(2), ink)));
      expect((now! as PassRound).lastWord, 'SWIRL');
      await f.members[3].changeRound(
          f.id, 'pass_1', (r) => (r! as PassRound).withStep(PassStep.guessed(f.uid(3), 'SNAKE')));
    });
    await settle();
    // (Home may play it as a scene first.)
    if (find.text('Later').evaluate().isNotEmpty) await tap(find.text('Later'));
    await goToHomePage(tester, 'Family');
    await settle();
    expect(find.text('It went all the way round!'), findsOneWidget);
    await tap(at('family-do'));
    expect(find.text('How it went round!'), findsOneWidget);
    expect(find.text('SNAIL turned into SNAKE!'), findsOneWidget);
    expect(at('play-coins'), findsOneWidget);
    await shot('4-end');

    // Again: a new one, started by me.
    await tap(at('round-again'));
    expect(at('draw-other-word'), findsOneWidget);
    final finger = await tester.startGesture(tester.getCenter(at('draw-paper')));
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(Offset(6 * math.cos(i / 6), 6 * math.sin(i / 6)));
    }
    await finger.up();
    await settle();
    await shot('5-draw');
    await tap(at('draw-send'));
    expect(find.textContaining('On its way!'), findsOneWidget);
    final rounds = (await tester.runAsync(() => f.members[1].watchRounds(f.id).first))!;
    expect(rounds.where((r) => !r.done).single.order.first, f.uid(0));
    await tap(at('play-done'));

    // And the Carnival.
    await tap(at('play-together'));
    expect(at('fair-card-pass'), findsOneWidget);
    await shot('6-carnival');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
