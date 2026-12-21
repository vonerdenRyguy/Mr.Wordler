// Someone's tug of war turn plays as a scene on Home's planet, once, and you
// pull now or later (2026-12-21). SHOTS=1 saves pictures to build/shots/tug-*.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/game/board_turn.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/players/family_widgets.dart' show playerPickedProvider;
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _n = kPlanetBoard;
const _seats = [('p2', 'Mia', WordLevel.explorer), ('p1', 'Leo', WordLevel.explorer)];
const _pulls = [TugPlay(4, 'TRAIN', 2), TugPlay(9, 'RAIN', 1), TugPlay(20, 'STAIN', 2)];

String _village(List<(String, int, int, bool)> words) {
  final board = List<String?>.filled(_n * _n, null), used = <int>{};
  for (final (w, r, c, down) in words) {
    for (var i = 0; i < w.length; i++) {
      final at = boardIndexAtScreen(440 + r + (down ? i : 0), 238 + c + (down ? 0 : i), harborTurn(0), _n);
      board[at] = w[i];
      used.add(at);
    }
  }
  return jsonEncode(VillageSaveData(
    boardCells: board,
    rackCells: List.filled(10, 'E'),
    pool: List.filled(60, 'E'),
    dealtLetters: [for (final c in used) board[c]!, ...List.filled(10, 'E')],
    lastCashedOutScore: 0,
    planetSlot: 0,
    landSlots: const {0},
    tidiedLoose: true,
    joinRule: true,
    homesPaid: const [9, 9, 9, 9, 9],
    everUsed: used,
    everWords: {for (final w in words) w.$1},
    levelTreats: {for (var i = 1; i < 60; i++) i},
    bandsReached: const {0, 1, 2, 3, 4, 5, 6, 7},
    turn: harborTurn(0),
    cleared: FogMap.empty().clearAround(used.toList(), radius: 6).toBase64(),
  ).toJson());
}

