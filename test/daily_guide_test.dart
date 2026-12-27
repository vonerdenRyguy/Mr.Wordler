// The first Daily, walked through: things light up, then a first word letter
// by letter, then a second one; the clock waits for the first.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:namer_app/daily/daily_guide.dart';
import 'package:namer_app/daily/daily_puzzle.dart';
import 'package:namer_app/daily/daily_steps.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/held_tile.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/screens/daily_challenge_screen.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/tips/first_tips.dart';
import 'package:namer_app/ui/game_layout.dart';

final _today = DateTime.utc(2026, 11, 14, 12);

Future<ProviderContainer> _open(WidgetTester tester,
    {WordLevel level = WordLevel.wordsmith, double text = 1, bool Function(String)? real}) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      firstTipsOnProvider.overrideWithValue(true),
      wordCheckProvider.overrideWithValue((w) async => real?.call(w) ?? true),
    ],
    child: MaterialApp(
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
      home: DailyChallengeScreen(today: _today, level: level, step: DailyStep.medium),
    ),
  ));
  await _wait(tester);
  return ProviderScope.containerOf(tester.element(find.byType(GameLayout)));
}

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _tour(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.tap(find.byKey(const ValueKey('tour-next')));
    await _wait(tester);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a starter word never needs a letter of the secret word, and there nearly always is one', () {
    for (final level in [WordLevel.explorer, WordLevel.wordsmith]) {
      for (final step in [DailyStep.easy, DailyStep.medium]) {
        var none = 0;
        for (var d = 0; d < 400; d++) {
          final p = dailyPuzzleFor(DateTime.utc(2026, 12, 27).add(Duration(days: d)), level, step);
          final word = starterWordFor(p);
          if (word == null) {
            none++;
            continue;
          }
          final left = [...p.letters];
          for (final l in [...p.secretWord.split(''), ...word.split('')]) {
            expect(left.remove(l), isTrue, reason: '$word and ${p.secretWord} out of ${p.letters}');
          }
        }
        // ignore: avoid_print
        print('$level $step: no starter on $none of 400 days');
        expect(none, lessThan(step == DailyStep.easy ? 110 : 20), reason: '$level $step');
      }
    }
  });

  testWidgets('shown round, then a first word tap by tap, then a second; the clock waits', (tester) async {
    final starter = starterWordFor(dailyPuzzleFor(_today, WordLevel.wordsmith, DailyStep.medium))!;
    var any = false;
    final c = await _open(tester, real: (w) => any || w.length == 2 || w == starter);
    expect(find.text('The secret word'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('03:00'), findsOneWidget);
    await _tour(tester);
    expect(find.text("Let's spell $starter! First, tap the ${starter[0]}."), findsOneWidget);

    for (var i = 0; i < starter.length; i++) {
      for (var tap = 0; tap < 2; tap++) {
        final spot = c.read(guideSpotProvider)!;
        final held = c.read(heldTileProvider);
        if (spot.zone == TileZone.rack) {
          expect(c.read(gridGameControllerProvider).letterAt(spot), starter[i]);
          c.read(heldTileProvider.notifier).hold(spot);
        } else {
          c.read(gridGameControllerProvider.notifier).moveTile(held!, spot);
        }
        await _wait(tester);
        if (i < starter.length - 1 || tap == 0) expect(find.text('03:00'), findsOneWidget);
      }
    }
    expect(find.text('Now cross a new word over $starter. Words share letters!'), findsOneWidget);
    expect(c.read(guideSpotProvider), isNull);
    expect(c.read(firstTipsProvider.notifier).seen(FirstTip.daily), isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('03:00'), findsNothing);

    // Any second word: then how to move a letter, until the next one goes down.
    any = true;
    final game = c.read(gridGameControllerProvider.notifier);
    TileLocation nextLetter() => TileLocation(
        TileZone.rack, c.read(gridGameControllerProvider).rackCells.indexWhere((l) => l != null));
    final under = starterCell(10, starter) + 10;
    game.moveTile(nextLetter(), TileLocation(TileZone.board, under));
    await _wait(tester);
    expect(find.text(kMoveNote), findsOneWidget);
    game.moveTile(nextLetter(), TileLocation(TileZone.board, under + 10));
    await _wait(tester);
    expect(find.text(kMoveNote), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Skip starts the clock and never asks again', (tester) async {
    final c = await _open(tester);
    await tester.tap(find.text('Skip'));
    await _wait(tester);
    expect(find.byKey(const ValueKey('tour-next')), findsNothing);
    expect(find.text('Use every letter in words that join up.'), findsOneWidget);
    expect(c.read(firstTipsProvider.notifier).seen(FirstTip.daily), isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('03:00'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect((await SharedPreferences.getInstance()).getStringList('firstTipsSeen'), contains('daily'));
  });

  testWidgets('Sprout is only asked for the hidden word, and is never told it', (tester) async {
    final c = await _open(tester, level: WordLevel.sprout);
    expect(find.text('The hidden word'), findsOneWidget);
    await _tour(tester);
    expect(find.text('Tap the first letter of the hidden word.'), findsOneWidget);
    expect(c.read(guideSpotProvider), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fits at the largest text', (tester) async {
    for (final level in WordLevel.values) {
      SharedPreferences.setMockInitialValues({});
      await _open(tester, level: level, text: 1.6);
      await _tour(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
