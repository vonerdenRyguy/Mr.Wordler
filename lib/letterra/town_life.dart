import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../village/block_homes.dart';
import '../villagers/villager_look.dart';
import 'planet.dart' show kPlanetBoard;
import 'tiny_town.dart';

/// Someone who lives in a town, and the home they live in (null while they
/// have none of their own: then they lodge in a cottage).
@immutable
class TownFolk {
  const TownFolk({required this.id, required this.name, this.harbor, this.best = false, this.home});
  final String id, name;

  /// Whose village they live in, by harbor; null for your own.
  final int? harbor;
  final bool best;
  final BlockHome? home;

  @override
  bool operator ==(Object other) =>
      other is TownFolk &&
      other.id == id &&
      other.name == name &&
      other.harbor == harbor &&
      other.best == best &&
      other.home?.cell == home?.cell;

  @override
  int get hashCode => Object.hash(id, name, harbor, best, home?.cell);
}

/// A door of one of the town's houses: [side] 0 is the front door, -1 and 1 the
/// doors at its left and right side.
typedef TownDoor = ({int thing, int side});

/// One thing a villager does, then the next.
class _Step {
  _Step.walk(this.path, {this.door})
      : pose = null,
        seconds = 0,
        bubble = null,
        hold = null,
        mirror = null,
        put = null,
        inside = -1,
        hop = false;
  _Step.act(this.pose, this.seconds, {this.bubble, this.hold, this.mirror, this.put, this.door, this.hop = false})
      : path = null,
        inside = -1;
  _Step.inside(this.inside, this.seconds, {this.bubble})
      : path = null,
        pose = null,
        hold = null,
        mirror = null,
        put = null,
        door = null,
        hop = false;

  final List<Offset>? path;
  final String? pose;
  final double seconds;

  /// The picture over their head.
  final String? bubble;

  /// What they have in their hand from here on ('' puts it away). Bending down
  /// for it, they have it once they are down there.
  final String? hold;

  /// What they set down beside them for as long as this lasts.
  final ({String pic, Offset at})? put;

  /// Which way round they stand (null: as they came).
  final bool? mirror;
  final bool hop;

  /// The door they are using, and the house they are in (-1: out of doors).
  final TownDoor? door;
  final int inside;
}

/// One villager about town, and how to draw them right now.
class TownWalker {
  TownWalker._(this.folk, this.look, this._home, this._lane, this._rnd);

  final TownFolk folk;
  final VillagerLook look;

  /// The house they live in, by its place in the town (-1: none yet).
  final int _home;

  /// They keep to their own side of the path, so two never walk as one.
  final double _lane;
  final math.Random _rnd;

  Offset at = Offset.zero;

  /// Out of sight: at home, on holiday in the hut, or on the way through.
  bool get hidden => _in >= 0;
  int _in = -1;

  /// 0 as they go in at a front door, 1 out of doors.
  double seen = 1;

  /// The picture of them (life_sheet.dart), and whether it is turned round.
  String pose = 'idle_f';
  bool mirror = false;
  String? bubble, held;

  /// How big the picture over their head is (it pops up).
  double pop = 1;

  /// What they have set down beside them.
  ({String pic, Offset at})? put;

  /// Units off the ground (a happy hop).
  double hop = 0;

  final _steps = <_Step>[];
  int _where = 0, _visits = 0, _sits = -1;

  /// The place they are at or on their way to.
  int get going => _where;
  double _t = 0, _walked = 0;
}

