import 'dart:math' as math;

import 'package:flutter/foundation.dart';

// Villagers strolling along the word slabs, on the planet's streets (spec-16, spec-22 C). Pure
// movement: which cell each one is on, which neighbouring slab they are
// walking to and how far along. They only ever step between slabs (never
// grass, never fog: fog hides nothing here because slabs are only ever on
// squares you could reach). The view ticks [tick] with the time passed;
// with Reduce motion it never does, so they stand still.

/// Seconds to walk one square.
const kSecondsPerStep = 1.5;

class _Walker {
  _Walker(this.home, this.rng);

  final int home;
  final math.Random rng;
  int? cur;
  int? next;
  double t = 0;
  double wait = 0;

  /// Squares walked so far (the walk cycle is one per square).
  int steps = 0;

  /// The last direction walked, (row, col).
  int dr = 0, dc = 1;

  /// Seconds left inside their home; they are out of sight while it is above 0.
  double inside = 0;

  /// On the way home, and how long until they next feel like going.
  bool homeward = false;
  double outing = 0;

  /// 1 = facing right on screen, -1 = left. Kept while walking up or down.
  double facing = 1;
}

class VillagerWalkers extends ChangeNotifier {
  VillagerWalkers({this.boardWidth = 500, int seed = 16}) : _seed = seed;

  final int boardWidth;
  final int _seed;
  final Map<String, _Walker> _walkers = {};
  Set<int> _walkable = const {};

  // Villager homes: each one's front door, and how far every slab near it is
  // from that door.
  Map<String, int> _doors = const {};
  final Map<int, Map<int, int>> _toDoor = {};

  bool get isEmpty => _walkers.isEmpty;

  /// Updates who lives where ([homes]: id -> the square they moved in on)
  /// and which squares they may walk on. Anyone whose square is no longer
  /// walkable is put on the nearest one.
  ///
  /// [doors] is the slab before each housed villager's front door: now and
  /// then they walk home, go in for a while, and come out again.
  void sync(Map<String, int> homes, Set<int> walkable, {Map<String, int> doors = const {}}) {
    _walkable = walkable;
    _doors = doors;
    _toDoor
      ..clear()
      ..addAll({for (final d in doors.values.toSet()) d: _stepsTo(d)});
    _walkers.removeWhere((id, _) => !homes.containsKey(id));
    homes.forEach((id, home) {
      final w = _walkers.putIfAbsent(id, () => _Walker(home, math.Random(Object.hash(_seed, id))));
      if (doors[id] == null || w.cur != doors[id]) {
        w.inside = 0;
        w.homeward = false;
      }
      if (w.outing <= 0) w.outing = 4 + w.rng.nextDouble() * 14;
      final c = w.cur;
      if (c == null || !walkable.contains(c) || (w.next != null && !walkable.contains(w.next))) {
        w.cur = _nearest(home, walkable);
        w.next = null;
        w.t = 0;
        w.wait = 0.5 + w.rng.nextDouble() * 1.5;
      }
    });
    notifyListeners();
  }

  /// Whether [id] is inside their home just now.
  bool isInside(String id) => (_walkers[id]?.inside ?? 0) > 0;

  /// How many slabs a villager will walk to get home.
  static const homeReach = 24;

  Map<int, int> _stepsTo(int door) {
    if (!_walkable.contains(door)) return const {};
    final steps = {door: 0};
    var edge = [door];
    for (var d = 1; d <= homeReach && edge.isNotEmpty; d++) {
      final next = <int>[];
      for (final c in edge) {
        final col = c % boardWidth;
        for (final n in [if (col + 1 < boardWidth) c + 1, if (col > 0) c - 1, c + boardWidth, c - boardWidth]) {
          if (_walkable.contains(n) && !steps.containsKey(n)) {
            steps[n] = d;
            next.add(n);
          }
        }
      }
      edge = next;
    }
    return steps;
  }

