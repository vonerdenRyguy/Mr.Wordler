// Each family member's villagers walk only in their own village (Ryan,
// 2026-12-10): one walking group per person, so even when two villages'
// words touch, nobody's villagers cross into the other's.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/land_sync.dart';
import 'package:namer_app/villagers/family_walkers.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:namer_app/villagers/walkers.dart';

const _w = 500;
int _i(int r, int c) => r * _w + c;

void main() {
  // Nana's row 100, cols 100..105 (FARM at 102..105 is a building), and Leo's
  // word down col 106 rows 100..104: the two touch at (100, 105)-(100, 106).
  final nana = FamilyLand(
    uid: 'nana',
    slot: 0,
    letters: {for (var c = 100; c <= 105; c++) _i(100, c): 'A'},
    buildings: [(word: 'FARM', cells: [for (var c = 102; c <= 105; c++) _i(100, c)])],
    villagers: const [(id: 'v0', name: 'Pip'), (id: 'v3', name: 'Moss')],
  );
  final leo = FamilyLand(
    uid: 'leo',
    slot: 1,
    letters: {for (var r = 100; r <= 104; r++) _i(r, 106): 'B'},
    villagers: const [(id: 'v0', name: 'Sage')],
  );
  final quiet = FamilyLand(uid: 'sam', slot: 2, letters: {_i(1, 1): 'C'});

  test('one group per person with villagers, each on their own letters', () {
    final walks = familyWalks([nana, leo, quiet]);
    expect(walks.keys, unorderedEquals(['nana', 'leo']));
    // Nana's building blocks are not for walking, like your own village's.
    expect(walks['nana']!.walk, {_i(100, 100), _i(100, 101)});
    expect(walks['leo']!.walk, leo.letters.keys.toSet());
    for (final w in walks.values) {
      expect(w.walk, containsAll(w.homes.values));
    }
    // The same squares every time.
    expect(familyWalks([nana, leo])['leo']!.homes, walks['leo']!.homes);
  });

  test("touching villages: nobody's villagers ever step into the other's", () {
    final walks = familyWalks([nana, leo]);
    final groups = {
      for (final e in walks.entries) e.key: VillagerWalkers(seed: 5)..sync(e.value.homes, e.value.walk),
    };
    for (var i = 0; i < 4000; i++) {
      groups.forEach((uid, g) {
        g.tick(0.1);
        for (final v in walks[uid]!.villagers) {
          expect(walks[uid]!.walk, contains(g.cellOf(v.id)), reason: "$uid's ${v.name}");
        }
      });
    }
  });

  test("two family members' first villagers (both v0) don't look alike", () {
    addTearDown(() => ownVillagerHarbor = 0);
    // Harbor 0 keeps the looks villagers always had.
    ownVillagerHarbor = 0;
    expect(VillagerLook.of('v0').key, VillagerLook.of('v0', harbor: 0).key);
    // Every neighbouring harbor's v0 differs from harbor 0's, and the look of
    // your own is the same as the family sees it.
    for (var h = 1; h < 8; h++) {
      expect(VillagerLook.of('v0', harbor: h).key, isNot(VillagerLook.of('v0', harbor: 0).key), reason: 'harbor $h');
      ownVillagerHarbor = h;
      expect(VillagerLook.of('v0').key, VillagerLook.of('v0', harbor: h).key);
    }
    // Across all eight harbors, one id never repeats a hair style or outfit.
    for (final id in ['v0', 'v7', 'm2']) {
      final looks = [for (var h = 0; h < 8; h++) VillagerLook.of(id, harbor: h)];
      expect({for (final l in looks) l.hair}.length, 8, reason: id);
      expect({for (final l in looks) l.outfit}.length, 8, reason: id);
    }
    expect(familyWalks([leo])['leo']!.harbor, 1);
  });
}