/// What the villagers of a [TinyTown] are up to: they walk the words from place
/// to place, do something there (pick flowers in the garden, listen to the
/// shell, holiday by the hut, drink at the well), and whoever has a home goes
/// in for a while. A house on their road is no dead end: they go in at one door
/// and out at another. Only to look at: nothing here is saved.
class TownLife {
  TownLife(this.town, Iterable<TownFolk> who) {
    for (final c in town.cells) {
      _land[c] ??= _flood(c);
    }
    if (_land.isEmpty) return; // nowhere to walk yet
    for (final c in town.cells) {
      final i = town.things.indexWhere((t) => t.holds(TinyTown.spot(c), town.front, town.right));
      if (i >= 0) _under[c] = i;
    }
    for (final (i, t) in town.things.indexed) {
      if (t.cells.isNotEmpty) _places[i] = _nearest(t.cells, t.door);
    }
    // The ends of the roads, to stroll to and look about.
    for (final way in town.ways) {
      for (final c in [way.first, way.last]) {
        if (_under.containsKey(c) || _inHome(c) || _places.containsValue(c)) continue;
        _places[town.things.length + _places.length] = c;
      }
    }
    if (_places.isEmpty) return;
    for (final (n, f) in who.indexed) {
      final seed = f.id.codeUnits.fold((f.harbor ?? 0) * 7919 + 17, (a, b) => (a * 31 + b) & 0x3fffffff);
      final home = f.home == null ? -1 : town.things.indexWhere((t) => t.block?.cell == f.home!.cell);
      final w = TownWalker._(f, VillagerLook.of(f.id, harbor: f.harbor), home, (n % 3 - 1) * 0.16, math.Random(seed));
      // They are out and about already when you look.
      w._where = home >= 0 ? home : _places.keys.elementAt(seed % _places.length);
      w._where = _pickPlace(w, first: true);
      w.at = _standAt(w, w._where);
      w._steps.add(_Step.act('idle_f', 0.4 + w._rnd.nextDouble() * 3));
      walkers.add(w);
    }
  }

  // Where one can go, and the square of road it is on: houses and buildings by
  // their place in the town, then the ends of roads.
  final _places = <int, int>{};

  // Squares joined by words are one land: nobody crosses the grass.
  final _land = <int, int>{};

  // Squares that have a house or building on them, and which.
  final _under = <int, int>{};

  /// How far each door in use stands open, 0 to 1.
  final doors = <TownDoor, double>{};

  static const _sides = [1, -1, kPlanetBoard, -kPlanetBoard];

  int _flood(int from) {
    final queue = [from];
    while (queue.isNotEmpty) {
      final c = queue.removeLast();
      if (_land.containsKey(c)) continue;
      _land[c] = from;
      queue.addAll(_sides.map((s) => c + s).where(town.cells.contains));
    }
    return from;
  }

  bool _inHome(int c) => town.things.any((t) => t.block?.contains(c) ?? false);

  static int _nearest(Iterable<int> cells, Offset p) =>
      cells.reduce((a, b) => (TinyTown.spot(a) - p).distance <= (TinyTown.spot(b) - p).distance ? a : b);

  TinyThing? _thing(int place) => place < town.things.length ? town.things[place] : null;

  final TinyTown town;
  final walkers = <TownWalker>[];

  /// Squares a second.
  static const speed = 0.9;

  /// Squares for one whole walk cycle (two steps), so feet don't slide.
  static const cycle = 0.78;

  bool get isEmpty => walkers.isEmpty;

  /// Whether someone is in at house [i] (smoke from its chimney).
  bool isIn(int i) => walkers.any((w) => w._in == i);

  /// What whoever is in at house [i] is up to.
  String? bubbleAt(int i) {
    for (final w in walkers) {
      if (w._in == i && w.bubble != null) return w.bubble;
    }
    return null;
  }

  void tick(double dt) {
    for (final w in walkers) {
      _step(w, dt);
    }
    // Doors swing open for whoever is at them, and shut again behind them.
    for (final w in walkers) {
      if (w._steps.firstOrNull?.door case final d?) doors.putIfAbsent(d, () => 0);
    }
    for (final d in doors.keys.toList()) {
      final used = walkers.any((w) => w._steps.firstOrNull?.door == d);
      final open = doors[d]! + (used ? dt : -dt) * 4;
      open <= 0 && !used ? doors.remove(d) : doors[d] = open.clamp(0.0, 1.0).toDouble();
    }
  }

