import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/letterra/planet.dart';

const _centre = 250 * 500 + 250;

Map<String, int> _counts(IslandMap m) => _countsOf(m, m.specials);

Map<String, int> _countsOf(IslandMap m, Iterable<SpecialTile> specials) {
  final out = <String, int>{};
  for (final s in specials) {
    final k = '${m.ringAtIndex(s.cell).name}/${s.kind.name}';
    out[k] = (out[k] ?? 0) + 1;
  }
  return out;
}

void main() {
  final legacy = IslandMap(seed: 7, homes: const [_centre]);
  final a = IslandMap.letterra(seed: 7);

  test('rings follow the bands', () {
    Ring at(int dRow, int dCol) => a.ringAt(250 + dRow, 250 + dCol);
    expect(at(213, 0), Ring.meadow); // shore
    expect(at(190, 0), Ring.meadow);
    expect(at(150, 0), Ring.forest);
    expect(at(117, 0), Ring.river);
    expect(at(100, 0), Ring.hills);
    expect(at(60, 0), Ring.mountains);
    expect(at(20, 0), Ring.coast); // Cloud Cap: no fog clearing yet
    expect(at(230, 0), Ring.coast); // the Deep
    expect(a.isWater(250 + 117, 250), isTrue);
  });

  test('same seed and slots give the same specials', () {
    final b = IslandMap.letterra(seed: 7);
    expect(b.specials.map((s) => '${s.id}:${s.cell}').toList(),
        a.specials.map((s) => '${s.id}:${s.cell}').toList());
  });

  test('ids and kinds match the old island, in the same order', () {
    // spec-22 D adds more after these; the old ones keep id and kind.
    expect(a.specials.length, greaterThan(legacy.specials.length));
    for (var i = 0; i < legacy.specials.length; i++) {
      expect(a.specials[i].id, legacy.specials[i].id);
      expect(a.specials[i].kind, legacy.specials[i].kind);
    }
  });

  test('band counts match spec-15 per ring', () {
    final old = IslandMap.letterra(seed: 7);
    final firstOnes = old.specials.take(legacy.specials.length);
    expect(_countsOf(old, firstOnes), _counts(legacy));
  });

  test('no shared special inside any wedge', () {
    for (final s in a.specials) {
      // The villagers and your own Meadow path (spec-22 D) are yours.
      if (s.kind == SpecialKind.villager || s.id.startsWith('m')) continue;
      expect(inAnyWedge(s.cell ~/ 500, s.cell % 500), isFalse, reason: s.id);
    }
  });

  test('only the villagers, the Meadow path and the shrines depend on the slot', () {
    final b = IslandMap.letterra(seed: 7, slot: 4, takenSlots: {0, 4});
    for (var i = 0; i < a.specials.length; i++) {
      if (a.specials[i].kind == SpecialKind.villager || a.specials[i].id.startsWith('m')) {
        expect(b.specials[i].cell, isNot(a.specials[i].cell));
      } else if (a.specials[i].shrine != null) {
        // On your own climb, but the same shrine in the same region.
        expect(b.specials[i].id, a.specials[i].id);
        expect(b.specials[i].shrine, a.specials[i].shrine);
        expect(b.ringAtIndex(b.specials[i].cell), a.ringAtIndex(a.specials[i].cell));
      } else {
        expect(b.specials[i].cell, a.specials[i].cell);
      }
    }
  });

  test('every harbor can reach 20 villagers, five of them by the end of the Meadow, none by a shrine', () {
    final everyone = {for (var s = 0; s < kHarborSlots; s++) s};
    int apart(int a, int b) => math.max((a ~/ 500 - b ~/ 500).abs(), (a % 500 - b % 500).abs());
    for (final seed in [7, 15001]) {
      for (var slot = 0; slot < kHarborSlots; slot++) {
        final m = IslandMap.letterra(seed: seed, slot: slot);
        final v = m.villagers;
        expect(v.map((s) => s.id).toSet(), {for (var i = 0; i < 20; i++) 'v$i'});
        expect(v.where((s) => m.ringAtIndex(s.cell) == Ring.meadow), hasLength(5), reason: '$seed $slot');
        for (final s in v) {
          final r = s.cell ~/ 500, c = s.cell % 500;
          expect(landOwner(r, c, slot, everyone), isNull, reason: '$slot ${s.id}');
          expect(isReserved(r, c, {slot}) || isBay(r, c, {slot}) || m.isSeaIndex(s.cell) || m.isWaterIndex(s.cell), isFalse,
              reason: '$slot ${s.id}');
          for (final o in m.specials) {
            if (o.kind == SpecialKind.shrine) {
              expect(apart(o.cell, s.cell), greaterThanOrEqualTo(s.id == 'v0' ? 8 : IslandMap.villagerShrineGap));
            }
            expect(o.id != s.id && o.cell == s.cell, isFalse);
          }
        }
      }
    }
  });

  test('the first villager is 4-8 from your harbor, on land', () {
    for (final slot in [0, 4, 2, 6]) {
      final m = IslandMap.letterra(seed: 7, slot: slot);
      final h = harborCell(slot);
      final v = m.villagers.first;
      final d = math.max((v.cell ~/ 500 - h ~/ 500).abs(),
          (v.cell % 500 - h % 500).abs());
      expect(d, inInclusiveRange(4, 8), reason: 'slot $slot');
      expect(m.ringAtIndex(v.cell), isNot(Ring.coast));
      expect(isBay(v.cell ~/ 500, v.cell % 500, {slot}), isFalse);
    }
  });

  test('reachable cells exclude bays', () {
    final alone = a.reachableCellCount;
    final all8 = IslandMap.letterra(seed: 7, takenSlots: takenSlotsFor(8));
    expect(all8.reachableCellCount, greaterThan(alone));
  });
}
