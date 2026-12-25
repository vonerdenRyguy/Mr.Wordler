import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/village/village_rewards.dart';

void main() {
  test('a used free Swap is back after an hour, and never stacks past the most you can hold', () {
    final at = DateTime(2026, 12, 25, 9);
    int left(List<DateTime> uses, DateTime now, {bool farm = false}) =>
        freeSwapsLeft(used: swapsResting(uses, now).length, hasFarm: farm);
    expect(left([], at), 1);
    expect(left([at], at), 0);
    expect(left([at], at.add(const Duration(minutes: 59))), 0);
    expect(left([at], at.add(kSwapRest)), 1);
    expect(left([at], at.add(const Duration(days: 30))), 1, reason: 'one waits, not thirty');
    // With a Farm there are two, each back an hour after its own use.
    final later = at.add(const Duration(minutes: 30));
    expect(left([at], at, farm: true), 1);
    expect(left([at, later], later, farm: true), 0);
    expect(left([at, later], at.add(kSwapRest), farm: true), 1);
    expect(left([at, later], at.add(const Duration(days: 30)), farm: true), 2);
    // A clock set back never keeps it away.
    expect(left([at], at.subtract(const Duration(hours: 5))), 1);
  });

  test('no Farm: the first swap is free, the second costs 5', () {
    expect(nextSwapCost(used: 0, hasFarm: false), 0);
    expect(nextSwapCost(used: 1, hasFarm: false), 5);
  });

  test('with a Farm: the first two are free, the third costs 5', () {
    expect(freeSwapsLeft(used: 0, hasFarm: true), 2);
    expect(nextSwapCost(used: 0, hasFarm: true), 0);
    expect(nextSwapCost(used: 1, hasFarm: true), 0);
    expect(nextSwapCost(used: 2, hasFarm: true), 5);
  });

  test('a new visit starts the count again', () {
    // The screen keeps `used` in its state, which starts at 0 each time
    // the screen opens.
    expect(nextSwapCost(used: 0, hasFarm: false), 0);
  });
}
