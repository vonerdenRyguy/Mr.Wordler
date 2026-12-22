// A family on one phone (spec-07): players with their own saves, the
// family word, and the screens for switching players.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:namer_app/daily/daily_puzzle.dart';
import 'package:namer_app/daily/daily_seed.dart' show dailyDateKey;
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/players/family_word.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/family_page.dart';
import 'package:namer_app/screens/family_screens.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/game_layout.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';

import 'home_test_helpers.dart';

class _NoDefinitions extends DefinitionService {
  @override
  Future<String?> getDefinition(String word) async => null;
}

Future<void> _loadAppFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
    }
    await loader.load();
  }

  await load('LilitaOne', ['assets/fonts/LilitaOne-Regular.ttf']);
  await load('Atkinson', ['assets/fonts/AtkinsonHyperlegible-Regular.ttf', 'assets/fonts/AtkinsonHyperlegible-Bold.ttf']);
}

final _words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());
final _day = DateTime.utc(2026, 11, 15, 12);
const _four = ['p1', 'p2', 'p3', 'p4'];

String _playersJson(List<List<Object>> players, {String current = 'p1'}) => jsonEncode({
      'players': [
        for (final p in players) {'id': p[0], 'name': p[1], 'colorIndex': p[2]},
      ],
      'currentId': current,
      'nextNumber': players.length + 1,
    });

