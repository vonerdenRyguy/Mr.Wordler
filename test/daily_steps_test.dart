import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:namer_app/daily/daily_challenge_controller.dart';
import 'package:namer_app/daily/daily_challenge_data.dart';
import 'package:namer_app/daily/daily_puzzle.dart';
import 'package:namer_app/daily/daily_steps.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/portfolio/property_tier.dart';
import 'package:namer_app/screens/daily_challenge_screen.dart';
import 'package:namer_app/screens/daily_steps_view.dart';
import 'package:namer_app/screens/daily_test_screen.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/game_layout.dart';

final _today = DateTime.utc(2026, 12, 23, 12);

Future<void> _settle(WidgetTester tester, [int times = 6]) async {
  for (int i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

String _save(WordLevel level, DailyStep at, List<int> wins) => jsonEncode({
      'steps': {
        level.name: {'at': at.name, 'wins': wins}
      }
    });

/// Home with one button that opens [page].
Future<ProviderContainer> _open(WidgetTester tester, Widget page, {String? saved}) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({if (saved != null) 'dailyChallengeData': saved});
  await tester.pumpWidget(ProviderScope(
    overrides: [wordCheckProvider.overrideWithValue((w) async => true)],
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('home'),
          ),
        ),
      ),
    ),
  ));
  final container = ProviderScope.containerOf(tester.element(find.text('home')));
  container.read(dailyChallengeProvider);
  container.read(portfolioProvider);
  await _settle(tester);
  await tester.tap(find.text('home'));
  await _settle(tester);
  return container;
}

