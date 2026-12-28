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
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/fair/picture_post.dart';
import 'package:namer_app/fair/skelter_screen.dart';
import 'package:namer_app/fair/turn_news.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/word_bridge.dart';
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
      {bool reduce = false,
      List<String>? seen,
      double text = 1.15,
      String current = 'p1',
      List<PhoneBridge> bridges = const [],
      List<Post> posts = const [],
      Slide? slide}) async {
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
      if (bridges.isNotEmpty) FairPhoneController.prefsKey: jsonEncode([for (final b in bridges) b.toJson()]),
      if (slide != null) FairPhoneSlideController.prefsKey: jsonEncode(PhoneSlide(slide: slide).toJson()),
      if (posts.isNotEmpty) 'fairPhonePosts': jsonEncode([for (final p in posts) PhonePost(post: p).toJson()]),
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

  testWidgets('it plays by itself, Later winds it into the Today bar, and it never plays again', (tester) async {
    await open(tester, [theirTurn()]);
    await until(tester, k('turn-scene'), 10);
    var ms = 0;
    for (final to in [250, 1000, 1700, 2500, 3100, 3500, 4150, 4800, 5350]) {
      await tester.pump(Duration(milliseconds: to - ms));
      ms = to;
      await shot(tester, 'in-$to');
    }
    await wait(tester, 5);
    await shot(tester, 'card');
    expect(find.text('Mia pulled 5 steps!'), findsOneWidget);
    expect(k('turn-scene-them'), findsOneWidget);
    expect(k('turn-scene-me'), findsOneWidget);
    await tester.tap(k('turn-scene-later'));
    await tester.pump();
    ms = 0;
    for (final to in [350, 900, 1400, 1800]) {
      await tester.pump(Duration(milliseconds: to - ms));
      ms = to;
      await shot(tester, 'out-$to');
    }
    await wait(tester, 20);
    await shot(tester, 'home');
    expect(k('turn-scene'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('A game waits for you')), findsOneWidget);
    // The bars are back, and the turn still waits.
    await tester.tap(find.text('Me').last);
    await wait(tester);
    await tester.tap(find.text('Play').last);
    await wait(tester);
    expect(k('turn-scene'), findsNothing);
    expect(app(tester).read(fairPhoneTugProvider).single.waitingOn('p1'), isTrue);
    expect((await SharedPreferences.getInstance()).getStringList('tugScenesSeen'), ['phone:t1:turn']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap skips to the card, and Pull now opens your round', (tester) async {
    await open(tester, [theirTurn()]);
    await until(tester, k('turn-scene'), 10);
    expect(k('turn-scene-card'), findsNothing);
    await tester.tap(k('turn-scene'));
    await tester.pump();
    expect(k('turn-scene-card'), findsOneWidget);
    await tester.tap(k('turn-scene-now'));
    await wait(tester);
    expect(find.byType(TugScreen), findsOneWidget);
    expect(find.text('Long words pull harder. You have 90 seconds.'), findsOneWidget);
    Navigator.of(tester.element(find.byType(TugScreen))).pop();
    await wait(tester);
    expect(k('turn-scene'), findsNothing);
    expect(k('home-build').hitTestable(), findsOneWidget);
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
    await until(tester, k('turn-scene-card'));
    await shot(tester, 'end');
    expect(find.text('Mia pulled 1 step!'), findsOneWidget);
    expect(find.textContaining('You win!'), findsOneWidget);
    expect(find.text('See the end'), findsOneWidget);
    await tester.tap(k('turn-scene-later'));
    await wait(tester);
    expect(k('turn-scene'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('of several only the newest plays; none for your own turn, a match not begun, or one already seen',
      (tester) async {
    await open(tester, [theirTurn('old').withTime(5), theirTurn('new').withTime(9)]);
    await until(tester, k('turn-scene'), 10);
    expect((await SharedPreferences.getInstance()).getStringList('tugScenesSeen'), ['phone:old:turn', 'phone:new:turn']);
    await tester.tap(k('turn-scene'));
    await tester.pump();
    await tester.tap(k('turn-scene-later'));
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);

    // Mia, who has pulled, sees nothing.
    await tester.pumpWidget(const SizedBox());
    await open(tester, [theirTurn()], current: 'p2');
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, [tugGame('t2', seats: _seats, first: 1)]);
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, [theirTurn()], seen: ['phone:t1:turn']);
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Future<void> play(WidgetTester tester, String name, List<int> at) async {
    await until(tester, k('turn-scene'), 10);
    var ms = 0;
    for (final to in at) {
      await tester.pump(Duration(milliseconds: to - ms));
      ms = to;
      await shot(tester, '$name-$to');
    }
    await wait(tester, 5);
    await shot(tester, '$name-card');
  }

  testWidgets('Word Bridge: the planks they laid drop into place', (tester) async {
    await open(tester, const [], bridges: [
      const PhoneBridge(
        id: 'b1',
        seats: ['p2', 'p1'],
        game: BridgeGame(length: 5, hands: [['N'], ['A', 'I']], turn: 1, planks: [
          Plank('T', 0, 0), Plank('R', 0, 0), Plank('A', 1, 1), Plank('I', 0, 2), Plank('N', 0, 2), //
        ]),
      ),
    ]);
    await play(tester, 'bridge', [2500, 3500, 4100]);
    expect(find.text('The bridge is built!'), findsOneWidget);
    await tester.tap(k('turn-scene-later'));
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Word Bridge: halfway, your turn', (tester) async {
    await open(tester, const [], bridges: [
      const PhoneBridge(
        id: 'b2',
        seats: ['p2', 'p1'],
        game: BridgeGame(length: 6, hands: [['N'], ['A', 'I', 'S']], turn: 1, planks: [Plank('T', 0, 0), Plank('R', 0, 0)]),
      ),
    ]);
    await play(tester, 'bridge2', [3500, 4000]);
    expect(find.text('Mia laid 2 planks!'), findsOneWidget);
    expect(find.text('Lay planks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Picture Post: their postcard flies over; and a sent one comes back spelled', (tester) async {
    const card = Post(id: 'x1', from: 'p2', to: 'p1', word: 'CAT', offered: ['cat'], sent: ['cat'], letters: 'CATS');
    await open(tester, const [], posts: [card]);
    await play(tester, 'post', [2300, 2600, 3000]);
    expect(find.text('Mia sent you a postcard!'), findsOneWidget);
    expect(find.text('Spell it'), findsOneWidget);
    expect(k('turn-scene-postcard'), findsOneWidget);
    await tester.tap(k('turn-scene-later'));
    await wait(tester, 30);
    expect(k('turn-scene'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, const [], posts: [
      const Post(id: 'x2', from: 'p1', to: 'p2', word: 'CAT', offered: ['cat'], sent: ['cat'], letters: 'CATS', done: true, spelled: true),
    ]);
    await until(tester, k('turn-scene'), 10);
    await tester.tap(k('turn-scene'));
    await tester.pump();
    expect(find.text('Mia spelled your word!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Helter Skelter', () {
    SlideStep step(String word, String by) => SlideStep(word: word, by: by, at: DateTime.now().millisecondsSinceEpoch);
    Slide slide(List<SlideStep> steps) => Slide(id: 'k1', top: 'CAT', bottom: 'DOG', par: 3, steps: steps);

    test('news when they stepped last and you are on it, or they have just begun', () {
      final mia = Player(id: 'p2', name: 'Mia', colorIndex: 1);
      SlideNews? news(Slide? s, [Iterable<String> seen = const []]) =>
          slideNews(s, 'p1', seen, DateTime.now(), (id) => id == 'p2' ? mia : null);
      expect(news(null), isNull);
      expect(news(slide(const [])), isNull);
      expect(news(slide([step('COT', 'p1')])), isNull);
      expect(news(slide([step('COT', 'p2')]))!.headline, 'Mia slid down to COT!');
      expect(news(slide([step('COT', 'p1'), step('DOT', 'p2')]))!.key, 'slide:k1:2');
      expect(news(slide([step('COT', 'p2'), step('DOT', 'p3')])), isNull, reason: 'somebody gone');
      final done = slide([step('COT', 'p1'), step('COG', 'p1'), step('DOG', 'p2')]);
      expect(news(done)!.headline, 'Mia finished the slide!');
      expect(news(done, ['k1']), isNull);
    });

    testWidgets('their word flies over, and Slide now opens the slide', (tester) async {
      await open(tester, const [], slide: slide([step('COT', 'p2')]));
      await play(tester, 'slide', [2300, 2600, 3000]);
      expect(find.text('Mia slid down to COT!'), findsOneWidget);
      expect(k('turn-scene-word'), findsOneWidget);
      await tester.tap(k('turn-scene-now'));
      await wait(tester);
      expect(find.byType(SkelterScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
