import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/board_turn.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/garden_job.dart';
import 'package:namer_app/villagers/planet_news.dart';
import 'package:namer_app/villagers/planet_news_phone.dart';
import 'package:namer_app/screens/planet_news_painter.dart' show NewsStayPainter;
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/screens/homes_screens.dart' show HousePlotMark;
import 'package:namer_app/screens/villagers_screens.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/word_asks.dart' show openAsksProvider;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

// Helping in the Garden, played through in the app (spec-42). Set SHOTS=1 to
// save pictures to build/shots/garden-*.png.
const _n = kPlanetBoard;
const _village = [
  // No block of letters around GARDEN, or it would be part of a house.
  ('ANT', 10, 12, false), ('ALB', 10, 12, true), ('GARDEN', 5, 13, true), //
  ('BRIDGE', 12, 12, false), ('RAN', 12, 13, true), ('SIN', 14, 11, false), ('DROVE', 12, 15, true),
  ('VIDEO', 15, 15, false), ('GET', 11, 17, true), ('TRAIN', 13, 17, false),
];

void main() {
  setUpAll(loadAppFonts);
  // (Loaded once and shared: begun inside one test, the next would wait forever.)
  setUpAll(loadWordList);
  setUpAll(loadNotForKids);
  final shots = Platform.environment['SHOTS'] == '1';

  Future<void> wait(WidgetTester tester, [int times = 10]) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    }
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/garden-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> open(WidgetTester tester,
      {String level = 'explorer', int hearts = 1, int part = 0, Map<String, Object>? garden, double text = 1, bool people = true, bool news = false, bool couple = false,
      List<(String, int, int, bool)> village = _village, List<String> also = const []}) async {
    final board = List<String?>.filled(_n * _n, null), used = <int>{};
    for (final (w, r, c, down) in village) {
      for (var i = 0; i < w.length; i++) {
        final at = boardIndexAtScreen(440 + r + (down ? i : 0), 238 + c + (down ? 0 : i), harborTurn(0), _n);
        board[at] = w[i];
        used.add(at);
      }
    }
    final words = {for (final w in village) w.$1};
    SharedPreferences.setMockInitialValues({
      'homeIntroSeen': true,
      'wordLevel': level,
      if (garden != null) 'gardenData': jsonEncode(garden),
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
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
        builtChests: 9,
        everUsed: used,
        everWords: words,
        levelTreats: {for (var i = 1; i < 60; i++) i},
        bandsReached: const {0, 1, 2, 3, 4, 5, 6, 7},
        turn: harborTurn(0),
        discoveredWords: identical(village, _village) ? const {'GARDEN'} : words,
        regionsDone: const {0, 1, 2, 3, 4, 5, 6, 7},
        villagers: VillagerBook([if (people) Villager(id: 'v3', name: 'Pip', cell: used.first, hearts: hearts, part: part, partner: couple ? 'v4' : null),
          for (final (i, n) in also.indexed) Villager(id: 'v${4 + i}', name: n, cell: used.last, hearts: couple ? hearts : 0, partner: couple ? 'v3' : null),
        ], news ? const TownNotes() : const TownNotes(news: NewsMemory(on: '2999-01-01'), show: PlanetNewsMemory(on: '2999-01-01'))),
        cleared: FogMap.empty().clearAround(used.toList(), radius: 6).toBase64(),
      ).toJson()),
    });
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(GlobeArt.load);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) async => words.contains(w))],
      child: ChangeNotifierProvider(
          create: (_) => ThemeNotifier(), child: const RepaintBoundary(key: ValueKey('all'), child: MyApp())),
    ));
    await wait(tester);
  }

  // (The village loads in its own time, longer on a busy computer.)
  Future<void> until(WidgetTester tester, Finder f) async {
    for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
      await wait(tester, 4);
    }
  }

  Future<void> toPlanetFromWords(WidgetTester tester) async {
    await until(tester, find.byKey(const ValueKey('words-planet')));
    await wait(tester, 4); // (the page has slid in)
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await wait(tester);
  }

  Future<void> toPlanet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    await toPlanetFromWords(tester);
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await until(tester, f);
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await wait(tester, 8);
  }

  Finder piece(String p) => find.byKey(ValueKey('garden-piece-$p'));
  ProviderContainer app(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  Future<void> grow(WidgetTester tester, String p) async {
    await tap(tester, piece(p));
    await tap(tester, find.text('Plant it'));
  }

  testWidgets('news waits as a bubble by the newest building, and plays once', (tester) async {
    await open(tester, news: true, also: const ['Nova']);
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    // In Words: the pill.
    await until(tester, find.byKey(const ValueKey('news-pill')));
    await shot(tester, 'news-words');
    await toPlanetFromWords(tester);
    await until(tester, find.byKey(const ValueKey('globe-teller')));
    await shot(tester, 'news-planet');
    expect(find.byKey(const ValueKey('news-pill')), findsNothing, reason: 'the bubble says it already');
    await tap(tester, find.byKey(const ValueKey('globe-teller')));
    await wait(tester);
    expect(find.text('When I have a bubble, tap me. I tell you the news!'), findsOneWidget);
    await shot(tester, 'news-1');
    await tap(tester, find.byKey(const ValueKey('news-next')));
    await shot(tester, 'news-2');
    // (Some days have a picture more, and some days they ask for something to
    // do together instead of a gift.)
    Finder choice(String id) => find.byKey(ValueKey('news-gift-$id'));
    String? first() => ['flowers', 'picnic'].where((id) => choice(id).evaluate().isNotEmpty).firstOrNull;
    for (var i = 0; i < 4 && first() == null; i++) {
      await tap(tester, find.byKey(const ValueKey('news-next')));
    }
    await shot(tester, 'news-3');
    // The choice: a tap beside it goes nowhere.
    await tap(tester, find.byKey(const ValueKey('news-next')));
    final gift = first();
    expect(gift, isNotNull);
    await tap(tester, choice(gift!));
    await tap(tester, find.byKey(const ValueKey('news-next')));
    await wait(tester);
    expect(find.byKey(const ValueKey('news-next')), findsNothing);
    expect(find.byKey(const ValueKey('news-pill')), findsNothing);
    final host = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    final notes = host.villagerBook.value.notes;
    expect(notes.arePals('v3', 'v4'), isTrue);
    expect(notes.news!.pick!.gift, gift);
    expect(notes.news!.things, containsPair('GARDEN', 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Planet News: left halfway it stays on, and pays nothing yet', (tester) async {
    await open(tester, news: true, also: const ['Nova', 'Otto']);
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    await until(tester, find.text('Planet News is on!'));
    final host = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    PlanetNewsMemory? memory() => host.villagerBook.value.notes.show;
    int coins() => app(tester).read(portfolioProvider).currency;
    final before = coins(), saturday = newsSaturday(DateTime.now());
    await tap(tester, find.byKey(const ValueKey('news-pill')));
    await wait(tester);
    expect(find.textContaining('This is Planet News.'), findsOneWidget);
    await shot(tester, 'show-1');
    await tap(tester, find.byKey(const ValueKey('news-close')));
    await wait(tester);
    expect((memory()?.on, memory()?.left, coins()), (null, saturday, before));
  });

  testWidgets('Planet News, watched to the end: it pays once, and what we decided stands in the village', (tester) async {
    await open(tester, news: true, also: const ['Nova', 'Otto']);
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    await until(tester, find.text('Planet News is on!'));
    final host = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    int coins() => app(tester).read(portfolioProvider).currency;
    final before = coins(), saturday = newsSaturday(DateTime.now());
    await tap(tester, find.byKey(const ValueKey('news-pill')));
    await wait(tester);
    for (var i = 0; i < 12 && find.byKey(const ValueKey('news-gift-a')).evaluate().isEmpty; i++) {
      await tap(tester, find.byKey(const ValueKey('news-next')));
      if (i == 0) await shot(tester, 'show-flight');
    }
    await shot(tester, 'show-vote');
    await tap(tester, find.byKey(const ValueKey('news-gift-b')));
    await tap(tester, find.byKey(const ValueKey('news-next')));
    await until(tester, find.text('Thanks for watching!'));
    await shot(tester, 'show-thanks');
    await tap(tester, find.text('Collect'));
    await wait(tester, 20);
    expect(coins(), before + kPlanetNewsCoins);
    expect(find.byKey(const ValueKey('news-pill')), findsNothing);
    final show = host.villagerBook.value.notes.show!;
    expect((show.on, show.stays.single.end, show.unsent), (saturday, 'b', null));
    expect(app(tester).read(phoneNewsProvider)!.votes.values, ['b']);
    // It stands on the planet, and a tap says what it is.
    await toPlanetFromWords(tester);
    final stay = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is NewsStayPainter);
    await until(tester, stay);
    await shot(tester, 'show-stays');
    await tap(tester, stay);
    expect(find.text('From Planet News'), findsOneWidget);
    await shot(tester, 'show-card');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a couple asks for a bigger house, and Build shows where it fits', (tester) async {
    await open(tester, news: true, couple: true, hearts: 3, also: const ['Nova'], village: const [
      ('ANT', 10, 12, false), ('ALB', 10, 12, true), ('BRIM', 12, 12, false), ('RAN', 12, 13, true), ('SIN', 14, 11, false), //
    ]);
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    await tap(tester, find.byKey(const ValueKey('news-pill')));
    await wait(tester);
    await tap(tester, find.byKey(const ValueKey('news-next')));
    await tap(tester, find.byKey(const ValueKey('news-next')));
    await shot(tester, 'house-ask');
    await tap(tester, find.byKey(const ValueKey('news-gift-build')));
    await wait(tester, 20);
    expect(find.byKey(const ValueKey('news-next')), findsNothing);
    final host = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    final want = host.villagerBook.value.notes.want!;
    expect((want.kid, want.plot!.kind), (true, want.kind));
    expect(find.byType(HousePlotMark), findsWidgets);
    expect(find.textContaining('Fill the yellow squares'), findsOneWidget);
    await shot(tester, 'house-plot');
    // Their card has the way back there.
    host.openVillagerCard('v4');
    await wait(tester);
    expect(find.text("Let's build!"), findsOneWidget);
    expect(find.text('We dream of a bigger house! Fill the yellow squares.'), findsOneWidget);
    await shot(tester, 'house-card');
    await tap(tester, find.byKey(const ValueKey('villager-go')));
    await wait(tester);
    expect(find.byType(HousePlotMark), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a card's Let's go! leads straight to the job, from Me and from Words", (tester) async {
    await open(tester);
    // (Who needs what is handed out once the village has been read.)
    for (var i = 0; i < 40 && tester.widget<GlobeView>(find.byType(GlobeView)).needs.isEmpty; i++) {
      await wait(tester, 4);
    }
    await tap(tester, find.text('Me').last);
    await tap(tester, find.byKey(const ValueKey('me-villagers')));
    await tap(tester, find.byKey(const ValueKey('album-v3')));
    expect(find.text('Can you help me in the garden?'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('villager-go')));
    await until(tester, find.textContaining('I planted '));
    expect(find.textContaining('I planted '), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await wait(tester);
    await until(tester, find.byKey(const ValueKey('words-planet')));
    await wait(tester);
    (tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost).openVillagerCard('v3');
    await tap(tester, find.byKey(const ValueKey('villager-go')));
    await until(tester, find.textContaining('I planted '));
    expect(find.textContaining('I planted '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final text in const [1.0, 1.15, 1.6]) {
    testWidgets('a whole garden job at text size $text', (tester) async {
      await open(tester, text: text);
      await shot(tester, 'home-$text');
      expect(tester.widget<GlobeView>(find.byType(GlobeView)).needs, isEmpty, reason: 'Home stays calm');
      await toPlanet(tester);
      await until(tester, find.byKey(const ValueKey('globe-need')));
      await shot(tester, 'badge-$text');
      await tap(tester, find.byKey(const ValueKey('globe-need')));
      await shot(tester, 'card-$text');
      expect(find.text('Pip needs a hand'), findsOneWidget);
      await tap(tester, find.text('Help'));
      await wait(tester);
      await shot(tester, 'ask-$text');
      expect(find.textContaining('I planted PLAY.'), findsOneWidget);
      await tap(tester, find.text('Let\'s grow it'));
      await wait(tester);
      await shot(tester, 'grow-$text');
      // A wrong try costs nothing and says what the piece means.
      await grow(tester, 'UN');
      expect(find.textContaining('UNPLAY isn\'t a word.'), findsOneWidget);
      expect(find.textContaining('UN means "not"'), findsOneWidget);
      await shot(tester, 'wrong-$text');
      await tap(tester, find.text('Hint'));
      expect(find.textContaining('Find the word that means:'), findsOneWidget);
      await grow(tester, 'RE');
      expect(find.text('1 of 3'), findsOneWidget);
      await grow(tester, 'ER');
      await tap(tester, piece('FUL'));
      await shot(tester, 'picked-$text');
      final before = app(tester).read(portfolioProvider).currency;
      await tap(tester, find.text('Plant it'));
      await wait(tester);
      await shot(tester, 'bloom-$text');
      expect(find.text('In bloom!'), findsOneWidget);
      expect(app(tester).read(portfolioProvider).currency, before + kGardenCoins);
      await tap(tester, find.text('Collect'));
      await wait(tester);
      await shot(tester, 'after-$text');
      expect(find.byKey(const ValueKey('globe-need')), findsNothing);
      final g = app(tester).read(gardenProvider)!;
      expect(g.doneToday(DateTime.now()), isTrue);
      expect(g.reviews.single.word, 'REPLAY');
      final save = (await tester.runAsync(SharedPreferences.getInstance))!.getString('infiniteEstateVillageSave')!;
      final pip = VillageSaveData.fromJson(jsonDecode(save) as Map<String, dynamic>).villagers.byId('v3')!;
      expect((pip.hearts, pip.part), (1, 1), reason: 'the second heart takes two days');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('three buildings with a job: one villager asks for one, two villagers for two, under one !', (tester) async {
    const village = [('GARDEN', 5, 13, true), ('BARN', 6, 12, false), ('HOUSE', 9, 9, false)];
    GlobeView globe() => tester.widget<GlobeView>(find.byType(GlobeView));
    await open(tester, village: village);
    await until(tester, find.byType(GlobeView));
    await toPlanet(tester);
    await until(tester, find.byKey(const ValueKey('globe-need')));
    expect(globe().needs, hasLength(1));
    expect(globe().needs.single.who, 'v3');
    await wait(tester, 30);
    await shot(tester, 'one-waits');

    await tester.pumpWidget(const SizedBox());
    await open(tester, village: village, also: ['Mo']);
    await until(tester, find.byType(GlobeView));
    await toPlanet(tester);
    await until(tester, find.byKey(const ValueKey('globe-need')));
    expect({for (final n in globe().needs) n.who}, {'v3', 'v4'});
    expect({for (final n in globe().needs) n.run}, hasLength(2));
    await wait(tester, 30);
    await shot(tester, 'two-wait');
    // Only one of them has a !, and once you went to see them, nobody has.
    final marks = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('globe-need'));
    expect(marks, findsOneWidget);
    await tap(tester, marks);
    await tester.binding.handlePopRoute();
    await wait(tester);
    await wait(tester, 30);
    expect(marks, findsNothing);
    expect(globe().needs, hasLength(2), reason: 'they still stand there');
    await shot(tester, 'two-wait-quiet');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the fifth heart is a best friend, with their present', (tester) async {
    await open(tester, level: 'sprout', hearts: kMaxHearts - 1, part: kMaxHearts - 1);
    await toPlanet(tester);
    await tap(tester, find.byKey(const ValueKey('globe-need')));
    await tap(tester, find.text('Help'));
    await wait(tester);
    await tap(tester, find.text('Let\'s grow it'));
    await shot(tester, 'sprout');
    for (final p in ['H', 'B', 'M']) {
      await grow(tester, p);
    }
    await tap(tester, find.text('Collect'));
    await wait(tester);
    expect(find.text('Pip loves your village'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving half way keeps what has grown, and a word to remember comes first', (tester) async {
    final today = dailyDateKey(DateTime.now());
    await open(tester, garden: {
      'job': {'day': today, 'plant': 'HELP', 'who': 'v3', 'grown': ['HELPER'], 'helped': <String>[]},
      'planted': {'explorer': 2},
      'reviews': [{'p': 'PLAY', 'w': 'REPLAY', 'd': today, 's': 0}],
    });
    await toPlanet(tester);
    await tap(tester, find.byKey(const ValueKey('globe-need')));
    await tap(tester, find.text('Help'));
    await wait(tester);
    expect(find.text('Remember this one?'), findsOneWidget);
    await shot(tester, 'remember');
    await tap(tester, find.byKey(const ValueKey('garden-choice-PLAYER')));
    expect(find.text('It was REPLAY'), findsOneWidget);
    await shot(tester, 'remember-wrong');
    await tap(tester, find.text('Next'));
    expect(find.text('1 of 3'), findsOneWidget);
    await tap(tester, find.byTooltip('Back').last);
    await wait(tester);
    expect(find.byKey(const ValueKey('globe-need')), findsNothing, reason: 'one ! a day');
    expect(app(tester).read(openAsksProvider), {'v3': 'GARDEN'}, reason: 'Pip still waits by it');
    expect(app(tester).read(gardenProvider)!.job!.grown, ['HELPER']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with nobody living there, nobody asks', (tester) async {
    await open(tester, people: false);
    await toPlanet(tester);
    await wait(tester, 20);
    expect(find.byKey(const ValueKey('globe-need')), findsNothing);
  });
}