/// Lays the whole rack as one run after another: every word counts as real.
Future<void> _useEveryLetter(WidgetTester tester, DailyRules rules) async {
  final controller =
      ProviderScope.containerOf(tester.element(find.byType(GameLayout))).read(gridGameControllerProvider.notifier);
  final w = rules.boardSize;
  final spots = [for (int i = 0; i < w; i++) i, for (int r = 1; r < w; r++) r * w, for (int i = 1; i < w; i++) (w - 1) * w + i];
  for (int i = 0; i < rules.letters; i++) {
    controller.moveTile(TileLocation(TileZone.rack, i), TileLocation(TileZone.board, spots[i]));
  }
  await _settle(tester, 12);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the table', () {
    test('every level has four steps that get harder and fit their board', () {
      for (final level in WordLevel.values) {
        final steps = kDailySteps[level]!;
        expect(steps.length, DailyStep.values.length);
        for (int i = 0; i < 4; i++) {
          final r = steps[i];
          expect(r.letters, lessThanOrEqualTo(r.boardSize * r.boardSize ~/ 3), reason: '$level $i');
          if (i > 0) expect(r.letters, greaterThan(steps[i - 1].letters), reason: '$level $i');
          if (level != WordLevel.wordsmith) expect(r.limit, isNull, reason: 'only Wordsmith has a clock');
          if (level == WordLevel.sprout) expect(r.finishOnSecretWord, isTrue);
        }
      }
      expect(kStepCoins.length, 4);
    });

    test('Medium is the puzzle each level already had', () {
      final medium = [for (final l in WordLevel.values) dailyRulesFor(l, DailyStep.medium)];
      expect([for (final r in medium) r.letters], [8, 12, 16]);
      expect([for (final r in medium) r.seconds], [0, 0, 180]);
      expect([for (final r in medium) r.leftoverAllowed], [8, 2, 0]);
    });

    test('every step deals its letters with the hidden word inside, for 64 days', () {
      for (int d = 0; d < 64; d++) {
        final day = _today.add(Duration(days: d));
        for (final level in WordLevel.values) {
          for (final step in DailyStep.values) {
            final p = dailyPuzzleFor(day, level, step);
            expect(p.letters.length, dailyRulesFor(level, step).letters);
            expect(p.secretWord, dailyPuzzleFor(day, level).secretWord);
            final pool = [...p.letters];
            for (final l in p.secretWord.split('')) {
              expect(pool.remove(l), isTrue, reason: '${p.secretWord} $level $step day $d');
            }
          }
        }
      }
    });

    test('clock text', () {
      expect([0, 60, 150, 180].map(clockText), ['no clock', '1 minute', '2:30', '3 minutes']);
    });
  });

  group('progress', () {
    test('three wins open the next step, and nothing goes back', () {
      var p = const StepProgress();
      expect(p.at, DailyStep.medium);
      expect(DailyStep.values.map(p.isOpen), [true, true, false, false]);
      expect(p.moveTo(DailyStep.hard).at, DailyStep.medium);
      p = p.addWin(DailyStep.medium).addWin(DailyStep.easy).addWin(DailyStep.medium);
      expect(p.opening(DailyStep.medium), DailyStep.hard);
      p = p.addWin(DailyStep.medium);
      expect(p.isOpen(DailyStep.hard), isTrue);
      expect(p.isOpen(DailyStep.expert), isFalse);
      expect(p.opening(DailyStep.medium), isNull);
      expect(p.moveTo(DailyStep.hard).at, DailyStep.hard);
    });

    test('is saved for each word level; older and broken saves still load', () {
      final data = DailyChallengeData.initial().copyWith(steps: {
        WordLevel.explorer: const StepProgress(at: DailyStep.hard, wins: [1, 3, 2, 0]),
      });
      final back = DailyChallengeData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>);
      expect(back.stepsOf(WordLevel.explorer).at, DailyStep.hard);
      expect(back.stepsOf(WordLevel.explorer).wins, [1, 3, 2, 0]);
      expect(back.stepsOf(WordLevel.sprout).at, DailyStep.medium);

      expect(DailyChallengeData.fromJson({'streak': 4}).stepsOf(WordLevel.sprout).at, DailyStep.medium);
      final odd = StepProgress.fromJson({'at': 'expert', 'wins': [1]});
      expect(odd.at, DailyStep.medium, reason: 'a locked step is never stood on');
      expect(odd.wins, [1, 0, 0, 0]);
    });

    test('only the win that opens a step says so; a loss keeps every win', () {
      final c = DailyChallengeController();
      DailyStep? play(int day, {bool won = true}) => c.recordAttempt(
            now: _today.add(Duration(days: day)),
            completed: won,
            timeSeconds: 60,
            bonusWordFound: false,
            tierAwarded: PropertyTier.empty,
            level: WordLevel.wordsmith,
            step: DailyStep.medium,
          );
      expect([play(0), play(1), play(2, won: false), play(3), play(4)], [null, null, null, DailyStep.hard, null]);
      expect(c.state.stepsOf(WordLevel.wordsmith).wins, [0, 4, 0, 0]);
      expect(c.state.stepsOf(WordLevel.explorer).wins, [0, 0, 0, 0]);
    });
  });

  testWidgets('the start page: locked steps do nothing, an open one is kept, no clock runs until Play', (tester) async {
    final c = await _open(tester, DailyChallengeScreen(today: _today, level: WordLevel.wordsmith));
    expect(find.text('16 letters, 3 minutes'), findsOneWidget);
    expect(find.text('Win 3 more to open Hard'), findsOneWidget);
    expect(find.byType(DailyTestButton), findsNothing, reason: 'test builds only');
    await tester.tap(find.byKey(const ValueKey('daily-step-hard')));
    await _settle(tester);
    expect(find.text('16 letters, 3 minutes'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('daily-step-easy')));
    await _settle(tester);
    expect(find.text('12 letters, no clock'), findsOneWidget);
    expect(c.read(dailyChallengeProvider).stepsOf(WordLevel.wordsmith).at, DailyStep.easy);
    expect(find.byType(GameLayout), findsNothing);
    await tester.tap(find.text('Play'));
    await _settle(tester);
    expect(find.byType(GameLayout), findsOneWidget);
  });

  testWidgets('the third win pays the extra coins, opens Hard, and one tap moves up', (tester) async {
    final c = await _open(tester, DailyChallengeScreen(today: _today, level: WordLevel.explorer),
        saved: _save(WordLevel.explorer, DailyStep.medium, [0, 2, 0, 0]));
    expect(find.text('Win one more to open Hard'), findsOneWidget);
    final coins = c.read(portfolioProvider).currency;
    await tester.tap(find.text('Play'));
    await _settle(tester);
    await _useEveryLetter(tester, dailyRulesFor(WordLevel.explorer, DailyStep.medium));
    expect(find.text('Medium: +5 extra coins'), findsOneWidget);
    expect(c.read(portfolioProvider).currency, coins + 5);
    await tester.tap(find.text('Done'));
    await _settle(tester);
    expect(find.text('Hard is open!'), findsOneWidget);
    await tester.tap(find.text('Try Hard tomorrow'));
    await _settle(tester);
    expect(find.text('home'), findsOneWidget);
    expect(c.read(dailyChallengeProvider).stepsOf(WordLevel.explorer).at, DailyStep.hard);
  });

  testWidgets('a lost round offers the easier step and keeps the wins', (tester) async {
    final c = await _open(tester, DailyChallengeScreen(today: _today, level: WordLevel.wordsmith),
        saved: _save(WordLevel.wordsmith, DailyStep.hard, [0, 3, 1, 0]));
    await tester.tap(find.text('Play'));
    await _settle(tester);
    await tester.tap(find.text('Give up'));
    await _settle(tester);
    await tester.tap(find.text('Give Up'));
    await _settle(tester);
    expect(find.byType(StepAskView), findsOneWidget);
    await tester.tap(find.text('Medium tomorrow'));
    await _settle(tester);
    expect(find.text('home'), findsOneWidget);
    final steps = c.read(dailyChallengeProvider).stepsOf(WordLevel.wordsmith);
    expect(steps.at, DailyStep.medium);
    expect(steps.wins, [0, 3, 1, 0]);
  });

  testWidgets('the test page plays any mix again and again and saves nothing but its own list', (tester) async {
    final c = await _open(tester, const DailyTestScreen());
    final coins = c.read(portfolioProvider).currency;
    final xp = c.read(portfolioProvider).totalXp;
    await tester.tap(find.text('Explorer'));
    await _settle(tester);
    await tester.tap(find.byTooltip('Less Letters'));
    await tester.tap(find.byTooltip('More Clock'));
    await _settle(tester);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('1 minute'), findsOneWidget);
    const rules = DailyRules(letters: 11, boardSize: 8);
    for (final feel in ['Too easy', 'Just right']) {
      await tester.tap(find.text('Play this'));
      await _settle(tester);
      await _useEveryLetter(tester, rules);
      await tester.tap(find.text(feel));
      await _settle(tester);
    }
    expect(find.textContaining('Explorer Medium: 11 letters, 1 minute, 2 left over. Won in'), findsNWidgets(2));
    expect(c.read(portfolioProvider).currency, coins);
    expect(c.read(portfolioProvider).totalXp, xp);
    expect(c.read(dailyChallengeProvider).lastPlayedDateKey, isNull);
    expect(c.read(dailyChallengeProvider).steps, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('dailyTestTries')!.first, endsWith('Just right'));
  });
}
