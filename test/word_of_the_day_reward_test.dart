// Spelling the Word of the day in the village pays +10 coins, once a day.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/today_list.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/daily/word_of_the_day_controller.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart' show openToday, skipHomeIntro;

const _size = 500;
const _mid = _size ~/ 2;

void main() {
  // Building words are left out: a building's own first-time coins would
  // add to the word of the day's (TUNNEL on 2026-11-30).
  final buildings = {for (final m in kMagicWords) m.word};
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync())
      .where((w) => !buildings.contains(w.word))
      .toList();

  Future<ProviderContainer> openVillageWith(WidgetTester tester, String wordOnBoard,
      {Map<int, String> extra = const {}, int version = 2}) async {
    final board = List<String?>.filled(_size * _size, null);
    wordOnBoard.split('').asMap().forEach((i, l) => board[_mid * _size + _mid - 3 + i] = l);
    extra.forEach((index, l) => board[index] = l);
    SharedPreferences.setMockInitialValues({
      'infiniteEstateVillageSave': jsonEncode({
        'boardCells': board,
        'rackCells': List<String>.filled(10, 'E'),
        'pool': List<String>.filled(50, 'E'),
        'dealtLetters': [...wordOnBoard.split(''), ...List<String>.filled(10, 'E')],
        'lastCashedOutScore': 0,
        'discoveredWords': <String>[],
        'saveVersion': version,
        'tidiedLoose': true,
      }),
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => w.toUpperCase() == wordOnBoard || w == 'EL'),
        wordsOfTheDayProvider.overrideWith((ref) async => words),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byKey(const ValueKey('home-my-village'))));
    expect(container.read(portfolioProvider).currency, 0);
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    return container;
  }

  testWidgets("today's word on the board pays 10 coins once, and Home then says Done", (tester) async {
    final today = wordOfDayFor(DateTime.now(), words).word;
    final container = await openVillageWith(tester, today);

    expect(tester.takeException(), isNull);
    expect(container.read(portfolioProvider).currency, kWordOfDayCoins);
    expect(container.read(wordOfDayProvider.notifier).claimedToday(DateTime.now()), isTrue);
    // A reward moment (spec-12), not a SnackBar; Collect flies the coins
    // into its counter, which ends on the new total, then it closes.
    expect(find.text('Word of the day!'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('+$kWordOfDayCoins'), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('$kWordOfDayCoins'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Word of the day!'), findsNothing);

    // Leaving and coming back refreshes the board again: no second reward.
    await tester.tap(find.byTooltip('Leave village (it saves automatically)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-my-village')), findsOneWidget);
    // The bonus in Today's list now says Done.
    await openToday(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('today-bonus')), matching: find.text('Done')), findsOneWidget);
    expect(find.text('+10 coins'), findsNothing);
    final coinsBefore = container.read(portfolioProvider).currency;
    await tester.tapAt(const Offset(200, 60));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    expect(container.read(portfolioProvider).currency, coinsBefore);
  });

  testWidgets('the first building shows the new building moment, once', (tester) async {
    final container = await openVillageWith(tester, 'WELL');
    expect(find.text('New building!'), findsOneWidget);
    expect(find.text('You built a Well!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, 10);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(find.text('New building!'), findsNothing);

    await tester.tap(find.byTooltip('Leave village (it saves automatically)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    expect(find.text('New building!'), findsNothing);
    expect(container.read(portfolioProvider).currency, 10);
  });

  testWidgets('another word on the board pays nothing', (tester) async {
    final today = wordOfDayFor(DateTime.now(), words).word;
    final other = words.firstWhere((w) => w.word != today).word;
    final container = await openVillageWith(tester, other);

    expect(container.read(portfolioProvider).currency, 0);
    expect(container.read(wordOfDayProvider.notifier).claimedToday(DateTime.now()), isFalse);
    expect(find.textContaining('Word of the day!'), findsNothing);
  });

  testWidgets("a new village word counts in Today's list once; standing words don't count again", (tester) async {
    final container = await openVillageWith(tester, 'WELL');
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(container.read(todayListProvider).words, isEmpty); // it stood there already

    // An E over the first L makes EL.
    final village = ProviderScope.containerOf(tester.element(find.byType(GridBoardView)));
    final cells = village.read(gridGameControllerProvider).boardCells;
    final l = cells.indexWhere((x) => x == 'L');
    village
        .read(gridGameControllerProvider.notifier)
        .moveTile(const TileLocation(TileZone.rack, 0), TileLocation(TileZone.board, l - _size));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    expect(container.read(todayListProvider).words, ['EL']);

    // The next day the same letters are still there: nothing new.
    await container.read(todayListProvider.notifier).addWords(['CAT'], DateTime(2020));
    expect(container.read(todayListProvider).words, ['CAT']);
    await tester.tap(find.byTooltip('Leave village (it saves automatically)'));
    await tester.pumpAndSettle();
    expect(find.text('Next: Daily puzzle'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    expect(container.read(todayListProvider).words, ['CAT']);
  });

  testWidgets('a word with a misspelled crossing builds nothing and pays nothing', (tester) async {
    // WELL across, a Q under its E: "EQ" isn't a word, so WELL doesn't count.
    final container = await openVillageWith(tester, 'WELL', extra: {(_mid + 1) * _size + _mid - 2: 'Q'}, version: 5);

    expect(find.text('New building!'), findsNothing);
    expect(container.read(portfolioProvider).currency, 0);
  });

  testWidgets('with a real crossing word the same building builds once and pays once', (tester) async {
    // A 'L' under the E makes "EL", which the fake dictionary accepts.
    final container = await openVillageWith(tester, 'WELL', extra: {(_mid + 1) * _size + _mid - 2: 'L'});

    expect(find.text('New building!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, 10);
  });
}
