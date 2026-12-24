// The Daily is a countdown at Wordsmith, and Play shows how long
// is left until the next puzzle.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:namer_app/daily/daily_steps.dart';
import 'package:namer_app/daily/daily_puzzle.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/screens/daily_challenge_screen.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/next_daily.dart';

void main() {
  test('time until the next Daily is the time to local midnight', () {
    expect(timeUntilNextDaily(DateTime(2026, 12, 8, 21, 30)), const Duration(hours: 2, minutes: 30));
    expect(timeUntilNextDaily(DateTime(2026, 12, 31, 23, 59, 59)), const Duration(seconds: 1));
    expect(timeUntilNextDaily(DateTime(2026, 12, 8)), const Duration(days: 1));
  });

  test('the countdown reads in hours and minutes, then minutes and seconds', () {
    expect(formatUntilNextDaily(const Duration(hours: 3, minutes: 12, seconds: 40)), '3h 12m');
    expect(formatUntilNextDaily(const Duration(minutes: 42, seconds: 10)), '42m 10s');
    expect(formatUntilNextDaily(const Duration(seconds: 5)), '0m 5s');
    expect(formatUntilNextDaily(const Duration(seconds: -3)), '0m 0s');
  });

  test('on Medium only Wordsmith races a clock', () {
    expect(dailyRulesFor(WordLevel.sprout, DailyStep.medium).limit, isNull);
    expect(dailyRulesFor(WordLevel.explorer, DailyStep.medium).limit, isNull);
    expect(dailyRulesFor(WordLevel.wordsmith, DailyStep.medium).limit, const Duration(minutes: 3));
  });

  testWidgets('the Next in text shows the time left', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NextDailyText(now: DateTime(2026, 12, 8, 21, 30)))));
    expect(find.text('Next in 2h 30m'), findsOneWidget);
  });

  testWidgets('the Wordsmith Daily counts down and ends with Time\'s up', (tester) async {
    final today = DateTime.utc(2026, 11, 14, 12);
    expect(dailyPuzzleFor(today).level, WordLevel.wordsmith);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((word) async => true)],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => DailyChallengeScreen(today: today, step: DailyStep.medium))),
              child: const Text('open daily'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open daily'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Time left'), findsOneWidget);
    expect(find.text('02:55'), findsOneWidget);

    await tester.pump(const Duration(minutes: 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Time's up!"), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medium again'));
    await tester.pumpAndSettle();
    expect(find.text('open daily'), findsOneWidget);
  });
}