void main() {
  setUpAll(loadAppFonts);
  final shots = Platform.environment['SHOTS'] == '1';

  Future<void> wait(WidgetTester tester, [int times = 10, int ms = 100]) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(Duration(milliseconds: ms));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/tug-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> open(WidgetTester tester, List<TugGame> games,
      {bool reduce = false, List<String>? seen, double text = 1.15, String current = 'p1'}) async {
    tugPhone(tester, const Size(411, 914), text);
    SharedPreferences.setMockInitialValues({
      'homeIntroSeen': true,
      'wordLevel': 'explorer',
      'p2_wordLevel': 'explorer',
      'reduceMotion': reduce,
      'showTips': false,
      if (seen != null) 'tugScenesSeen': seen,
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Leo', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Mia', 'colorIndex': 1},
        ],
        'currentId': current,
        'nextNumber': 3,
      }),
      FairPhoneTugController.prefsKey: jsonEncode([for (final g in games) PhoneTug(game: g).toJson()]),
      'infiniteEstateVillageSave': _village(const [('GARDEN', 5, 13, true), ('RAN', 8, 12, false), ('DOVE', 8, 13, false)]),
      'p2_infiniteEstateVillageSave': _village(const [('SHELL', 5, 13, true), ('HUT', 5, 9, false), ('EEL', 7, 13, false)]),
    });
    if (shots) await tester.runAsync(GlobeArt.load);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => true),
        tugRulesProvider.overrideWith((ref) async => tugRules),
        playerPickedProvider.overrideWith((ref) => true),
      ],
      child: ChangeNotifierProvider(
          create: (_) => ThemeNotifier(), child: const RepaintBoundary(key: ValueKey('all'), child: MyApp())),
    ));
    await wait(tester, 4, 20);
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  Future<void> until(WidgetTester tester, Finder f, [int ms = 40]) async {
    for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
      await wait(tester, 1, ms);
    }
    expect(f, findsOneWidget);
  }

  ProviderContainer app(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  TugGame theirTurn([String id = 't1']) => tugGame(id, seats: _seats, one: _pulls, done0: true);

  testWidgets('it plays by itself, Later winds it into the Games button, and it never plays again', (tester) async {
    await open(tester, [theirTurn()]);
    await until(tester, k('tug-scene'), 10);
    var ms = 0;
    for (final to in [250, 1000, 1700, 2500, 3100, 3500, 4150, 4800, 5350]) {
      await tester.pump(Duration(milliseconds: to - ms));
      ms = to;
      await shot(tester, 'in-$to');
    }
    await wait(tester, 5);
    await shot(tester, 'card');
    expect(find.text('Mia pulled 5 steps!'), findsOneWidget);
    expect(k('tug-scene-them'), findsOneWidget);
    expect(k('tug-scene-me'), findsOneWidget);
    await tester.tap(k('tug-scene-later'));
    await tester.pump();
    ms = 0;
    for (final to in [350, 900, 1400, 1800]) {
      await tester.pump(Duration(milliseconds: to - ms));
      ms = to;
      await shot(tester, 'out-$to');
    }
    await wait(tester, 20);
    await shot(tester, 'home');
    expect(k('tug-scene'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Games, [1-9]')), findsOneWidget);
    // The bars are back, and the turn still waits.
    await tester.tap(find.text('Me').last);
    await wait(tester);
    await tester.tap(find.text('Play').last);
    await wait(tester);
    expect(k('tug-scene'), findsNothing);
    expect(app(tester).read(fairPhoneTugProvider).single.waitingOn('p1'), isTrue);
    expect((await SharedPreferences.getInstance()).getStringList('tugScenesSeen'), ['phone:t1:turn']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap skips to the card, and Pull now opens your round', (tester) async {
    await open(tester, [theirTurn()]);
    await until(tester, k('tug-scene'), 10);
    expect(k('tug-scene-card'), findsNothing);
    await tester.tap(k('tug-scene'));
    await tester.pump();
    expect(k('tug-scene-card'), findsOneWidget);
    await tester.tap(k('tug-scene-now'));
    await wait(tester);
    expect(find.byType(TugScreen), findsOneWidget);
    expect(find.text('Your round: 90 seconds'), findsOneWidget);
    Navigator.of(tester.element(find.byType(TugScreen))).pop();
    await wait(tester);
    expect(k('tug-scene'), findsNothing);
    expect(k('home-my-village').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a match they finished shows who won, with Reduce motion at once', (tester) async {
    await open(tester, [
      tugGame('t1',
          seats: const [('p1', 'Leo', WordLevel.explorer), ('p2', 'Mia', WordLevel.explorer)],
          one: _pulls,
          two: const [TugPlay(3, 'TEA', 1)],
          done0: true,
          done1: true),
    ], reduce: true, text: 1.6);
    await until(tester, k('tug-scene-card'));
    await shot(tester, 'end');
    expect(find.text('Mia pulled 1 step!'), findsOneWidget);
    expect(find.textContaining('You win!'), findsOneWidget);
    expect(find.text('See the end'), findsOneWidget);
    await tester.tap(k('tug-scene-later'));
    await wait(tester);
    expect(k('tug-scene'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('of several only the newest plays; none for your own turn, a match not begun, or one already seen',
      (tester) async {
    await open(tester, [theirTurn('old').withTime(5), theirTurn('new').withTime(9)]);
    await until(tester, k('tug-scene'), 10);
    expect((await SharedPreferences.getInstance()).getStringList('tugScenesSeen'), ['phone:old:turn', 'phone:new:turn']);
    await tester.tap(k('tug-scene'));
    await tester.pump();
    await tester.tap(k('tug-scene-later'));
    await wait(tester, 30);
    expect(k('tug-scene'), findsNothing);

    // Mia, who has pulled, sees nothing.
    await tester.pumpWidget(const SizedBox());
    await open(tester, [theirTurn()], current: 'p2');
    await wait(tester, 30);
    expect(k('tug-scene'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, [tugGame('t2', seats: _seats, first: 1)]);
    await wait(tester, 30);
    expect(k('tug-scene'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, [theirTurn()], seen: ['phone:t1:turn']);
    await wait(tester, 30);
    expect(k('tug-scene'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
