// Villagers walk only along word slabs (spec-16).

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/villagers/walkers.dart';

const _w = 500;
int _i(int r, int c) => r * _w + c;

void main() {
  // A word across row 100, cols 100..105 and one down col 103, rows 100..104.
  final slabs = <int>{
    for (var c = 100; c <= 105; c++) _i(100, c),
    for (var r = 101; r <= 104; r++) _i(r, 103),
  };

  test('a villager is put on the nearest slab and only ever steps between slabs', () {
    final walkers = VillagerWalkers(seed: 1);
    walkers.sync({'v0': _i(98, 100)}, slabs); // their home square is on grass
    expect(slabs.contains(walkers.cellOf('v0')), isTrue);
    var last = walkers.cellOf('v0')!;
    final seen = <int>{last};
    for (var i = 0; i < 4000; i++) {
      walkers.tick(0.1);
      final p = walkers.positionOf('v0');
      // Always on the line between two slabs: at least one of the two
      // cells it is between is a slab, and the position stays on slab rows/cols.
      final r = p.r.round(), c = p.c.round();
      final onSlab = slabs.contains(_i(r, c));
      expect(onSlab, isTrue, reason: 'at ${p.r},${p.c}');
      final cur = walkers.cellOf('v0')!;
      if (cur != last) {
        expect((cur ~/ _w - last ~/ _w).abs() + (cur % _w - last % _w).abs(), 1);
        last = cur;
        seen.add(cur);
      }
    }
    expect(seen.length, greaterThan(3)); // they really do wander
  });

  test('when a slab goes away they move to the nearest remaining one', () {
    final walkers = VillagerWalkers(seed: 2);
    walkers.sync({'v0': _i(100, 100)}, slabs);
    final smaller = {_i(100, 105)};
    walkers.sync({'v0': _i(100, 100)}, smaller);
    expect(walkers.cellOf('v0'), _i(100, 105));
  });

  test('nowhere to walk: they stay on their home square', () {
    final walkers = VillagerWalkers();
    walkers.sync({'v0': _i(10, 10)}, const {});
    expect(walkers.cellOf('v0'), isNull);
    final p = walkers.positionOf('v0');
    expect((p.r, p.c), (10.0, 10.0));
    walkers.tick(5);
    expect(walkers.positionOf('v0').r, 10.0);
  });
  test('two villagers never share a square or swap through each other', () {
    final walkers = VillagerWalkers(seed: 5);
    walkers.sync({'a': _i(100, 100), 'b': _i(100, 105)}, slabs);
    for (var i = 0; i < 3000; i++) {
      walkers.tick(0.1);
      expect(walkers.cellOf('a'), isNot(walkers.cellOf('b')));
    }
  });

  test('legs only swing while walking, and they face the way they go', () {
    final walkers = VillagerWalkers(seed: 1);
    walkers.sync({'v0': _i(100, 103)}, slabs);
    expect(walkers.walkPhaseOf('v0'), 0);
    var moving = false;
    var sawLeft = false, sawRight = false;
    for (var i = 0; i < 3000; i++) {
      walkers.tick(0.1);
      if (walkers.walkPhaseOf('v0') > 0) moving = true;
      final c = walkers.positionOf('v0').c;
      expect(walkers.facingOf('v0').abs(), 1);
      if (walkers.facingOf('v0') < 0) {
        sawLeft = true;
      } else {
        sawRight = true;
      }
      expect(c, inInclusiveRange(100, 105));
    }
    expect(moving, isTrue);
    expect(sawLeft && sawRight, isTrue);
  });

  // Walking on the planet's streets, and standing still with Reduce motion:
  // close_up_test.dart.
}
