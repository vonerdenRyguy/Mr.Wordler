import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import '../village/block_homes.dart';
import '../village/decorations.dart';
import '../villagers/families.dart';
import '../villagers/villager_look.dart';
import '../villagers/villager_scenes.dart';
import '../villagers/villager_talk.dart';
import 'planet.dart' show kPlanetBoard;
import 'tiny_town.dart';

/// Someone who lives in a town, and the home they live in (null while they
/// have none of their own: then they lodge in a cottage).
@immutable
class TownFolk {
  const TownFolk(
      {required this.id, required this.name, this.harbor, this.best = false, this.home, this.wish, this.hearts = 0, this.partner, this.pal, this.look});
  final String id, name;

  /// What they wish for, as it reads after "wishes for", and their hearts: for
  /// what they say about town (villager_talk.dart).
  final String? wish;
  final int hearts;

  /// Who they live with (families.dart).
  final String? partner;

  /// Whom they visited last (catch_up.dart): these two seek each other out.
  final String? pal;

  /// The look they were given, so a town is drawn anew when it changes.
  final String? look;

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
      other.wish == wish &&
      other.hearts == hearts &&
      other.partner == partner &&
      other.pal == pal &&
      other.look == look &&
      other.home?.cell == home?.cell;

  @override
  int get hashCode => Object.hash(id, name, harbor, best, home?.cell, wish, hearts, partner, pal, look);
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
        use = -1,
        up = null,
        high = 0,
        hop = false;
  _Step.act(this.pose, this.seconds,
      {this.bubble, this.hold, this.mirror, this.put, this.door, this.use = -1, this.hop = false, this.high = 0})
      : path = null,
        up = null,
        inside = -1;
  _Step.up(this.use, this.seconds, this.up, {this.pose = 'idle_f', this.bubble, this.hold, this.mirror})
      : path = null,
        put = null,
        door = null,
        hop = false,
        high = 0,
        inside = -1;
  _Step.inside(this.inside, this.seconds, {this.bubble, this.hold})
      : path = null,
        up = null,
        use = inside,
        pose = null,
        mirror = null,
        put = null,
        door = null,
        high = 0,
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

  /// How far off the ground they are (a bench to sit on), or below where they
  /// would stand (down on a picnic rug).
  final double high;

  /// The door they are using, and the house they are in (-1: out of doors).
  final TownDoor? door;
  final int inside;

  /// The building that has something moving for them (-1: none), and where on it
  /// they are, from how many seconds this has lasted (see [TownPerch]).
  final int use;
  final ({double x, double y, double z, double seen}) Function(double t)? up;
}

/// Somebody up on a building: [x] right, [y] up and [z] to the front of where it
/// stands, in the units of its own model.
typedef TownPerch = ({int thing, double x, double y, double z});

/// How high the bridge's path is, [x] from its middle.
double bridgeHeight(double x) => 0.62 * (1 - (x / 1.4) * (x / 1.4)) + 0.06;

/// One villager about town, and how to draw them right now.
class TownWalker {
  TownWalker._(this.folk, this.look, this._home, this._lane, this._rnd);

  /// Someone standing in a picture outside the town (Me's islands, the
  /// Villagers page).
  TownWalker.standing(this.folk, {this.pose = 'idle_f', this.hop = 0, VillagerLook? look})
      : look = look ?? VillagerLook.of(folk.id, harbor: folk.harbor),
        _home = -1,
        _lane = 0,
        _rnd = math.Random(0);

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

  /// Where they are when they are up on something, and for the balloon how far
  /// it has risen with them (0 to 1).
  TownPerch? perch;
  double lift = 0;

  /// What they have set down beside them.
  ({String pic, Offset at})? put;

  /// Units off the ground (a happy hop).
  double hop = 0;

