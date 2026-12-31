// One request for each villager, and they wait at its building (2026-12-21).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/villagers/word_asks.dart';
import 'package:namer_app/villagers/word_jobs.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _all = ['GARDEN', 'MILL', 'DOCK', 'HUT', 'WELL'];

Map<String, String> _ask(List<String> who, int day,
        {Map<String, String> had = const {}, Set<String> done = const {}, List<String> at = _all, String? gardener}) =>
    handOut(had: had, villagers: who, buildings: at, done: done.contains, day: day, gardener: gardener);

void main() {
  test('one villager has one request a day, and every building gets its turn', () {
    final seen = <String>{};
    for (var day = 0; day < 4; day++) {
      final asks = _ask(['v1'], day);
      expect(asks.keys, ['v1']);
      seen.add(asks['v1']!);
      // Done: nothing more from them today.
      expect(_ask(['v1'], day, had: asks, done: {asks['v1']!}), asks);
    }
    expect(seen, {'GARDEN', 'MILL', 'DOCK', 'HUT'}, reason: 'the WELL has no job');
  });

  test('several villagers never ask at the same building', () {
    for (var day = 0; day < 20; day++) {
      final asks = _ask(['v1', 'v2', 'v3'], day);
      expect(asks.length, 3);
      expect(asks.values.toSet().length, 3);
    }
    expect(_ask(['v1', 'v2', 'v3'], 3, at: ['MILL', 'MILL']).length, 1);
  });

  test('nobody changes their mind when a building or a villager is added', () {
    final asks = _ask(['v1'], 5, at: ['MILL', 'DOCK']);
    final more = _ask(['v1', 'v2'], 5, had: asks);
    expect(more['v1'], asks['v1']);
    expect(more['v2'], isNot(asks['v1']));
    // Their building is gone: they ask somewhere else.
    expect(_ask(['v1'], 5, had: {'v1': 'MILL'}, at: ['DOCK']), {'v1': 'DOCK'});
  });

  test('a garden job begun already stays with whoever asked; with nobody here one building asks', () {
    expect(_ask(['v1', 'v2'], 1, gardener: 'v2')['v2'], 'GARDEN');
    expect(_ask([], 1).length, 1);
  });

  test('handed out once a day, kept, and gone when helped', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(), now = DateTime.now();
    addTearDown(c.dispose);
    await c.read(wordAsksProvider.notifier).handOutToday(['v1'], ['MILL', 'DOCK', 'HUT'], now);
    final open = c.read(openAsksProvider);
    expect(open.length, 1);
    final kind = jobFor(open['v1']!)!, jobs = c.read(wordJobsProvider.notifier);
    for (final p in ['A', 'B', 'C']) {
      jobs.pick(kind, p, now);
    }
    expect(jobs.finish(kind, now), isTrue);
    await c.read(wordAsksProvider.notifier).handOutToday(['v1'], ['MILL', 'DOCK', 'HUT'], now);
    expect(c.read(openAsksProvider), isEmpty);
    final again = ProviderContainer();
    addTearDown(again.dispose);
    await again.read(wordAsksProvider.notifier).ready;
    expect(again.read(wordAsksProvider)!.by, open);
  });

  test('one ! a day: after going to see somebody there is none until tomorrow', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(), now = DateTime.now();
    addTearDown(c.dispose);
    final asks = c.read(wordAsksProvider.notifier);
    await asks.handOutToday(['v1', 'v2', 'v3'], ['MILL', 'DOCK', 'HUT'], now);
    WordAsks state() => c.read(wordAsksProvider)!;
    expect(state().mayMark(now), isTrue);
    await asks.wentToSee(now);
    expect(state().mayMark(now), isFalse);
    expect(c.read(openAsksProvider), hasLength(3), reason: 'they still wait, only quietly');
    // Somebody new moving in doesn't bring it back; the next day does.
    await asks.handOutToday(['v1', 'v2', 'v3', 'v4'], ['MILL', 'DOCK', 'HUT', 'BARN'], now);
    expect(state().mayMark(now), isFalse);
    expect(WordAsks.fromJson(state().toJson()).mayMark(now), isFalse);
    expect(state().mayMark(now.add(const Duration(days: 1, hours: 2))), isTrue);
  });

  test('they stand by the building until helped, then go about again', () {
    final cells = [for (var i = 0; i < 6; i++) 440 * kPlanetBoard + 245 + i];
    final v = GlobeVillage(
        slot: 0,
        name: 'Leo',
        letters: {for (final (i, c) in cells.indexed) c: 'GARDEN'[i], for (var i = 6; i < 14; i++) 440 * kPlanetBoard + 245 + i: 'I'},
        buildingRuns: [(word: 'GARDEN', cells: cells)],
        buildings: const ['GARDEN']);
    final town = TinyTown.of(v), garden = town.things.indexWhere((t) => t.run == 0);
    final life = TownLife(town, const [TownFolk(id: 'v0', name: 'Pip'), TownFolk(id: 'v1', name: 'Kit')]);
    life.waitAt({'v0': garden});
    final w = life.walkers.first, at = w.at;
    expect((at - town.things[garden].far).distance, lessThan(4));
    var waved = false;
    for (var i = 0; i < 600; i++) {
      life.tick(0.05);
      expect(w.at, at);
      expect(w.hidden, isFalse);
      waved = waved || w.pose.startsWith('wave');
    }
    expect(waved, isTrue);
    life.waitAt(const {});
    var moved = false;
    for (var i = 0; i < 1200 && !moved; i++) {
      life.tick(0.05);
      moved = w.at != at;
    }
    expect(moved, isTrue);
  });

  test('somebody waits by the boat, as by any building', () {
    final cells = [for (var i = 0; i < 4; i++) 440 * kPlanetBoard + 245 + i];
    final town = TinyTown.of(GlobeVillage(
        slot: 0,
        name: 'Leo',
        letters: {for (final (i, c) in cells.indexed) c: 'BOAT'[i], for (var i = 4; i < 9; i++) 440 * kPlanetBoard + 245 + i: 'S'},
        buildingRuns: [(word: 'BOAT', cells: cells)],
        buildings: const ['BOAT']));
    final boat = town.things.indexWhere((t) => t.run == 0);
    expect(boat, isNonNegative);
    final life = TownLife(town, const [TownFolk(id: 'v0', name: 'Pip')])..waitAt({'v0': boat});
    final w = life.walkers.single, at = w.at;
    expect((at - town.things[boat].far).distance, lessThan(2.5));
    for (var i = 0; i < 400; i++) {
      life.tick(0.05);
      expect(w.at, at);
    }
  });

  group('rounds through the day', () {
    final morning = DateTime(2026, 12, 21, 9);
    // Done counts by building, as the jobs save would give them.
    WordAsks step(WordAsks was, Map<String, int> done, DateTime now, {List<String> who = const ['v1', 'v2']}) =>
        nextAsks(
          was: was,
          villagers: who,
          buildings: _all,
          done: (b) => done[b] ?? 0,
          now: now,
        );

    test('a new round starts an hour after everyone was helped, up to three a day', () {
      final done = <String, int>{};
      var a = step(const WordAsks(), done, morning);
      expect(a.round, 0);
      expect(a.by.length, 2);
      var now = morning;
      for (var round = 0; round < kAskRounds; round++) {
        expect(a.round, round);
        // Help the first: the round is not over.
        final first = a.by.values.first;
        done[first] = (done[first] ?? 0) + 1;
        a = step(a, done, now);
        expect(a.roundDone, isNull);
        // Help the second: it is.
        final second = a.by.values.last;
        done[second] = (done[second] ?? 0) + 1;
        now = now.add(const Duration(minutes: 5));
        a = step(a, done, now);
        expect(a.roundDone, now);
        // Not yet after 59 minutes.
        expect(step(a, done, now.add(const Duration(minutes: 59))).round, round);
        now = now.add(kRoundGap);
        a = step(a, done, now);
        if (round + 1 < kAskRounds) {
          expect(a.round, round + 1);
          expect(a.by.length, 2, reason: 'everyone asks again');
          expect(a.by.values, isNot(contains('GARDEN')), reason: 'the Garden asks once a day');
        }
      }
      expect(a.round, kAskRounds - 1, reason: 'three rounds, then nothing until tomorrow');
      expect(a.nextRoundAt, isNull);
      final tomorrow = step(a, done, DateTime(2026, 12, 22, 9));
      expect(tomorrow.round, 0);
    });

    test('a building first asked about in a later round still counts when helped', () {
      // Two villagers, many buildings: the second round can ask at a building
      // nobody asked about in the morning.
      final done = <String, int>{};
      const at = ['MILL', 'DOCK', 'HUT', 'BOAT', 'SHELL'];
      WordAsks go(WordAsks w, DateTime now) =>
          nextAsks(was: w, villagers: const ['v1', 'v2'], buildings: at, done: (b) => done[b] ?? 0, now: now);
      var a = go(const WordAsks(), morning);
      for (final b in a.by.values) {
        done[b] = 1;
      }
      a = go(a, morning);
      a = go(a, morning.add(kRoundGap));
      expect(a.round, 1);
      for (final b in a.by.values) {
        expect(a.waiting(b, done[b] ?? 0), isTrue);
        done[b] = (done[b] ?? 0) + 1;
        expect(a.waiting(b, done[b]!), isFalse);
      }
    });

    test('rounds are saved', () {
      final a = WordAsks(day: '2026-12-21', by: const {'v1': 'MILL'}, round: 2, roundDone: morning, start: const {'MILL': 2});
      final b = WordAsks.fromJson(a.toJson());
      expect(b.round, 2);
      expect(b.start, {'MILL': 2});
      expect(b.roundDone, morning);
      expect(WordAsks.fromJson(const {'day': '2026-12-21', 'by': {}}).round, 0);
    });
  });
}
