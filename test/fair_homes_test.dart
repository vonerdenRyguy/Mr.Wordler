import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/fair/fair_island.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fair_test_helpers.dart';

// spec-44 B: each Letter Fair game has a home building.

void main() {
  setUpAll(openAllFairGames);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every Fair game has its own home, and it is a building word', () {
    final homes = {for (final g in FairGame.values) g.home};
    expect(homes.length, FairGame.values.length);
    for (final g in FairGame.values) {
      expect(magicWordFor(g.home), isNotNull, reason: g.home);
      expect(fairGameAt(g.home), g);
      expect(g.helper, isNotEmpty);
      expect(g.helpLine, contains(g.homeName));
    }
    expect(fairGameAt('FARM'), isNull);
  });

  test('a game played gives one heart a day, only where its home stands', () async {
    final day1 = DateTime(2026, 12, 20, 9);
    await recordFairPlay(FairGame.tug, now: day1);
    await recordFairPlay(FairGame.tug, now: day1.add(const Duration(hours: 3)));
    await recordFairPlay(FairGame.slide, now: day1);

    // The Fort stands, the Tower doesn't.
    expect(await takeFairHearts({'FORT', 'DOCK'}), [FairGame.tug]);
    // Paid: nothing more today, and the Tower's heart wasn't saved up.
    expect(await takeFairHearts({'FORT', 'TOWER'}), isEmpty);

    // The next day it can come again.
    await recordFairPlay(FairGame.tug, now: day1.add(const Duration(days: 1)));
    expect(await takeFairHearts({'FORT'}), [FairGame.tug]);
  });

  test('the homes built are read from the village save', () async {
    await VillageSaveController().save(const VillageSaveData(
      boardCells: [],
      rackCells: [],
      pool: [],
      dealtLetters: [],
      lastCashedOutScore: 0,
      discoveredWords: {'DOCK', 'TOWER', 'CAT'},
    ));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(fairHomesProvider.future), {FairGame.bottle, FairGame.slide});
  });

  testWidgets('a game sheet says what its home does, or where to spell it', (tester) async {
    Widget sheet(bool built) => MaterialApp(
          home: Scaffold(
            body: FairGameSheet(
              title: 'Tug of Words',
              howTo: const ['Spell words.'],
              prize: '10 coins.',
              status: 'Ready.',
              actions: const [],
              home: FairHomeLine(game: FairGame.tug, built: built),
            ),
          ),
        );
    await tester.pumpWidget(sheet(false));
    expect(find.textContaining('Spell FORT in the Hills for extra help'), findsOneWidget);
    await tester.pumpWidget(sheet(true));
    expect(find.textContaining('Your Fort helps: Hint points'), findsOneWidget);
  });
}