  /// A child is this much of a grown-up's size.
  late final double size = isKid(folk.id) ? 0.68 : 1;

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
/// A villager waiting by a building for a hand (spec-42): where they stand,
/// what they are doing ([pose] `wave`, `cheer` or a picture of life_sheet.dart)
/// and what they hold.
typedef TownHelper = ({String id, Offset at, String pose, String? held});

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
    for (final (i, p) in town.placed.indexed) {
      if (_wayTo(p.what, p.at) case final way?) {
        _places[_firstPiece + i] = way.gate;
        _pieces[_firstPiece + i] = (what: p.what, at: p.at, way: way.way);
      }
    }
    if (_places.isEmpty) return;
    for (final (n, f) in who.indexed) {
      final seed = f.id.codeUnits.fold((f.harbor ?? 0) * 7919 + 17, (a, b) => (a * 31 + b) & 0x3fffffff);
      final home = f.home == null ? -1 : town.things.indexWhere((t) => t.block?.cell == f.home!.cell);
      final w = TownWalker._(f, VillagerLook.of(f.id, harbor: f.harbor), home,
          // (A child skips along the edge of the road.)
          isKid(f.id) ? (n.isEven ? 0.3 : -0.3) : (n % 3 - 1) * 0.16, math.Random(seed));
      // They are out and about already when you look.
      w._where = home >= 0 ? home : _places.keys.elementAt(seed % _places.length);
      w._where = _pickPlace(w, first: true);
      w.at = _standAt(w, w._where);
      w._steps.add(_Step.act('idle_f', 0.4 + w._rnd.nextDouble() * 3));
      walkers.add(w);
    }
  }

  /// Only [who], standing still for a word job.
  TownLife.posing(this.town, TownHelper who, {bool best = false}) : _pose = who.pose {
    walkers.add(TownWalker._(TownFolk(id: who.id, name: '', best: best), VillagerLook.of(who.id), -1, 0, math.Random(1))
      ..at = who.at
      ..held = who.held);
    _strike();
  }

  // What the one of [TownLife.posing] is doing, and for how long already.
  String? _pose;
  double _posed = 0;

  void _strike() {
    final w = walkers.single, beat = _posed * 7;
    switch (_pose) {
      case 'wave':
        w.pose = 'wave_f${(2 + math.sin(beat * 1.6)).round()}';
      case 'cheer':
        w.pose = math.sin(beat) > 0 ? 'cheer_f3' : 'cheer_f2';
        w.hop = 0.12 * math.sin(beat).abs();
      default:
        w.pose = _pose!;
    }
  }

  // Where one can go, and the square of road it is on: houses and buildings by
  // their place in the town, then the ends of roads.
  final _places = <int, int>{};

  // The decorations near enough to a road to stroll over to, by their place
  // number: the way there from the road square in [_places].
  static const _firstPiece = 10000;
  final _pieces = <int, ({String what, Offset at, List<Offset> way})>{};

  // Where one stands before the decoration [what] at [at].
  Offset _beforePiece(String what, Offset at, double lane) =>
      at + town.front * (kDecorKinds[what]!.deep + 0.32) + town.right * (lane * 2.4);

  // From the road to the decoration [what] at [at] over the grass: straight, or
  // round its side. Null when there is no road near, or something in between.
  ({int gate, List<Offset> way})? _wayTo(String what, Offset at) {
    final k = kDecorKinds[what]!, to = _beforePiece(what, at, 0);
    bool open(Offset a, Offset b) {
      for (var i = 1; i <= 12; i++) {
        final p = a + (b - a) * (i / 12);
        if (town.things.any((t) => t.holds(p, town.front, town.right))) return false;
        for (final o in town.placed) {
          final q = p - o.at, wide = kDecorKinds[o.what]!.wide + 0.1, deep = kDecorKinds[o.what]!.deep + 0.1;
          final s = (q.dx * town.right.dx + q.dy * town.right.dy) / wide, d = (q.dx * town.front.dx + q.dy * town.front.dy) / deep;
          if (s * s + d * d < 1) return false;
        }
      }
      return true;
    }

    final near = [
      for (final c in town.cells)
        if ((TinyTown.spot(c) - to).distance < 5 && !_under.containsKey(c) && !_inHome(c)) c,
    ]..sort((a, b) => (TinyTown.spot(a) - to).distance.compareTo((TinyTown.spot(b) - to).distance));
    for (final c in near.take(12)) {
      final from = TinyTown.spot(c);
      for (final way in [
        const <Offset>[],
        for (final side in [-1.0, 1.0]) ...[
          [at + town.right * (side * (k.wide + 0.4)) + town.front * (k.deep + 0.32)],
          [at + town.right * (side * (k.wide + 0.4)), at + town.right * (side * (k.wide + 0.4)) + town.front * (k.deep + 0.32)],
        ],
      ]) {
        final all = [from, ...way, to];
        if ([for (var i = 1; i < all.length; i++) open(all[i - 1], all[i])].every((ok) => ok)) return (gate: c, way: way);
      }
    }
    return null;
  }

  // Squares joined by words are one land: nobody crosses the grass.
  final _land = <int, int>{};

  // Squares that have a house or building on them, and which.
  final _under = <int, int>{};

  /// How far each door in use stands open, 0 to 1.
  final doors = <TownDoor, double>{};

  /// How far each building's own moving part has got going for a visitor, 0 to
  /// 1: the bell rings, the swing swings, the bats fly.
  final stirs = <int, double>{};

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

  // Who waits by which thing for a hand, instead of going about.
  var _waits = const <String, int>{};

  /// [who] (villager to thing) stand waiting by those from now on; whoever is
  /// no longer among them goes about again from where they stood.
  void waitAt(Map<String, int> who) {
    if (mapEquals(who, _waits)) return;
    final before = _waits;
    _waits = who;
    for (final w in walkers) {
      final at = who[w.folk.id], was = before[w.folk.id];
      if (at == was || _pose != null) continue;
      if (at == null && !_places.containsKey(was)) continue;
      w._steps.clear();
      w._t = 0;
      w._in = -1;
      w._sits = -1;
      w
        ..bubble = null
        ..held = null
        ..put = null
        ..perch = null
        ..lift = 0
        ..hop = 0
        ..seen = 1
        ..mirror = false;
      if (at != null) {
        w._where = _places.containsKey(at) ? at : w._where;
        w.at = _waitSpot(at);
      }
      _stand(w);
    }
  }

  // By the front corner, clear of the door and of the ! overhead.
  Offset _waitSpot(int i) {
    final t = town.things[i], g = t.ground;
    return t.far + town.front * (g.front + 0.55) + town.right * math.min(1.1, g.right * 0.7);
  }

  // Waiting: a wave, then a while just looking your way.
  void _stand(TownWalker w) {
    w._steps
      ..add(_Step.act('wave', 1.7, mirror: false))
      ..add(_Step.act('idle_f', 2.2 + w._rnd.nextDouble() * 1.6));
    w.pose = 'idle_f';
  }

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
    if (_pose != null) {
      _posed += dt;
      return _strike();
    }
    final scene = _scene;
    for (final w in walkers) {
      // Whoever is in a talk stands still for it.
      if (scene == null || !identical(w, scene.a) && !identical(w, scene.b)) _step(w, dt);
    }
    _chat(dt);
    for (final w in walkers) {
      final use = w._steps.firstOrNull?.use ?? -1;
      if (use >= 0) stirs.putIfAbsent(use, () => 0);
    }
    for (final i in stirs.keys.toList()) {
      final used = walkers.any((w) => w._steps.firstOrNull?.use == i);
      final k = stirs[i]! + (used ? dt : -dt);
      k <= 0 && !used ? stirs.remove(i) : stirs[i] = k.clamp(0.0, 1.0).toDouble();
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

  /// Who is saying something right now, what, for how long already and how long
  /// it stays.
  ({TownWalker who, String text, double t, double stays})? talk;

  /// Seconds the longest line shows for.
  static const talkFor = 4.8;

  /// What this town has to talk about: words you have spelled, your name.
  TownNews news = TownNews();

  // Two of them talking: what is still to be said, after a breath.
  ({TownWalker a, TownWalker b, List<(TownWalker, String)> rest, double pause})? _scene;

  /// The two who are in a talk right now.
  (TownWalker, TownWalker)? get talking => _scene == null ? null : (_scene!.a, _scene!.b);

  /// Whether anyone talks here (off for other people's towns far off).
  bool talks = true;

  /// The hour of the day, for good mornings and good nights.
  int Function() hourNow = () => DateTime.now().hour;

  /// What day it is, for the lines of special days.
  DateTime today = DateTime.now();

  // Quiet until the next line, and every line said this visit.
  double _quiet = 3.5;
  final _said = <String>{}, _scenes = <String>{};
  final _talkRnd = math.Random();

  void _say(TownWalker who, String text) =>
      talk = (who: who, text: text, t: 0, stays: math.min(talkFor, 2.2 + text.length * 0.045));

  // Seconds nobody has met anyone.
  double _alone = 0;

  // On the road or standing about, not at a door or in the middle of something.
  bool _free(TownWalker w) {
    final s = w._steps.firstOrNull;
    return !w.hidden && w.perch == null && w.put == null && s?.door == null && (s?.use ?? -1) < 0;
  }

  bool _idle(TownWalker w) => !w.hidden && w.perch == null && w._steps.firstOrNull?.path == null;

  // The two of a talk look at each other; whoever speaks gives a little hop.
  void _face(({TownWalker a, TownWalker b, List<(TownWalker, String)> rest, double pause}) s) {
    for (final (w, o) in [(s.a, s.b), (s.b, s.a)]) {
      final d = o.at - w.at, now = talk;
      final speaks = now != null && identical(now.who, w), kid = w.size < 1;
      w
        ..pose = 'idle_q'
        ..mirror = d.dx * town.right.dx + d.dy * town.right.dy < 0
        ..bubble = null
        ..hop = speaks && now.t < (kid ? 1.4 : 0.45) ? 0.09 * math.sin(now.t * 7).abs() : 0;
    }
  }

  void _endScene() {
    _scene = null;
    _quiet = 12 + _talkRnd.nextDouble() * 8;
  }

  // Now and then somebody standing about says a line, or two of them have a
  // little talk (never two at once, never the same twice in a visit).
  void _chat(double dt) {
    final scene = _scene;
    if (scene != null && (_waits.containsKey(scene.a.folk.id) || _waits.containsKey(scene.b.folk.id))) {
      talk = null;
      return _endScene();
    }
    if (talk case final now?) {
      final t = now.t + dt;
      if (t > now.stays || now.who.hidden || !walkers.contains(now.who)) {
        talk = null;
        if (scene == null) _quiet = 14 + _talkRnd.nextDouble() * 10;
      } else {
        talk = (who: now.who, text: now.text, t: t, stays: now.stays);
      }
      if (scene != null) _face(scene);
      return;
    }
    if (scene != null) {
      _face(scene);
      if (scene.rest.isEmpty) return _endScene();
      final pause = scene.pause - dt;
      if (pause > 0) {
        _scene = (a: scene.a, b: scene.b, rest: scene.rest, pause: pause);
        return;
      }
      final (who, text) = scene.rest.first;
      _scene = (a: scene.a, b: scene.b, rest: scene.rest.sublist(1), pause: 0.35);
      return _say(who, text);
    }
    if (!talks) return;
    _quiet -= dt;
    if (_quiet > 0) return;
    final ready = [for (final w in walkers) if (_idle(w)) w];
    if (ready.isEmpty) {
      _quiet = 2;
      return;
    }
    // Two who meet stop for a talk. Give them a little while to meet before
    // somebody talks to themselves instead.
    if (_startScene([for (final w in walkers) if (_free(w)) w])) {
      _alone = 0;
      return;
    }
    if (walkers.length > 1 && _alone < 7) {
      _alone += 0.4;
      _quiet = 0.4;
      return;
    }
    _alone = 0;
    final w = ready[_talkRnd.nextInt(ready.length)];
    final t = _thing(w._where);
    final piece = _pieces[w._where];
    final near = t != null && (w.at - _standAt(w, w._where)).distance < 2.2;
    final others = _others(w);
    final line = _talkRnd.nextBool() || isKid(w.folk.id)
        ? pickMusing(_as(w), _scenes, _talkRnd, news: news, others: others, places: _sights)
        : null;
    final text = line ??
        pickLine(
          TalkFacts(
            name: w.folk.name,
            id: w.folk.id,
            place: near
                ? (t.block != null ? 'house' : t.pic)
                : piece != null && (w.at - piece.at).distance < 2.2
                    ? piece.what
                    : null,
            hour: hourNow(),
            day: today,
            wish: w.folk.wish,
            best: w.folk.best,
            visitor: w.folk.harbor != null,
            hearts: w.folk.hearts,
            friend: others.isEmpty ? null : others[_talkRnd.nextInt(others.length)].name,
          ),
          _said,
          _talkRnd,
        );
    if (text == null) {
      _quiet = 10;
      return;
    }
    _said.add(text);
    _say(w, text);
  }

  static Speaker _as(TownWalker w) => Speaker(id: w.folk.id, name: w.folk.name);

  List<Speaker> _others(TownWalker w, [TownWalker? and]) => [
        for (final o in walkers)
          if (!identical(o, w) && !identical(o, and) && o.folk.harbor == w.folk.harbor && o.folk.name.isNotEmpty) _as(o),
      ];

  // The buildings to talk about, as one says them.
  late final List<String> _sights = [
    for (final t in town.things)
      if (t.run != null && !t.pic.startsWith('shrine')) t.pic,
  ];

  // Two who stand near each other fall to talking: family before friends.
  bool _startScene(List<TownWalker> ready) {
    final pairs = <(double, TownWalker, TownWalker, Tie)>[];
    for (final (i, a) in ready.indexed) {
      for (final b in ready.skip(i + 1)) {
        if (a.folk.harbor != b.folk.harbor || a.folk.name.isEmpty || b.folk.name.isEmpty) continue;
        final d = (a.at - b.at).distance;
        if (d > 3 || d < 0.7 || _waits.containsKey(a.folk.id) || _waits.containsKey(b.folk.id)) continue;
        final tie = tieOf(a.folk.id, b.folk.id, partners: a.folk.partner == b.folk.id);
        pairs.add((_talkRnd.nextDouble() + (tie != Tie.friends ? 0.7 : a.folk.pal == b.folk.id ? 0.5 : 0), a, b, tie));
      }
    }
    pairs.sort((x, y) => y.$1.compareTo(x.$1));
    for (final (_, a, b, tie) in pairs) {
      final lines = pickScene(_as(a), _as(b), tie, _scenes, _talkRnd,
          news: news,
          others: _others(a, b),
          places: _sights,
          childless: !walkers.any((w) => isParentAndKid(w.folk.id, a.folk.id)));
      if (lines == null) continue;
      _scene = (a: a, b: b, rest: [for (final (s, text) in lines) (s.id == a.folk.id ? a : b, text)], pause: 0.3);
      return true;
    }
    return false;
  }

  void _step(TownWalker w, double dt) {
    if (w._steps.isEmpty) {
      w._sits = -1;
      _waits.containsKey(w.folk.id) ? _stand(w) : _plan(w);
    }
    final s = w._steps.first;
    w._t += dt;
    w._in = s.inside;
    w.hop = s.high;
    w.put = s.put;
    w.perch = null;
    w.seen = 1;
    w.bubble = s.bubble != null && w._t < math.max(2.6, s.seconds - 3) ? s.bubble : null;
    final up = (w._t / 0.3).clamp(0.0, 1.0);
    w.pop = up * (1 + 0.18 * math.sin((w._t / 0.45).clamp(0.0, 1.0) * math.pi));
    if (s.path case final path?) {
      final p = _along(path, w._t * speed);
      if (p.ahead != Offset.zero) {
        final side = p.ahead.dx * town.right.dx + p.ahead.dy * town.right.dy;
        final down = p.ahead.dx * town.front.dx + p.ahead.dy * town.front.dy;
        if (side.abs() > 0.6) w.mirror = side < 0;
        final frame = ((w._walked + w._t * speed) / (cycle * w.size) * 12).floor() % 12;
        w.pose = 'walk_${side.abs() > 0.6 ? 's' : down < 0 ? 'b' : 'f'}$frame';
      }
      w.at = p.at;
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
    if (s.up case final up?) {
      final p = up(w._t);
      w.perch = (thing: s.use, x: p.x, y: p.y, z: p.z);
      w.seen = p.seen;
      w.lift = ease((w._t - 0.6) / 3) * ease((s.seconds - 0.6 - w._t) / 3);
    }
    switch (s.pose) {
      case 'walk':
        w.pose = 'walk_s${(w._t * speed / (cycle * w.size) * 12).floor() % 12}';
      case 'sit':
        // Legs out on the way forward, tucked in on the way back.
        w.pose = 'sit_s${(1 + 1.4 * math.sin(w._t * swinging)).round().clamp(0, 2)}';
      case 'rest':
        // The same, sitting on a bench.
        w.pose = 'rest_f${(1 + 1.4 * math.sin(w._t * swinging)).round().clamp(0, 2)}';
      case 'dance':
        w.pose = 'dance_f${(w._t * 9).floor() % 8}';
      case 'bend':
        final low = (k * 4).round();
        w.pose = low == 0 ? 'idle_q' : 'bend_q$low';
        if (s.hold case final hold? when w._t > s.seconds * 0.6) w.held = hold.isEmpty ? null : hold;
      case 'wave':
        // The arm comes up, swings high up beside the head, and goes down again.
        final soon = math.min(w._t, s.seconds - w._t) < .1;
        w.pose = soon ? 'wave_f0' : 'wave_f${const [1, 2, 3, 3, 2, 1][(w._t * 11).floor() % 6]}';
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

  /// How fast a swing goes to and fro.
  static const swinging = 2.4;

  int _pickPlace(TownWalker w, {bool first = false}) {
    final land = _land[_places[w._where]];
    final places = [
      for (final e in _places.entries)
        if (_land[e.value] == land) e.key
    ];
    double worth(int i) {
      if (i == w._where && !first) return 0;
      final t = _thing(i);
      var k = _pieces.containsKey(i)
          ? 2.4
          : t == null
          ? 0.5
          : t.block != null
              ? 0.7
              : t.pic == 'house'
                  ? 1.2
                  : 3.0;
      // Room for everyone: less likely where somebody already is.
      for (final o in walkers) {
        if (identical(o, w) || o._where != i) continue;
        // But whoever they live with is good company.
        k *= isParentAndKid(o.folk.id, w.folk.id) || o.folk.id == w.folk.partner || o.folk.id == w.folk.pal ? 4 : 0.35;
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
    if (_pieces[i] case final p?) return _beforePiece(p.what, p.at, w._lane);
    if (t == null) return TinyTown.spot(_places[i]!) + r * w._lane;
    return switch (t.pic) {
      'garden' => t.far + f * (t.size * 0.55),
      'well' => t.far + r * (w._lane < 0 ? -0.8 : 0.8) + f * 0.3,
      'shell' => t.far + f * 0.75 + r * (w._lane * 2.4),
      'cabin' || 'lodge' || 'barn' || 'hut' || 'house' || 'fort' || 'castle' => t.door + r * (w._lane * 2.4),
      _ when t.run != null => t.far + f * (t.ground.front + 0.3) + r * (w._lane * 2.4),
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

  // Over the bridge [i], from its [from] end to its [to] end (-1 left, 0 the
  // middle, 1 right).
  _Step _over(int i, double from, double to) {
    final a = from * 1.36, b = to * 1.36, seconds = (b - a).abs() * 0.9 * town.things[i].size / speed;
    return _Step.up(i, seconds, (t) {
      final x = a + (b - a) * (t / seconds).clamp(0.0, 1.0);
      return (x: x, y: bridgeHeight(x), z: 0.0, seen: 1.0);
    }, pose: 'walk', mirror: to < from);
  }

  Offset _bridgeEnd(int i, int side) => _by(i, side * 1.36 * 0.9 * town.things[i].size, 0);

  // All of the way from where [w] is to place [to], keeping to one side of the
  // road: through the houses that stand on it, round the gardens and wells. With
  // [home] they go in there and stay.
  List<_Step> _travel(TownWalker w, int to, {bool home = false}) {
    final line = _line(w._where, to), n = line.length;
    final spots = [for (final c in line) TinyTown.spot(c)];
    final piece = _pieces[to], left = _pieces[w._where];
    Offset spot(int i) => i < n - 1 ? _toSide(spots, i, w._lane) : piece == null ? _standAt(w, to) : spots.last;
    final out = <_Step>[];
    // From a decoration back to the road first.
    var path = [w.at, if (left != null) ...[...left.way.reversed, spots.first]], i = 1;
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
      if (t.passing != Passing.doors) {
        final a = _seenFrom(u, before), b = _seenFrom(u, after);
        if (t.passing == Passing.over && a.$1 * b.$1 < 0 && math.min(a.$1.abs(), b.$1.abs()) > g.right * 0.7) {
          final from = a.$1 < 0 ? -1 : 1;
          out
            ..add(_Step.walk([...path, _bridgeEnd(u, from)]))
            ..add(_over(u, from.toDouble(), -from.toDouble()));
          path = [_bridgeEnd(u, -from)];
          continue;
        }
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
    if (piece != null) path.addAll([spots.last, ...piece.way]);
    return [...out, _Step.walk([...path, _standAt(w, to)])];
  }

  static Offset _toSide(List<Offset> line, int i, double lane) {
    final d = line[i + 1] - line[i - 1], l = d.distance;
    return l < 1e-6 ? line[i] : line[i] + Offset(-d.dy, d.dx) / l * lane;
  }

  // At the decoration [what], place [to]: everyone knows what it is for.
  void _enjoy(TownWalker w, int to, String what, Offset at, double long) {
    final out = w._steps, here = _standAt(w, to), left = w._lane < 0;
    // The first free seat, by how far to the right of the middle it is.
    double? seat(List<double> all) {
      for (final (i, s) in all.indexed) {
        final id = to * 4 + i;
        if (walkers.any((o) => !identical(o, w) && o._sits == id)) continue;
        w._sits = id;
        return s;
      }
      return null;
    }

    void sitDown(double side, double front, double high, String pose, double seconds, {String? bubble, bool? mirror}) {
      final foot = here + town.right * 0.0, on = at + town.right * side + town.front * front;
      final step = _beforePiece(what, at, 0) + town.right * side;
      out
        ..add(_Step.walk([foot, step]))
        ..add(_Step.act('idle_f', 0.25))
        ..add(_Step.walk([step, on]))
        ..add(_Step.act(pose, seconds, bubble: bubble, high: high, mirror: mirror ?? false))
        ..add(_Step.walk([on, step, foot]));
    }

    switch (kDecorKinds[what]!.use) {
      case DecorUse.smell:
        out
          ..add(_Step.act('bend', 2.6 + long, bubble: 'b_flower', mirror: !left))
          ..add(_Step.act('cheer', 1.4, bubble: 'b_heart', hop: true));
      case DecorUse.post:
        out
          ..add(_Step.act('idle_b', 1.2 + long))
          ..add(_Step.act('cheer', 1.8, bubble: 'b_heart', hop: true));
      case DecorUse.look:
        out
          ..add(_Step.act('idle_b', 1.8 + long, bubble: what == 'beehive' ? 'b_flower' : 'b_star'))
          ..add(_Step.act('wave', 1.6));
      case DecorUse.wave:
        out
          ..add(_Step.act('wave', 2.4, bubble: what == 'snowman' ? 'b_snow' : 'b_heart'))
          ..add(_Step.act('dance', 2.2 + long));
      case DecorUse.sit:
        // On the bench, or on a log each side of the fire.
        final fire = what == 'campfire';
        final s = seat(fire ? const [-0.69, 0.69] : const [-0.3, 0.3]);
        s == null
            ? out.add(_Step.act('wave', 2))
            : sitDown(s, 0.1, fire ? 0.06 : 0.12, 'rest', 8 + long * 6, bubble: fire ? 'b_star' : 'b_sun');
      case DecorUse.picnic:
        final s = seat(const [-0.55, 0.5]);
        s == null ? out.add(_Step.act('wave', 2)) : sitDown(s, 0.25, -0.14, 'rest', 9 + long * 6, bubble: 'b_heart');
      case DecorUse.ride:
        final s = seat(const [-0.66, 0.66]);
        s == null
            ? out.add(_Step.act('cheer', 2, hop: true))
            : sitDown(s, 0.06, s < 0 ? 0.12 : 0.42, 'sit', 7 + long * 4, bubble: 'b_music', mirror: s > 0);
      case DecorUse.feed:
        out
          ..add(_Step.act('bend', 2.8 + long, mirror: !left))
          ..add(_Step.act('wave', 1.8, bubble: 'b_heart'));
      case DecorUse.cheer:
        out
          ..add(_Step.act('idle_b', 1.2 + long))
          ..add(_Step.act('dance', 3 + long * 2, bubble: what == 'carousel' ? 'b_music' : 'b_star'))
          ..add(_Step.act('cheer', 1.4, hop: true));
      case DecorUse.dance:
        out.add(_Step.act('dance', 6 + long * 4, bubble: 'b_music'));
    }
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
    // Nobody goes on holiday without a suitcase, or to the beaver without a
    // log. What they came away with from the last place they carry along.
    final trip = switch (t?.pic) { 'hut' => 'bag', 'dam' => 'log', _ => '' };
    if (trip.isNotEmpty || w.held == 'bag') {
      if (w._in < 0 && (w.held ?? '') != trip) out.add(_Step.act('idle_f', 0.4, hold: trip));
      if (w._in >= 0) w.held = trip.isEmpty ? null : trip;
    }
    out.addAll(_travel(w, to));
    if (trip.isEmpty) out.add(_Step.act('idle_f', 0.3, hold: ''));
    w._where = to;
    if (_pieces[to] case final piece?) return _enjoy(w, to, piece.what, piece.at, long);
    if (t == null) {
      // The end of a road: a look round, and now and then a wave.
      out.add(_Step.act(long < 0.5 ? 'idle_f' : 'idle_q', 1.5 + long * 2, mirror: long < 0.25));
      if (rnd.nextInt(3) == 0) out.add(_Step.act('wave', 1.6, bubble: 'b_sun'));
      return;
    }
    final here = _standAt(w, to), way = (thing: to, side: 0);
    // In at the front, and out again after [seconds] with [hold].
    void visit(double seconds, {String? bubble, String? hold}) => out
      ..add(_Step.walk([here, _before(way)]))
      ..addAll(_enter(way))
      ..add(_Step.inside(to, seconds, bubble: bubble, hold: hold))
      ..add(_leave(way));
    switch (t.pic) {
      case 'farm':
        out
          ..add(_Step.act('bend', 2.4 + long * 0.5, mirror: w._lane < 0, hold: 'carrot'))
          ..add(_Step.act('hold_q', 0.8))
          ..add(_Step.act('cheer', 1.5, bubble: 'b_heart', hop: true));
      case 'barn':
        // An egg from under the hens.
        out
          ..add(_Step.act('bend', 2.6 + long, use: to, hold: 'egg'))
          ..add(_Step.act('hold_q', 1.2, bubble: 'b_heart'));
        visit(3 + long * 3);
      case 'mill' || 'windmill':
        visit(3.5 + long * 3, hold: 'sack');
        out
          ..add(_Step.act('hold_q', 1.2))
          ..add(_Step.act('wave', 1.4));
      case 'tower' || 'fort' || 'castle':
        // Up the stairs, and a wave from the top.
        final (y, z) = switch (t.pic) { 'tower' => (2.2, -0.35), 'fort' => (1.17, -0.4), _ => (1.12, 0.06) };
        final stay = 4.5 + long * 2;
        out
          ..add(_Step.walk([here, _before(way)]))
          ..addAll(_enter(way))
          ..add(_Step.inside(to, 1.2))
          ..add(_Step.up(to, stay, (t) {
            final k = (math.min(t, stay - t) / 0.5).clamp(0.0, 1.0).toDouble();
            return (x: 0.0, y: y - 0.5 * (1 - k), z: z, seen: k);
          }, pose: 'wave', bubble: 'b_sun'))
          ..add(_Step.inside(to, 1))
          ..add(_leave(way));
      case 'bridge':
        // Up to the middle, and a line in the water.
        final side = w._lane < 0 ? -1 : 1, on = 5.5 + long * 3;
        final corner = _by(to, side * (t.ground.right + 0.2), t.ground.front);
        ({double x, double y, double z, double seen}) top(double _) => (x: 0.0, y: bridgeHeight(0), z: 0.16, seen: 1.0);
        out
          ..add(_Step.walk([here, corner, _bridgeEnd(to, side)]))
          ..add(_over(to, side.toDouble(), 0))
          ..add(_Step.up(to, on, top, pose: 'hold_q', hold: 'rod', mirror: false))
          ..add(_Step.up(to, 1.8, top, pose: 'hold_q', hold: 'fishy', bubble: 'b_fish', mirror: false))
          ..add(_over(to, 0, side.toDouble()))
          ..add(_Step.walk([_bridgeEnd(to, side), corner, here]));
      case 'dam':
        out
          ..add(_Step.act('bend', 2, use: to, hold: ''))
          ..add(_Step.act('wave', 1.8, bubble: 'b_heart', use: to));
      case 'statue':
        // A look at it, then just the same.
        out
          ..add(_Step.act('idle_b', 1.4 + long))
          ..add(_Step.act('wave', 2.6, bubble: 'b_star'))
          ..add(_Step.act('cheer', 1.2, hop: true));
      case 'den':
        out
          ..add(_Step.act('idle_b', 0.8, use: to))
          ..add(_Step.act('bend', 3 + long, bubble: 'b_heart', use: to))
          ..add(_Step.act('wave', 1.5, use: to));
      case 'cave':
        visit(2.4 + long);
        out.add(_Step.act('cheer', 1.5, hop: true));
      case 'mine':
        visit(4 + long * 2, bubble: 'b_gem', hold: 'gem');
        out.add(_Step.act('cheer', 1.8, hop: true));
      case 'igloo':
        visit(4 + long * 2, bubble: 'b_snow', hold: 'snow');
        out.add(_Step.act('hold_q', 1.4));
      case 'tunnel':
        visit(2.2 + long);
        out.add(_Step.act('wave', 1.6));
      case 'cabin':
        visit(5 + long * 4, bubble: 'b_fire');
        out.add(_Step.act('wave', 1.6));
      case 'house':
        visit(4 + long * 3, bubble: 'b_heart');
        out.add(_Step.act('wave', 1.6));
      case 'lodge':
        final fire = t.seat;
        if (fire != null && !walkers.any((o) => !identical(o, w) && o._sits == to)) {
          w._sits = to;
          final left = w._lane < 0, by = fire + town.right * (left ? -0.72 : 0.72) + town.front * 0.12;
          out
            ..add(_Step.walk([here, by]))
            ..add(_Step.act('hold_q', 7 + long * 5, bubble: 'b_fire', hold: 'toast', mirror: !left))
            ..add(_Step.act('cheer', 1.3, hold: ''))
            ..add(_Step.walk([by, here]));
        } else {
          visit(5 + long * 4, bubble: 'b_fire');
        }
      case 'swing':
        if (walkers.any((o) => !identical(o, w) && o._sits == to)) {
          out.add(_Step.act('wave', 2));
        } else {
          w._sits = to;
          final seat = _by(to, 0.3 * 0.9 * t.size, 0.1);
          out
            ..add(_Step.walk([here, seat]))
            ..add(_Step.up(to, 8 + long * 5, (_) => (x: 0.3, y: 0.0, z: 0.0, seen: 1.0),
                pose: 'sit', bubble: 'b_music', mirror: false))
            ..add(_Step.walk([seat, here]))
            ..add(_Step.act('cheer', 1.3, hop: true));
        }
      case 'bell':
        out
          ..add(_Step.act('cheer', 3.4 + long, bubble: 'b_music', use: to))
          ..add(_Step.act('ear', 1.8, use: to));
      case 'kite':
        out
          ..add(_Step.act('cheer', 6 + long * 4, bubble: 'b_sun', use: to))
          ..add(_Step.act('wave', 1.4));
      case 'balloon':
        if (walkers.any((o) => !identical(o, w) && o._sits == to)) {
          out.add(_Step.act('wave', 2.4, bubble: 'b_sun'));
        } else {
          // Into the basket with a little jump, up for a look, and down.
          w._sits = to;
          final stay = 12 + long * 4, step = _by(to, 0, 0.1);
          out
            ..add(_Step.walk([here, step]))
            ..add(_Step.up(to, stay, (t) {
              final k = (math.min(t, stay - t) / 0.4).clamp(0.0, 1.0).toDouble();
              return (x: 0.0, y: 0.2 * k + 0.3 * math.sin(k * math.pi), z: 0.1 - 0.55 * k, seen: 1.0);
            }, pose: 'wave', bubble: 'b_sun'))
            ..add(_Step.walk([step, here]));
        }
      case 'boat':
        if (walkers.any((o) => !identical(o, w) && o._sits == to)) {
          // One sailor at a time: the next one loads a crate.
          out
            ..add(_Step.act('bend', 2.2 + long, use: to))
            ..add(_Step.act('wave', 1.6, bubble: 'b_sun'));
        } else {
          // Aboard with a little jump, off round the world, and back for tea.
          w._sits = to;
          final stay = 7 + long * 4, step = _by(to, 0.3, t.ground.front + 0.12);
          out
            ..add(_Step.walk([here, step]))
            ..add(_Step.up(to, stay, (t) {
              final k = (math.min(t, stay - t) / 0.45).clamp(0.0, 1.0).toDouble();
              return (x: 0.3, y: 0.42 * k + 0.35 * math.sin(k * math.pi), z: 0.8 - 1.05 * k, seen: 1.0);
            }, pose: 'wave', bubble: 'b_sun'))
            ..add(_Step.walk([step, here]))
            ..add(_Step.act('cheer', 1.2, hop: true));
        }
      case 'canoe':
        // A wipe along the side, a step back to look, and hooray.
        out
          ..add(_Step.act('bend', 2.6 + long, use: to, mirror: w._lane < 0))
          ..add(_Step.act('idle_b', 1.2))
          ..add(_Step.act('cheer', 1.5, bubble: 'b_fish', hop: true));
      case 'garden':
        // A flower from one bed, then one from the other, then up they go.
        final left = w._lane < 0, there = t.far - town.front * (t.size * 0.15);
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
        final seat = t.seat;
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
          visit(7 + long * 6, bubble: 'b_sun');
        }
        out.add(_Step.act('wave', 1.6));
      case 'well':
        out
          ..add(_Step.act('bend', 2.2 + long, bubble: 'b_drop', mirror: w._lane >= 0))
          ..add(_Step.act('hold_q', 0.8));
      default:
        out
          ..add(_Step.act('idle_b', 0.9 + long))
          ..add(_Step.act('wave', 1.6, bubble: t.block != null ? 'b_heart' : null))
          ..add(_Step.act('idle_f', 0.8 + long));
    }
  }
}