Future<void> _pumpFor(WidgetTester tester, [int times = 6]) async {
  for (int i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  setUpAll(_loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PlayerKeys.prefix = '';
  });
  tearDown(() => PlayerKeys.prefix = '');

  test('the family word is never the Word of the day, and its letters come out in a fixed mixed order', () {
    for (int d = 0; d < 120; d++) {
      final date = _day.add(Duration(days: d));
      expect(familyWordFor(date, _words).word, isNot(wordOfDayFor(date, _words).word));
    }
    final word = familyWordFor(_day, _words).word;
    final order = familyRevealOrder(word, _day);
    expect(order.toSet(), {for (int i = 0; i < word.length; i++) i});
    expect(familyRevealOrder(word, _day), order);
  });

  test('letter guesses fill the word for everyone; the last letter pays the whole phone', () async {
    final family = FamilyWordController();
    await family.ready;
    const word = 'LANTERN'; // L A N T E R N

    List<int> g(String id, String l) => family.guessLetter(playerId: id, letter: l, now: _day, word: word, playerIds: _four);

    expect(g('p1', 'N'), [2, 6], reason: 'a letter fills every slot it belongs in');
    expect(g('p1', 'Z'), isEmpty);
    expect(family.state.missed, ['Z']);
    expect(g('p1', 'L'), isEmpty, reason: 'two guesses a day each');
    expect(family.state.guessesLeft('p1'), 0);
    expect(g('p2', 'N'), isEmpty, reason: 'a letter already showing costs nothing');
    expect(family.state.guessesLeft('p2'), 2);
    expect(g('p2', 'L'), [0]);
    expect(g('p2', 'A'), [1]);
    for (final l in ['T', 'E']) {
      g('p3', l);
    }
    expect(family.state.solved, isFalse);
    expect(g('p4', 'R'), [5]);
    expect(family.state.revealed.length, 7);
    expect(family.state.solved, isTrue);
    expect(family.state.solvedEarly, isFalse);
    expect(family.state.owed, {for (final id in _four) id: kFamilyWordCoins});
    expect(family.state.finderOf(2), 'p1');
  });

  test('a right guess finds it early for more coins; a wrong one changes nothing', () async {
    final family = FamilyWordController();
    await family.ready;
    family.guessLetter(playerId: 'p1', letter: 'N', now: _day, word: 'LANTERN', playerIds: _four);

    expect(family.guess(text: 'candle', playerId: 'p2', now: _day, word: 'LANTERN', playerIds: _four), isFalse);
    expect(family.state.solved, isFalse);
    expect(family.guess(text: ' lantern ', playerId: 'p2', now: _day, word: 'LANTERN', playerIds: _four), isTrue);
    expect(family.state.solvedEarly, isTrue);
    expect(family.state.owed, {for (final id in _four) id: kFamilyWordEarlyCoins});
    expect(family.state.streak, 1);
    expect(family.state.total, 1);

    // Coins are handed over once, when that player next holds the phone.
    expect(family.claimOwed('p2'), kFamilyWordEarlyCoins);
    expect(family.claimOwed('p2'), 0);

    // Saved, and the next day starts clean but keeps coins and the streak.
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final reopened = FamilyWordController();
    await reopened.ready;
    final tomorrow = _day.add(const Duration(days: 1));
    final next = reopened.today(tomorrow);
    expect(next.solved, isFalse);
    expect(next.found, isEmpty);
    expect(next.owed.keys.toSet(), {'p1', 'p3', 'p4'});
    reopened.guess(text: 'kettle', playerId: 'p2', now: tomorrow, word: 'KETTLE', playerIds: _four);
    expect(reopened.state.streak, 2);
    expect(reopened.state.total, 2);
  });

  test('a new player gets their own saves; the first player keeps the old ones', () async {
    SharedPreferences.setMockInitialValues({
      'portfolioData': jsonEncode({'totalXp': 196, 'currency': 3}),
    });
    final players = PlayersController();
    await players.ready;
    expect(players.state.players.single.id, kFirstPlayerId);
    expect(players.state.isFamily, isFalse);

    final leo = (await players.add(name: ' Leo ', colorIndex: 3, level: WordLevel.sprout))!;
    expect(leo.name, 'Leo');
    expect(leo.prefix, 'p2_');
    expect(players.state.isFamily, isTrue);

    // Player one still reads the save that was there before.
    final mine = PortfolioController();
    await mine.ready;
    expect(mine.state.currency, 3);

    await players.select(leo.id);
    expect(PlayerKeys.prefix, 'p2_');
    final leos = PortfolioController();
    await leos.ready;
    expect(leos.state.currency, 0);
    leos.addCurrency(7);
    final leoSettings = SettingsController();
    await leoSettings.ready;
    expect(leoSettings.state.wordLevel, WordLevel.sprout);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final prefs = await SharedPreferences.getInstance();
    expect((jsonDecode(prefs.getString('p2_portfolioData')!) as Map)['currency'], 7);
    expect((jsonDecode(prefs.getString('portfolioData')!) as Map)['currency'], 3);

    // The players, and who had the phone, survive a restart.
    PlayerKeys.prefix = '';
    final reopened = PlayersController();
    await reopened.ready;
    expect(reopened.state.players.map((p) => p.name), ['Me', 'Leo']);
    expect(reopened.state.currentId, leo.id);
    expect(PlayerKeys.prefix, 'p2_');
  });

  test('a phone holds at most six players', () async {
    final players = PlayersController();
    await players.ready;
    for (int i = 0; i < 5; i++) {
      expect(await players.add(name: 'P$i', colorIndex: i, level: WordLevel.explorer), isNotNull);
    }
    expect(players.state.canAdd, isFalse);
    expect(await players.add(name: 'Seven', colorIndex: 0, level: WordLevel.explorer), isNull);
  });

  Future<void> pumpApp(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        definitionServiceProvider.overrideWithValue(_NoDefinitions()),
        wordsOfTheDayProvider.overrideWith((ref) async => _words),
        wordCheckProvider.overrideWithValue((word) async => true),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('one player alone sees no family screens', (tester) async {
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("Who's playing?"), findsNothing);
    expect(find.text("TODAY'S FAMILY WORD"), findsNothing);
    // The Family page only offers to start a family.
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    expect(find.text('Play with your family'), findsOneWidget);
    expect(find.text("TODAY'S FAMILY WORD"), findsNothing);
  });

  testWidgets('with two players the app asks who is playing, and Home is theirs', (tester) async {
    SharedPreferences.setMockInitialValues({
      PlayersController.prefsKey: _playersJson([
        ['p1', 'Nana', 0],
        ['p2', 'Leo', 3],
      ]),
      'portfolioData': jsonEncode({'totalXp': 0, 'currency': 5}),
      'p2_portfolioData': jsonEncode({'totalXp': 0, 'currency': 9}),
      'p2_wordLevel': 'sprout',
    });
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("Who's playing?"), findsOneWidget);
    expect(find.text('Nana'), findsOneWidget);
    expect(find.text('Leo'), findsOneWidget);

    await tester.tap(find.text('Leo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text("Who's playing?"), findsNothing);
    expect(find.text('Leo'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    expect(find.text("TODAY'S FAMILY WORD"), findsOneWidget);
    expect(find.text('Our family'), findsOneWidget);
    // The two old squares are gone.
    expect(find.text('The family'), findsNothing);
    expect(find.text('Pass the phone'), findsNothing);

    // Switch, and pick the other player: their coins and level.
    await tester.tap(find.text('Switch'));
    await tester.pumpAndSettle();
    expect(find.text("Who's playing?"), findsOneWidget);
    await tester.tap(find.text('Nana'));
    await tester.pumpAndSettle();
    expect(ProviderScope.containerOf(tester.element(find.text('5'))).read(settingsProvider).wordLevel.name, 'wordsmith');
    expect(find.text('5'), findsOneWidget);
    expect(find.text('9'), findsNothing);
  });

  /// Players on one phone, 'p1' Nana first; [current] is holding it.
  Map<String, Object> phone(int players, {String current = 'p1', bool played = false}) => {
        PlayersController.prefsKey: _playersJson([
          for (var i = 0; i < players; i++)
            ['p${i + 1}', const ['Nana', 'Leo', 'Sam', 'Ada', 'Max', 'Ivy'][i], i],
        ], current: current),
        if (played)
          FamilyWordController.prefsKey: jsonEncode(
              FamilyWordData(dateKey: dailyDateKey(DateTime.now()), guesses: {current: 2}).toJson()),
        // Leo's village has climbed into the Whisper Woods.
        'p2_infiniteEstateVillageSave': jsonEncode(VillageSaveData(
          boardCells: List<String?>.filled(kPlanetBoard * kPlanetBoard, null),
          rackCells: List<String?>.filled(10, 'A'),
          pool: const [],
          dealtLetters: const [],
          lastCashedOutScore: 0,
          planetSlot: 0,
          cleared: FogMap.empty()
              .clearCells([(kLanternRow + Band.whisperWoods.outerEdge) * kPlanetBoard + kLanternCol]).toBase64(),
        ).toJson()),
      };

  Future<void> openFamily(WidgetTester tester, String who) async {
    await tester.tap(find.text(who));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  testWidgets('one phone: a line each with their region; yours opens The family', (tester) async {
    SharedPreferences.setMockInitialValues(phone(3));
    await pumpApp(tester);
    await openFamily(tester, 'Nana');
    expect(tester.takeException(), isNull);
    expect(find.textContaining('2 guesses left'), findsOneWidget);
    expect(find.text('Whisper Woods \u00b7 no guess yet'), findsOneWidget);
    expect(find.text('No guess yet'), findsNWidgets(2));
    expect(tester.getRect(find.byKey(const ValueKey('person-p1'))).top,
        lessThan(tester.getRect(find.byKey(const ValueKey('person-p2'))).top));
    for (final online in ['THIS WEEK', 'TOWARD THE LANTERN', 'Invite your family']) {
      expect(find.text(online), findsNothing);
    }
    // Leo's line, under The Climb (his pawn has his name too)
    await tester.ensureVisible(find.text('Leo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leo').last);
    await tester.pumpAndSettle();
    expect(find.byType(VisitVillageScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('person-p1')));
    await tester.pumpAndSettle();
    expect(find.byType(FamilyScreen), findsOneWidget);
  });

  testWidgets('one phone: out of guesses, Pass goes to Who is playing', (tester) async {
    SharedPreferences.setMockInitialValues(phone(2, current: 'p2', played: true));
    await pumpApp(tester);
    await openFamily(tester, 'Leo');
    expect(find.text('Pass the phone on for more guesses.'), findsOneWidget);
    expect(find.text('Whisper Woods · guessed today'), findsOneWidget);
    await tester.tap(find.text('Pass'));
    await tester.pumpAndSettle();
    expect(find.text("Who's playing?"), findsOneWidget);
  });

  testWidgets('one phone: the word found leaves no button, and shows the streak', (tester) async {
    SharedPreferences.setMockInitialValues({
      ...phone(2),
      FamilyWordController.prefsKey: jsonEncode(
          FamilyWordData(dateKey: dailyDateKey(DateTime.now()), solved: true, streak: 3).toJson()),
    });
    await pumpApp(tester);
    await openFamily(tester, 'Nana');
    expect(find.text('Found together!'), findsOneWidget);
    expect(find.text('3 days in a row'), findsOneWidget);
    for (final button in ['Play', 'Pass']) {
      expect(find.descendant(of: find.byKey(const ValueKey('family-word-card')), matching: find.text(button)),
          findsNothing);
    }
  });

  for (final screen in [(size: const Size(390, 844), text: 1.0), (size: const Size(411, 891), text: 1.15)]) {
    for (final players in [2, 4, 6]) {
      testWidgets('one phone: $players players fit, scrolled, at ${screen.size.width.round()}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = screen.text;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues(phone(players));
        await pumpApp(tester, size: screen.size);
        await openFamily(tester, 'Nana');
        expect(tester.takeException(), isNull);
        // The Climb is on top: scrolled down, nothing overflows.
        await tester.drag(
            find.descendant(of: find.byType(FamilyPageView), matching: find.byType(Scrollable)).first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // Five or more share lines.
        final first = tester.getRect(find.byKey(const ValueKey('person-p1'))).top;
        final second = tester.getRect(find.byKey(const ValueKey('person-p2'))).top;
        expect(first == second, players >= 5);
      });
    }
  }

  testWidgets('a letter guess fills the word; a right guess at the word pays everyone', (tester) async {
    SharedPreferences.setMockInitialValues({
      PlayersController.prefsKey: _playersJson([
        ['p1', 'Nana', 0],
        ['p2', 'Leo', 3],
      ], current: 'p2'),
      'p2_wordLevel': 'sprout',
    });
    await pumpApp(tester);
    await tester.tap(find.text('Leo'));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.text("TODAY'S FAMILY WORD")));
    final now = DateTime.now();
    final familyWord = familyWordFor(now, _words).word;

    // Leo guesses the first letter from the family word screen.
    await tester.tap(find.text("TODAY'S FAMILY WORD"));
    await tester.pumpAndSettle();
    expect(find.text("Today's family word"), findsOneWidget);
    expect(find.text('Pass to Nana'), findsOneWidget);
    await tester.ensureVisible(find.bySemanticsLabel('Letter ${familyWord[0]}'));
    await tester.tap(find.bySemanticsLabel('Letter ${familyWord[0]}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guess the letter ${familyWord[0]}'));
    await tester.pumpAndSettle();
    final family = container.read(familyWordProvider);
    expect(family.found.keys, ['p2']);
    expect(family.found['p2'], isNotEmpty);
    expect(family.guesses['p2'], 1);
    expect(family.solved, isFalse);
    final coinsBefore = container.read(portfolioProvider).currency;

    // Guess the whole word.
    await tester.ensureVisible(find.text('We know it! Guess the word'));
    await tester.tap(find.text('We know it! Guess the word'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), familyWord.toLowerCase());
    await tester.tap(find.text('Guess'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('You found it together!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, coinsBefore + kFamilyWordEarlyCoins);
    // Nana's share waits for her.
    expect(container.read(familyWordProvider).owed, {'p1': kFamilyWordEarlyCoins});
    await tester.pump(const Duration(seconds: 5));
  });
}