  int? _nearest(int home, Set<int> walkable) {
    if (walkable.isEmpty) return null;
    final hr = home ~/ boardWidth, hc = home % boardWidth;
    int? best;
    var bestD = 1 << 30;
    for (final c in walkable) {
      final d = math.max((c ~/ boardWidth - hr).abs(), (c % boardWidth - hc).abs()) * 1000 +
          (c ~/ boardWidth - hr).abs() +
          (c % boardWidth - hc).abs();
      if (d < bestD || (d == bestD && c < best!)) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }

  /// The slab [id] is standing on or leaving (null: nowhere to walk yet).
  int? cellOf(String id) => _walkers[id]?.cur;

  /// Fractional (row, col) of [id] now, or their home square if there is no
  /// slab for them.
  ({double r, double c}) positionOf(String id) {
    final w = _walkers[id];
    if (w == null) return (r: 0, c: 0);
    final cur = w.cur ?? w.home;
    final n = w.next;
    final r0 = (cur ~/ boardWidth).toDouble(), c0 = (cur % boardWidth).toDouble();
    if (n == null) return (r: r0, c: c0);
    final r1 = (n ~/ boardWidth).toDouble(), c1 = (n % boardWidth).toDouble();
    final t = w.t;
    return (r: r0 + (r1 - r0) * t, c: c0 + (c1 - c0) * t);
  }

  Iterable<String> get ids => _walkers.keys;

  /// Where [id] is in the walk cycle: 0 while standing, else a number that
  /// grows by one per square (legs swing once per square).
  double walkPhaseOf(String id) {
    final w = _walkers[id];
    if (w == null || w.next == null) return 0;
    return w.steps + w.t;
  }

  /// 1 if [id] is facing right on screen, -1 left (columns count as east).
  double facingOf(String id) => _walkers[id]?.facing ?? 1;

  /// Moves everyone on by [dt] seconds.
  void tick(double dt) {
    _walkers.forEach((id, w) {
      if (w.cur == null) return;
      if (w.inside > 0) {
        w.inside -= dt;
        if (w.inside <= 0) {
          w.outing = 12 + w.rng.nextDouble() * 25;
          w.wait = 0.4;
        }
        return;
      }
      final door = _doors[id];
      if (door != null) {
        w.outing -= dt;
        if (w.outing <= 0) w.homeward = _toDoor[door]?.containsKey(w.cur) ?? false;
        if (w.outing <= 0 && !w.homeward) w.outing = 10;
        // At the door, unless they are only passing through it.
        if (w.homeward && w.next == null && w.cur == door) {
          w.homeward = false;
          w.inside = 5 + w.rng.nextDouble() * 9;
          return;
        }
      }
      if (w.next != null) {
        w.t += dt / kSecondsPerStep;
        if (w.t >= 1) {
          w.cur = w.next;
          w.next = null;
          w.t = 0;
          w.steps++;
          // Mostly keep walking; now and then stop for a breather.
          w.wait = w.rng.nextDouble() < 0.3 ? 0.4 + w.rng.nextDouble() * 2.0 : 0;
        }
      } else {
        w.wait -= dt;
        if (w.wait <= 0) {
          final options = _neighbours(w.cur!, except: w);
          if (options.isEmpty) {
            w.wait = 2; // nowhere to go; look again later
          } else {
            w.next = _homeStep(w, door, options) ?? _pick(w, options);
            final n = w.next!;
            w.dr = n ~/ boardWidth - w.cur! ~/ boardWidth;
            w.dc = n % boardWidth - w.cur! % boardWidth;
            if (w.dc != 0) w.facing = w.dc > 0 ? 1 : -1;
            w.t = 0;
          }
        }
      }
    });
    notifyListeners(); // every frame: standing villagers bob too
  }

  // The next slab on the way home, if they are going there.
  int? _homeStep(_Walker w, int? door, List<int> options) {
    if (!w.homeward || door == null) return null;
    final steps = _toDoor[door]!;
    final here = steps[w.cur] ?? 1 << 30;
    for (final o in options) {
      if ((steps[o] ?? 1 << 30) < here) return o;
    }
    return null;
  }

  /// Mostly straight on, sometimes a turn, going back only at a dead end.
  int _pick(_Walker w, List<int> options) {
    final cur = w.cur!;
    final ahead = cur + w.dr * boardWidth + w.dc;
    final back = cur - w.dr * boardWidth - w.dc;
    final others = options.where((o) => o != back).toList();
    if (others.isEmpty) return options.first;
    if (others.contains(ahead) && w.rng.nextDouble() < 0.65) return ahead;
    return others[w.rng.nextInt(others.length)];
  }

  // Squares nobody else stands on or is walking to, so villagers never overlap.
  List<int> _neighbours(int cell, {_Walker? except}) {
    final taken = <int>{
      for (final o in _walkers.values)
        // Whoever is indoors is in nobody's way.
        if (!identical(o, except) && o.inside <= 0) ...[if (o.cur != null) o.cur!, if (o.next != null) o.next!],
    };
    final r = cell ~/ boardWidth, c = cell % boardWidth;
    return [
      for (final (dr, dc) in const [(0, 1), (1, 0), (0, -1), (-1, 0)])
        if (r + dr >= 0 &&
            c + dc >= 0 &&
            c + dc < boardWidth &&
            _walkable.contains((r + dr) * boardWidth + c + dc) &&
            !taken.contains((r + dr) * boardWidth + c + dc))
          (r + dr) * boardWidth + c + dc,
    ];
  }
}

// A smooth ease without importing the widgets library into this pure file.