  void _step(TownWalker w, double dt) {
    if (w._steps.isEmpty) {
      w._sits = -1;
      _plan(w);
    }
    final s = w._steps.first;
    w._t += dt;
    w._in = s.inside;
    w.hop = 0;
    w.put = s.put;
    w.bubble = s.bubble != null && w._t < math.max(2.6, s.seconds - 3) ? s.bubble : null;
    final up = (w._t / 0.3).clamp(0.0, 1.0);
    w.pop = up * (1 + 0.18 * math.sin((w._t / 0.45).clamp(0.0, 1.0) * math.pi));
    if (s.path case final path?) {
      final p = _along(path, w._t * speed);
      if (p.ahead != Offset.zero) {
        final side = p.ahead.dx * town.right.dx + p.ahead.dy * town.right.dy;
        final down = p.ahead.dx * town.front.dx + p.ahead.dy * town.front.dy;
        if (side.abs() > 0.6) w.mirror = side < 0;
        final frame = ((w._walked + w._t * speed) / cycle * 12).floor() % 12;
        w.pose = 'walk_${side.abs() > 0.6 ? 's' : down < 0 ? 'b' : 'f'}$frame';
      }
      w.at = p.at;
      w.seen = 1;
      if (s.door case final d? when d.side == 0) {
        final q = w.at - town.things[d.thing].far;
        w.seen = ((q.dx * town.front.dx + q.dy * town.front.dy) / 0.14).clamp(0.0, 1.0).toDouble();
      }
      if (p.done) {
        w._walked += w._t * speed;
        _next(w);
      }
      return;
    }
    if (s.mirror case final mirror?) w.mirror = mirror;
    // How far into it they are: easing in, and out again at the end.
    double ease(double t) => t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t);
    final k = ease(w._t / 0.45) * ease((s.seconds - w._t) / 0.45);
    final stage = (k * 3).round();
    switch (s.pose) {
      case 'bend':
        final low = (k * 4).round();
        w.pose = low == 0 ? 'idle_q' : 'bend_q$low';
        if (s.hold case final hold? when w._t > s.seconds * 0.6) w.held = hold.isEmpty ? null : hold;
      case 'wave':
        w.pose = 'wave_f${const [0, 1, 2, 3, 3, 2, 1, 0][(w._t * 14).floor() % 8]}';
      case 'cheer':
        w.pose = stage == 0 ? 'idle_f' : 'cheer_f$stage';
      case 'ear':
        w.pose = stage == 0 ? 'idle_f' : 'ear_f$stage';
      case 'lounge':
        w.pose = 'lounge_l${(w._t * 3.2).floor() % 4}';
        // Up onto the chair with a little jump, and off it again.
        if (s.put case final bag?) {
          final chair = bag.at + town.right * 0.62 - town.front * 0.2;
          final on = math.min(w._t, s.seconds - w._t) / 0.35;
          w.at = chair + town.front * (0.55 * (1 - ease(on)));
          if (on < 1) w.pose = 'idle_f';
          w.hop = on < 1 ? math.sin(on.clamp(0.0, 1.0) * math.pi) * 0.2 : 0;
        }
      case final pose?:
        w.pose = pose;
    }
    if (s.pose != 'bend') {
      if (s.hold case final hold?) w.held = hold.isEmpty ? null : hold;
    }
    if (s.hop) w.hop = math.sin(w._t * 6.5).abs() * 0.13;
    if (w._t >= s.seconds) _next(w);
  }

  void _next(TownWalker w) {
    w._steps.removeAt(0);
    w._t = 0;
  }

  // Where [far] squares along [path] is, and which way it goes there.
  ({Offset at, Offset ahead, bool done}) _along(List<Offset> path, double far) {
    for (var i = 0; i + 1 < path.length; i++) {
      final d = path[i + 1] - path[i], l = d.distance;
      if (l < 1e-6) continue;
      if (far <= l) return (at: path[i] + d * (far / l), ahead: d / l, done: false);
      far -= l;
    }
    return (at: path.last, ahead: Offset.zero, done: true);
  }

  static const _special = {'garden', 'shell', 'hut', 'well', 'swing'};

  int _pickPlace(TownWalker w, {bool first = false}) {
    final land = _land[_places[w._where]];
    final places = [
      for (final e in _places.entries)
        if (_land[e.value] == land) e.key
    ];
    double worth(int i) {
      if (i == w._where && !first) return 0;
      final t = _thing(i);
      var k = t == null
          ? 0.5
          : _special.contains(t.pic)
              ? 3.0
              : t.block != null
                  ? 0.7
                  : 1.2;
      // Room for everyone: less likely where somebody already is.
      for (final o in walkers) {
        if (!identical(o, w) && o._where == i) k *= 0.35;
      }
      return k;
    }

    final all = [for (final i in places) worth(i)];
    var at = w._rnd.nextDouble() * all.fold(0.0, (a, b) => a + b);
    for (final (n, k) in all.indexed) {
      at -= k;
      if (k > 0 && at <= 0) return places[n];
    }
    return w._where;
  }

  // Where [w] stops at place [i]: in among the flowers, beside the well, or a
  // little to one side of a door.
  Offset _standAt(TownWalker w, int i) {
    final f = town.front, r = town.right, t = _thing(i);
    if (t == null) return TinyTown.spot(_places[i]!) + r * w._lane;
    return switch (t.pic) {
      'garden' => t.far + f * (t.size * 0.55),
      'well' => t.far + r * (w._lane < 0 ? -0.8 : 0.8) + f * 0.3,
      'shell' => t.far + f * 0.75 + r * (w._lane * 2.4),
      'swing' => t.far + f * 0.7 + r * (w._lane * 2.4),
      _ => t.door + r * (w._lane * 2.4),
    };
  }

  // The squares of the words from one place to another.
  List<int> _line(int from, int to) {
    final start = _places[from]!, end = _places[to]!;
    final back = <int, int>{start: start};
    final queue = [start];
    for (var i = 0; i < queue.length && !back.containsKey(end); i++) {
      for (final s in _sides) {
        final next = queue[i] + s;
        if (!town.cells.contains(next) || back.containsKey(next)) continue;
        back[next] = queue[i];
        queue.add(next);
      }
    }
    final line = [end];
    while (line.first != start) {
      line.insert(0, back[line.first]!);
    }
    return line;
  }

  // A spot beside thing [i]: [s] squares to the right and [d] down.
  Offset _by(int i, double s, double d) => town.things[i].far + town.right * s + town.front * d;

  (double, double) _seenFrom(int i, Offset p) {
    final q = p - town.things[i].far;
    return (q.dx * town.right.dx + q.dy * town.right.dy, q.dx * town.front.dx + q.dy * town.front.dy);
  }

  // Before a door, and just inside it. Going in at the side they pass behind
  // the wall, so they are gone from sight by then.
  Offset _before(TownDoor o) {
    final g = town.things[o.thing].ground;
    return o.side == 0
        ? _by(o.thing, 0, 0.32)
        : _by(o.thing, o.side < 0 ? g.left - 0.42 : g.right + 0.42, -0.4 * town.things[o.thing].size);
  }

  Offset _within(TownDoor o) {
    final g = town.things[o.thing].ground;
    return o.side == 0
        ? _by(o.thing, 0, 0)
        : _by(o.thing, o.side < 0 ? g.left + 0.25 : g.right - 0.25, -0.4 * town.things[o.thing].size);
  }

  // The side of thing [i] with the most room to walk along, [s] if it can be.
  int _side(int i, double s) {
    final first = s < 0 ? -1 : 1;
    for (final side in [first, -first]) {
      final p = _before((thing: i, side: side));
      if (town.things.every((t) => !t.holds(p, town.front, town.right))) return side;
    }
    return first;
  }

  // Whoever comes from (or goes to) behind a house uses the side door: the
  // back one could never be seen.
  TownDoor _doorTo(int i, Offset p) {
    final g = town.things[i].ground;
    final (s, d) = _seenFrom(i, p);
    if (d > -0.15) return (thing: i, side: 0);
    if (s < g.left || s > g.right) return (thing: i, side: s < 0 ? -1 : 1);
    return (thing: i, side: _side(i, s));
  }

  // From [p] to before door [o]: round the back corner if need be.
  List<Offset> _reach(TownDoor o, Offset p) {
    if (o.side == 0) return [_before(o)];
    final g = town.things[o.thing].ground;
    final (s, d) = _seenFrom(o.thing, p);
    final out = o.side < 0 ? g.left - 0.42 : g.right + 0.42;
    return [
      if (d < g.back + 0.2 && s > g.left - 0.2 && s < g.right + 0.2) _by(o.thing, out, g.back - 0.1),
      _before(o),
    ];
  }

  List<_Step> _enter(TownDoor o) => [
        _Step.act(o.side == 0 ? 'idle_b' : 'idle_s', 0.35, door: o, mirror: o.side == 0 ? null : o.side > 0),
        _Step.walk([_before(o), _within(o)], door: o),
      ];

  _Step _leave(TownDoor o) => _Step.walk([_within(o), _before(o)], door: o);

  // All of the way from where [w] is to place [to], keeping to one side of the
  // road: through the houses that stand on it, round the gardens and wells. With
  // [home] they go in there and stay.
  List<_Step> _travel(TownWalker w, int to, {bool home = false}) {
    final line = _line(w._where, to), n = line.length;
    final spots = [for (final c in line) TinyTown.spot(c)];
    Offset spot(int i) => i >= n - 1 ? _standAt(w, to) : _toSide(spots, i, w._lane);
    final out = <_Step>[];
    var path = [w.at], i = 1;
    if (w._in >= 0) {
      // Out of the house first, by the door nearest to where they are going.
      final from = w._in;
      while (i < n - 1 && _under[line[i]] == from) {
        i++;
      }
      final o = i == 1 ? (thing: from, side: 0) : _doorTo(from, spot(i));
      out.add(_leave(o));
      path = _reach(o, spot(i)).reversed.toList();
    }
    while (i < n - 1) {
      final u = _under[line[i]];
      if (u == null) {
        path.add(spot(i++));
        continue;
      }
      while (i < n - 1 && _under[line[i]] == u) {
        i++;
      }
      final t = town.things[u], before = path.last, after = spot(i), g = t.ground;
      if (t.passing == Passing.around) {
        final a = _seenFrom(u, before), b = _seenFrom(u, after);
        final side = _side(u, a.$1 + b.$1), s = side < 0 ? g.left - 0.25 : g.right + 0.25;
        double row(double d) => d.clamp(g.back - 0.1, g.front + 0.15).toDouble();
        path.addAll([_by(u, s, row(a.$2)), _by(u, s, row(b.$2))]);
        continue;
      }
      final come = _doorTo(u, before);
      path.addAll(_reach(come, before));
      if (home && i >= n - 1 && u == to) {
        return [...out, _Step.walk(path), ..._enter(come)];
      }
      var go = _doorTo(u, after);
      if (go == come) {
        // In and out at one door would be silly: they walk on past it.
        path.addAll(_reach(go, after).reversed.skip(1));
        continue;
      }
      out
        ..add(_Step.walk(path))
        ..addAll(_enter(come))
        ..add(_Step.inside(u, 1.1))
        ..add(_leave(go));
      path = _reach(go, after).reversed.toList();
    }
    if (home) {
      final o = (thing: to, side: 0);
      return [...out, _Step.walk([...path, _before(o)]), ..._enter(o)];
    }
    if (_thing(to)?.pic == 'garden') path.add(_by(to, 0, town.things[to].ground.front + 0.1));
    return [...out, _Step.walk([...path, _standAt(w, to)])];
  }

  static Offset _toSide(List<Offset> line, int i, double lane) {
    final d = line[i + 1] - line[i - 1], l = d.distance;
    return l < 1e-6 ? line[i] : line[i] + Offset(-d.dy, d.dx) / l * lane;
  }

  void _plan(TownWalker w) {
    final out = w._steps, rnd = w._rnd, long = rnd.nextDouble();
    if (w._home >= 0 && w._where != w._home && w._visits >= 2 + rnd.nextInt(2)) {
      // Home for a while.
      w._visits = 0;
      out
        ..addAll(_travel(w, w._home, home: true))
        ..add(_Step.inside(w._home, 6 + long * 8));
      w._where = w._home;
      return;
    }
    w._visits++;
    final to = _pickPlace(w);
    if (to == w._where) {
      out.add(_Step.act('idle_f', 2 + long));
      return;
    }
    final t = _thing(to);
    // Nobody goes on holiday without a suitcase.
    final trip = t?.pic == 'hut' ? 'bag' : '';
    if (w._in < 0 && (w.held ?? '') != trip) out.add(_Step.act('idle_f', 0.4, hold: trip));
    if (w._in >= 0) w.held = trip.isEmpty ? null : trip;
    out.addAll(_travel(w, to));
    w._where = to;
    if (t == null) {
      // The end of a road: a look round, and now and then a wave.
      out.add(_Step.act(long < 0.5 ? 'idle_f' : 'idle_q', 1.5 + long * 2, mirror: long < 0.25));
      if (rnd.nextInt(3) == 0) out.add(_Step.act('wave', 1.6, bubble: 'b_sun'));
      return;
    }
    switch (t.pic) {
      case 'garden':
        // A flower from one bed, then one from the other, then up they go.
        final left = w._lane < 0, here = _standAt(w, to), there = t.far - town.front * (t.size * 0.15);
        out
          ..add(_Step.act('bend', 2.4 + long * 0.5, bubble: 'b_flower', mirror: left, hold: 'bunch'))
          ..add(_Step.act('hold_q', 0.6))
          ..add(_Step.walk([here, there]))
          ..add(_Step.act('bend', 1.9, mirror: !left))
          ..add(_Step.act('hold_q', 0.5))
          ..add(_Step.act('cheer', 1.6, bubble: 'b_heart', hop: true))
          ..add(_Step.walk([there, t.far + town.front * (t.ground.front + 0.1), t.door + town.right * w._lane]));
      case 'shell':
        out
          ..add(_Step.act('bend', 1.8, hold: 'shellet'))
          ..add(_Step.act('ear', 3.2 + long, bubble: 'b_music'))
          ..add(_Step.act('cheer', 1.4, bubble: 'b_heart', hop: true))
          ..add(_Step.act('bend', 1.4, hold: ''));
      case 'hut':
        final here = _standAt(w, to), seat = t.seat;
        out.add(_Step.act('cheer', 1.4, bubble: 'b_sun', hop: true));
        if (seat != null && !walkers.any((o) => !identical(o, w) && o._sits == to)) {
          // Down with the suitcase, and back in the deck chair in the sun.
          w._sits = to;
          final chair = seat - town.right * 0.3 + town.front * 0.28, bag = (pic: 'bag', at: chair - town.right * 0.62 + town.front * 0.2);
          final foot = chair + town.front * 0.55;
          out
            ..add(_Step.walk([here, foot]))
            ..add(_Step.act('idle_f', 0.4, hold: ''))
            ..add(_Step.act('lounge', 9 + long * 6, bubble: 'b_sun', put: bag))
            ..add(_Step.act('idle_f', 0.4, hold: 'bag'))
            ..add(_Step.walk([foot, here]));
        } else {
          final o = (thing: to, side: 0);
          out
            ..add(_Step.walk([here, _before(o)]))
            ..addAll(_enter(o))
            ..add(_Step.inside(to, 7 + long * 6, bubble: 'b_sun'))
            ..add(_leave(o));
        }
        out.add(_Step.act('wave', 1.6));
      case 'well':
        out
          ..add(_Step.act('bend', 2.2 + long, bubble: 'b_drop', mirror: w._lane >= 0))
          ..add(_Step.act('hold_q', 0.8));
      case 'swing':
        out.add(_Step.act('cheer', 2.6 + long, bubble: 'b_music', hop: true));
      default:
        out
          ..add(_Step.act('idle_b', 0.9 + long))
          ..add(_Step.act('wave', 1.6, bubble: t.block != null ? 'b_heart' : null))
          ..add(_Step.act('idle_f', 0.8 + long));
    }
  }
}
