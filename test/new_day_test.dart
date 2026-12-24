import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/new_day.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a new day is noticed at midnight and on coming back', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2026, 12, 24, 23, 59, 30);
    await tester.pumpWidget(ProviderScope(
      overrides: [dayClockProvider.overrideWithValue(() => now)],
      child: MaterialApp(
        home: DayWatch(child: Consumer(builder: (_, ref, __) => Text(ref.watch(todayKeyProvider)))),
      ),
    ));
    expect(find.text('2026-12-24'), findsOneWidget);

    now = DateTime(2026, 12, 25, 0, 0, 1);
    await tester.pump(const Duration(seconds: 32));
    await tester.pump();
    expect(find.text('2026-12-25'), findsOneWidget, reason: 'open over midnight');

    // Two nights in a pocket: the timer sleeps, coming back tells.
    now = DateTime(2026, 12, 27, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('2026-12-27'), findsOneWidget);
  });
}
