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
}
