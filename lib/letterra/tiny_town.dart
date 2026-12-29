import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../village/block_homes.dart';
import '../village/decorations.dart';
import 'globe_painter.dart';
import 'life_sheet.dart';
import 'planet.dart';
import 'port.dart';

/// A village on the planet as a little town, exactly as it is spelled (Ryan,
/// 2026-12-15): every word is a road on its own squares, a building word's
/// building stands on its word, and a house stands only where a block of
/// letters is a home. Nothing is made up to fill the place.
///
/// Up close every square is where it is on the board. Seen from further off the
/// same town is drawn bigger than its ground ([spread]), so its shape can still
/// be made out from space.
class TinyTown {
  TinyTown._(this.things, this.ways, this.cells, this.boats, this.canoes, this.anchor, this.middle, this.front,
      this.right, this.decor, this._most);

  final List<TinyThing> things;

  /// The road of every word, square by square.
  final List<List<int>> ways;

  /// Every square that is road (or has a house on it).
  final Set<int> cells;

  /// The squares that are somebody's yard.
  late final Set<int> yards = {
    for (final t in things)
      if (t.block != null) ...t.cells,
  };

  /// The squares whose letter shows on the road: those of every word that is
  /// neither a building nor all inside a yard.
  late final Set<int> spelled = () {
    final buildings = [for (final t in things) if (t.run != null) t.cells.toSet()];
    return {
      for (final way in ways)
        if (!buildings.any((b) => b.length == way.length && b.containsAll(way)))
          for (final c in way)
            if (!yards.contains(c)) c,
    };
  }();

  /// BOAT and CANOE stand on their own words, up on their stocks, and each puts
  /// one more on the water too: how many ([boats] counts the canoes as well). A DOCK is a boathouse on its own word; a harbor only ever has
  /// the one pier it came with.
  final int boats, canoes;

  /// The spot that stays put when the town is drawn bigger: its edge nearest
  /// the sea, so it only ever grows inland. And the middle of its letters.
  final Offset anchor, middle;

  /// One square down and one square right on the screen, for someone looking at
  /// this harbor (dx is columns, dy is rows).
  final Offset front, right;

  /// Trees, lamps and shells: only to look at.
  final List<({String pic, Offset at, double size})> decor;

  /// What you put on the grass yourself, each by its place in
  /// [GlobeVillage.decor]. One whose ground has been built over isn't here: it
  /// is back in its box.
  final placed = <({String what, Offset at, int index})>[];

  /// Whether [what] can stand on square [cell]: on open grass near the words,
  /// clear of roads, houses and the others in [placed].
  bool hasRoom(String what, int cell, {int? except}) {
    final kind = kDecorKinds[what]!, at = spot(cell);
    double side(Offset d) => (d.dx * right.dx + d.dy * right.dy).abs();
    double down(Offset d) => d.dx * front.dx + d.dy * front.dy;
    const lantern = Offset(kLanternCol + 0.5, kLanternRow + 0.5);
    final off = (at - lantern).distance;
    if (off > kShoreEdge - 1.6 - kind.deep) return false;
    for (final r in [at, at - front * kind.deep, at + front * kind.deep, at - right * kind.wide, at + right * kind.wide]) {
      if (bandAt(r.dy.floor(), r.dx.floor()) case Band.ribbonRiver || Band.deep) return false;
    }
    var near = double.infinity;
    for (final c in cells) {
      final d = spot(c) - at;
      near = math.min(near, d.distance);
      if (side(d) < kind.wide + 0.45 && down(d).abs() < kind.deep + 0.45) return false;
    }
    if (near > kDecorReach) return false;
    for (final t in things) {
      final d = at - t.far, g = t.ground;
      final s = d.dx * right.dx + d.dy * right.dy, f = down(d);
      if (s > g.left - kind.wide && s < g.right + kind.wide && f > g.back - kind.deep && f < g.front + kind.deep + 0.2) return false;
    }
    for (final o in placed) {
      if (o.index == except) continue;
      final k = kDecorKinds[o.what]!, d = o.at - at;
      if (side(d) < kind.wide + k.wide + 0.1 && down(d).abs() < kind.deep + k.deep + 0.1) return false;
    }
    return decor.every((d) => !const {'beach', 'camp'}.contains(d.pic) || (d.at - at).distance > kind.wide + 1);
  }

  /// The free square for [what] nearest to [p]; null when there is none about.
  int? roomNear(String what, Offset p, {int? except, bool Function(int cell)? ok}) {
    const reach = 9;
    final c0 = p.dx.floor(), r0 = p.dy.floor();
    final all = [
      for (var r = r0 - reach; r <= r0 + reach; r++)
        for (var c = c0 - reach; c <= c0 + reach; c++)
          if (r >= 0 && c >= 0 && r < kPlanetBoard && c < kPlanetBoard) r * kPlanetBoard + c,
    ]..sort((a, b) => (spot(a) - p).distance.compareTo((spot(b) - p).distance));
    for (final cell in all) {
      if ((ok == null || ok(cell)) && hasRoom(what, cell, except: except)) return cell;
    }
    return null;
  }

  // Puts out what still has room, and takes away the trees in their way.
  void _decorate(List<Placed> all) {
    for (final (i, d) in all.indexed) {
      if (hasRoom(d.what, d.cell)) placed.add((what: d.what, at: spot(d.cell), index: i));
    }
    decor.removeWhere((tree) => placed.any((p) {
          final k = kDecorKinds[p.what]!, q = tree.at - p.at;
          final s = (q.dx * right.dx + q.dy * right.dy).abs(), f = q.dx * front.dx + q.dy * front.dy;
          return s < k.wide + 1 && f > -k.deep - 0.8 && f < k.deep + 3.4;
        }));
  }

  /// The most it is ever spread out.
  final double _most;

  static final _made = Expando<TinyTown>();

  static TinyTown of(GlobeVillage v) => _made[v] ??= _make(v).._decorate(v.decor);

  /// Pixels a square from which everything is at its true size.
  static const double _exact = 24;

  /// How many times its true size the town is drawn at, seen as [proj] does: 1
  /// up close.
  double spread(GlobeProjection proj) =>
      math.pow(_exact / proj.cellPixels, 0.6).toDouble().clamp(1.0, _most).toDouble();

  /// How far off it is seen (spec-42): 1 from space, where the roads would only
  /// tangle, so its buildings stand big on one clearing; 0 up close, where
  /// everything is on its own squares again.
  double far(GlobeProjection proj) {
    final t = ((7.5 - proj.cellPixels) / 3.5).clamp(0.0, 1.0).toDouble();
    return t * t * (3 - 2 * t);
  }

  /// How many times bigger a building is drawn from space.
  static const farBig = 2.5;

  /// Where each of [things] stands from space: near its own word, but pushed
  /// apart so none hides another.
  late final List<Offset> farSpots = () {
    final at = [for (final t in things) t.far];
    if (at.isEmpty) return at;
    final c = at.reduce((a, b) => a + b) / at.length.toDouble();
    for (var i = 0; i < at.length; i++) {
      at[i] = c + (at[i] - c) * 0.8;
    }
    for (var n = 0; n < 200; n++) {
      var moved = false;
      for (var i = 0; i < at.length; i++) {
        for (var j = 0; j < i; j++) {
          final need = 1.02 * farBig * (things[i].size + things[j].size);
          var d = at[i] - at[j];
          if (d.distance < 0.01) d = Offset(0.1 * (i + 1), 0.07);
          // Rows may stand closer than neighbours side by side.
          final s = d.dx * right.dx + d.dy * right.dy, f = (d.dx * front.dx + d.dy * front.dy) * 1.25;
          final len = math.sqrt(s * s + f * f);
          if (len >= need - 0.05) continue;
          moved = true;
          final push = d / d.distance * ((need - len) / 2 * 0.5);
          at[i] += push;
          at[j] -= push;
        }
      }
      // Never in the sea.
      for (var i = 0; i < at.length; i++) {
        const l = Offset(kLanternCol + 0.5, kLanternRow + 0.5);
        final r = at[i] - l;
        if (r.distance > kShoreEdge - 5) at[i] = l + r / r.distance * (kShoreEdge - 5.0);
      }
      if (!moved) break;
    }
    return at;
  }();

  /// The middle of the clearing seen from space.
  late final Offset farMiddle =
      farSpots.isEmpty ? middle : farSpots.reduce((a, b) => a + b) / farSpots.length.toDouble();

  /// Where [things]' [i] stands, seen as [proj] does (see [far]).
  Offset standing(int i, GlobeProjection proj) {
    final f = far(proj);
    return f == 0 ? things[i].far : Offset.lerp(things[i].far, farSpots[i], f)!;
  }

  /// Where [p] is drawn when the town is [k] times its size.
  Offset place(Offset p, double k) => anchor + (p - anchor) * k;

  static Offset spot(int cell) => Offset(cell % kPlanetBoard + 0.5, cell ~/ kPlanetBoard + 0.5);

  /// Pictures that lie on the ground rather than stand on it.
  static const flat = {'garden', 'shell'};

  /// The picture for a building word (life_sheet.dart).
  static String picFor(String word) =>
      kLifeSheet.containsKey(word.toLowerCase()) ? word.toLowerCase() : 'cot_meadow1';

  /// How far behind its road a building stands, for one drawn at [size]: the
  /// road runs past its door, or past the edge of its beds or its water.
  static double _back(String pic, double size) => switch (pic) {
        'garden' => 0.35 + size,
        'hut' => 0.65,
        'shell' => 0.75,
        // People walk over it.
        'bridge' => 0,
        _ => kTownGround[pic] == null ? 0.3 : 0.26 + kTownGround[pic]!.front * size,
      };

  static TinyTown _make(GlobeVillage v) {
    final turns = harborTurn(v.slot) % 4;
    final front = const [Offset(0, 1), Offset(1, 0), Offset(0, -1), Offset(-1, 0)][turns];
    final right = Offset(front.dy, -front.dx);
    final down = front.dy.round() * kPlanetBoard + front.dx.round();
    final lon = v.letters.isEmpty ? slotAngle(v.slot) : portAngle(v.slot, v.letters.keys);
    const lantern = Offset(kLanternCol + 0.5, kLanternRow + 0.5);
    final out = Offset(math.sin(lon), math.cos(lon)), along = Offset(math.cos(lon), -math.sin(lon));
    double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

    // The roads: every word of letters that count.
    final filled = {
      for (final c in v.letters.keys)
        if (!v.loose.contains(c)) c
    };
    final ways = <List<int>>[], cells = <int>{};
    for (final step in const [1, kPlanetBoard]) {
      for (final cell in filled) {
        if (filled.contains(cell - step)) continue;
        final run = [for (var i = cell; filled.contains(i); i += step) i];
        if (run.length < 2) continue;
        ways.add(run);
        cells.addAll(run);
      }
    }

    final things = <TinyThing>[];
    var boats = 0, canoes = 0;
    void sail(String word) {
      if (word == 'BOAT' || word == 'CANOE') boats++;
      if (word == 'CANOE') canoes++;
    }

    // A building word's letters hold up its building, never a house as well.
    for (final h in blockHomesOf(v)) {
      final wide = h.wide(turns), deep = h.deep(turns);
      final mid = Offset(h.col + h.cols / 2, h.row + h.rows / 2);
      // On its block, its door on the front row of letters.
      final door = mid + front * (deep / 2 - 0.5);
      final pics = _cottages[h.band]!;
      final pic = pics[(h.row + h.col) % pics.length];
      // A cottage is one house. Anything wider is a manor: a big house between
      // two wings as wide as its block, and more of it behind when it is deep.
      final size = wide < 3 ? 1.0 : math.min(wide, deep + 1) * 0.3;
      final parts = <TownPart>[];
      if (deep >= 3) {
        parts.add((pic: pic, at: -front * (deep - 1.9), size: size * (wide < 3 ? 0.9 : 1.05)));
      }
      if (wide >= 3) {
        final wing = size * 0.76, side = wide / 2 - wing * 1.1;
        for (final s in [-side, side]) {
          parts.add((pic: pic, at: right * s - front * 0.22, size: wing));
        }
      }
      parts.add((pic: pic, at: Offset.zero, size: size));
      things.add(TinyThing._(pic, door - front * 0.3, door, size, h.cells, null, h, parts));
    }
    // Letters of plain words (some are in a building word too): a building
    // hides as few of them as it can.
    final built = {for (final r in v.buildingRuns) (r.cells.first, r.cells.last)};
    final plain = {
      for (final w in ways)
        if (!built.contains((w.first, w.last))) ...w,
    };
    for (final t in things) {
      plain.removeAll(t.cells);
    }
    // Building words first in the order they stand, each where it hides the
    // fewest letters of plain words (Ryan, 2026-12-26: the well stood on NAME).
    for (final (i, run) in v.buildingRuns.indexed) {
      if (run.cells.isEmpty) continue;
      sail(run.word);
      final n = run.cells.length;
      final across = n > 1 && (run.cells[1] - run.cells[0]).abs() != down.abs();
      // In the middle of its word, the road running past its door.
      final mid = (spot(run.cells.first) + spot(run.cells.last)) / 2;
      final ahead = n > 1 ? (spot(run.cells.last) - spot(run.cells.first)) / (n - 1.0) : right;
      final pic = picFor(run.word);
      final full = across ? (n * 0.31).clamp(0.95, pic == 'garden' ? 1.15 : 1.3).toDouble() : 0.95;
      // How much is wrong with it standing [back] behind [door] at size [s]:
      // the letters it hides, then being too near another building, then every
      // step away from the middle and the full size.
      final depth = kTownGround[pic]?.front ?? 0.15;
      double trouble(Offset door, double back, double s) {
        final wide = kTownHalf[pic] ?? 1.1;
        var k = 0.0;
        for (final c in plain) {
          final p = spot(c) - door + front * back;
          final up = -dot(p, front), side = dot(p, right).abs();
          if (side >= wide * s + 0.42 || up <= -(depth * s + 0.4)) continue;
          final tall = (kTownTall[pic] ?? 3.0) * s;
          // The one row a building may stand on is its own word's.
          if (up < tall + 0.25) k += 10;
        }
        for (final t in things) {
          final d = t.far - door + front * back;
          final x = dot(d, right).abs(), y = dot(d, front).abs();
          if (x < (s + t.size) * 0.95 && y < 1.5) k += 14;
        }
        return k;
      }

      var best = (at: mid, back: _back(pic, full), size: full), least = double.infinity;
      final spare = math.max(0.0, n / 2 - (across ? 1.3 : 0.8));
      for (final (step, s) in [for (final z in pic == 'garden' || pic == 'bridge' ? const [1.0] : const [1.0, 0.88, 0.76]) (1 - z, full * z)]) {
        final behind = _back(pic, s);
        for (final back in pic == 'garden' || pic == 'bridge' ? [behind] : pic == 'shell' ? [behind, 0.0] : [behind, 0.0, -0.45]) {
          for (var far = 0.0; far <= spare; far += 0.5) {
            for (final by in far == 0 ? const [0.0] : [-far, far]) {
              final at = mid + ahead * by;
              final k = trouble(at, back, s) + far * 1.2 + step * 12 + (behind - back) * 2;
              if (k < least - 1e-6) {
                least = k;
                best = (at: at, back: back, size: s);
              }
            }
          }
        }
      }
      things.add(TinyThing._(pic, best.at - front * best.back, best.at, best.size, run.cells, i, null,
          [(pic: pic, at: Offset.zero, size: best.size)]));
    }
    // A shrine stands beside the square it was found on: behind it if that is
    // open grass, else wherever it covers the fewest letters.
    for (final s in v.shrines) {
      final at = spot(s.cell), g = kTownGround[s.pic]!;
      const big = 1.25;
      var best = at - front * 1.2, least = 1 << 20;
      for (final by in [-front * 1.2, front * 2.65, right * 2.0 + front * 0.4, -right * 2.0 + front * 0.4, -front * 3.2]) {
        var over = 0;
        for (final c in filled) {
          final q = spot(c) - at - by, side = dot(q, right), deep = dot(q, front);
          if (side > g.left * big - 0.4 && side < g.right * big + 0.4 && deep > g.back * big - 0.4 && deep < g.front * big + 0.4) over++;
        }
        for (final t in things) {
          if ((t.far - at - by).distance < 2) over += 3;
        }
        if (over >= least) continue;
        least = over;
        best = at + by;
      }
      things.add(TinyThing._(s.pic, best, at, big, [s.cell], null, null, [(pic: s.pic, at: Offset.zero, size: big)]));
    }
    if (v.letters.isEmpty) {
      // Only their names are known (an older phone in the family).
      for (final (i, w) in v.buildings.take(6).indexed) {
        sail(w);
        final at = lantern + out * (kShoreEdge - 9.0 - (i ~/ 3) * 3.5) + along * ((i % 3 - 1) * 3.5);
        final pic = picFor(w);
        things.add(TinyThing._(pic, at, at + front * 0.4, 1, const [], null, null, [(pic: pic, at: Offset.zero, size: 1)]));
      }
    }

    // The middle of it all, and its edge towards the sea.
    var middle = lantern + out * (kShoreEdge - 7.0), anchor = middle, most = 4.5;
    if (cells.isNotEmpty) {
      var far = -1e9, near = 1e9, left = 1e9, to = -1e9;
      middle = Offset.zero;
      for (final c in cells) {
        final p = spot(c), d = dot(p - lantern, out), s = dot(p - lantern, along);
        middle += p / cells.length.toDouble();
        far = math.max(far, d);
        near = math.min(near, d);
        left = math.min(left, s);
        to = math.max(to, s);
      }
      anchor = lantern + out * far + along * ((left + to) / 2);
      // A big village needs no help to be seen.
      most = (75 / math.max(far - near, to - left)).clamp(1.0, 4.5).toDouble();
    }

    // Trees and lamps on the empty squares round it, never on a road and never
    // just below one, where they would hide whoever walks there.
    final decor = <({String pic, Offset at, double size})>[];
    final rnd = math.Random(cells.isEmpty ? v.slot : cells.reduce(math.min));
    final blocked = {
      for (final t in things)
        for (final p in t.parts) ...[
          for (var d = -2; d <= 2; d++)
            for (var s = -2; s <= 2; s++) _cellAt(t.far + p.at + front * d.toDouble() + right * s.toDouble()),
        ],
    };
    bool free(int cell, int behind) {
      for (var d = -behind; d <= 1; d++) {
        for (var s = -1; s <= 1; s++) {
          if (cells.contains(cell + d * down + s * (right.dy.round() * kPlanetBoard + right.dx.round()))) return false;
        }
      }
      return !blocked.contains(cell);
    }

    // (Nor a tree in the way of somebody's sun.)
    bool sunny(Offset p) => things.every((t) {
          if (t.seat == null) return true;
          final q = p - t.seat!;
          return (q.dx * right.dx + q.dy * right.dy).abs() > 2 || (q.dx * front.dx + q.dy * front.dy - 1.5).abs() > 2.5;
        });
    bool clear(Offset p, double gap) =>
        sunny(p) &&
        decor.every((d) => (d.at - p).distance > gap) && (p - lantern).distance < kShoreEdge - 1.5;
    // A deck chair and a parasol on the grass by every HUT that has room, for
    // whoever is on holiday, and a camp fire by every LODGE.
    for (final t in things) {
      if (t.pic != 'hut' && t.pic != 'lodge') continue;
      for (final (s, d) in const [(2.2, 0.45), (-2.2, 0.45), (0.95, 1.9), (-0.95, 1.9)]) {
        final at = t.far + right * s + front * d;
        final open = [
          for (final a in const [-0.8, 0.0, 0.8])
            for (final b in const [-0.5, 0.5]) _cellAt(at + right * a + front * b),
        ].every((c) => !cells.contains(c) && things.every((o) => !o.holds(TinyTown.spot(c), front, right)));
        if (!open || (at - lantern).distance > kShoreEdge - 1.5) continue;
        t.seat = at;
        decor.add((pic: t.pic == 'hut' ? 'beach' : 'camp', at: at, size: 1));
        break;
      }
    }
    final sorted = cells.toList()..sort();
    // More trees further out, so the town has a wood round it.
    for (final c in sorted) {
      final p = spot(c) + Offset.fromDirection(rnd.nextDouble() * math.pi * 2, 3.5 + rnd.nextDouble() * 7);
      if (!free(_cellAt(p), 2) || !clear(p, 1.5) || (p - lantern).distance > kShoreEdge - 11) continue;
      decor.add((pic: rnd.nextInt(4) == 0 ? 'cherry' : 'leafy${1 + rnd.nextInt(2)}', at: p, size: 1 + rnd.nextDouble() * 0.45));
    }
    for (final c in sorted) {
      final p = spot(c) + Offset.fromDirection(rnd.nextDouble() * math.pi * 2, 1.8 + math.pow(rnd.nextDouble(), 1.6) * 8);
      final cell = _cellAt(p);
      if (!free(cell, 2) || !clear(p, 1.9)) continue;
      final beach = (p - lantern).distance > kShoreEdge - 11;
      final pic = beach
          ? (rnd.nextInt(3) == 0 ? 'sandshell' : 'palm')
          : const ['cherry', 'leafy1', 'cherry', 'leafy2'][rnd.nextInt(4)];
      decor.add((pic: pic, at: p, size: 0.85 + rnd.nextDouble() * 0.3));
    }
    // A lamp beside the end of a road, here and there.
    for (final (i, way) in ways.indexed) {
      if (i.isOdd) continue;
      final end = spot(way.last);
      final step = way[1] - way[0];
      final side = step.abs() == 1 ? const Offset(0, 1) : const Offset(1, 0);
      for (final s in const [-0.72, 0.72]) {
        // Never in front of a word, where it would hide the letters.
        final to = side * s;
        if (to.dx * front.dx + to.dy * front.dy > 0.1) continue;
        final p = end + side * s;
        if (cells.contains(_cellAt(end + side * s.sign)) || blocked.contains(_cellAt(p)) || !clear(p, 2.5)) continue;
        // Nor before the word behind it, which its post would cross.
        if ([1.0, 2.0].any((d) => cells.contains(_cellAt(p - front * d)))) continue;
        decor.add((pic: 'lamp', at: p, size: 1));
        break;
      }
    }
    if (cells.isEmpty) {
      for (final (pic, d, s) in const [('beach', 5.0, -3.0), ('palm', 6.0, 3.2), ('sandshell', 3.0, 1.5)]) {
        decor.add((pic: pic, at: lantern + out * (kShoreEdge - d) + along * s, size: 1));
      }
    }
    return TinyTown._(things, ways, cells, boats, canoes, anchor, middle, front, right, decor, most);
  }

  static int _cellAt(Offset p) => p.dy.floor() * kPlanetBoard + p.dx.floor();

  /// Each region's cottages.
  static const _cottages = <Band, List<String>>{
    Band.sunnyShore: ['cot_shore1', 'cot_shore2'],
    Band.deep: ['cot_shore1', 'cot_shore2'],
    Band.meadow: ['cot_meadow1', 'cot_meadow2', 'cot_meadow3', 'cot_meadow4'],
    Band.whisperWoods: ['cot_woods1'],
    Band.ribbonRiver: ['cot_river1'],
    Band.ruinHills: ['cot_hills1'],
    Band.echoMountains: ['cot_mountains1'],
    Band.cloudCap: ['cot_clouds1'],
    Band.northPeak: ['cot_clouds1'],
  };

  /// Where a tap opens [v]'s village: its dock and all of its town.
  static Rect? hit(GlobeProjection proj, GlobeVillage v) {
    var rect = proj.villageHit(v.slot);
    if (rect == null) return null;
    final town = of(v), k = town.spread(proj), wide = proj.cellPixels * k * 2.4;
    for (final p in [for (final w in town.ways) ...[spot(w.first), spot(w.last)], for (var i = 0; i < town.things.length; i++) town.standing(i, proj)]) {
      final at = town.place(p, k), foot = boardPoint(proj, at.dy, at.dx, 0);
      if (foot.front) rect = rect!.expandToInclude(Rect.fromCenter(center: foot.p.translate(0, -wide * 0.3), width: wide, height: wide));
    }
    return rect;
  }

  /// Squares no tree of the planet may stand on, however far off you are.
  Iterable<int> get keepClear sync* {
    for (final p in placed) {
      final k = kDecorKinds[p.what]!, r = (k.wide + 1).ceil();
      for (var f = -r; f <= r + 2; f++) {
        for (var s = -r; s <= r; s++) {
          yield _cellAt(p.at + front * f.toDouble() + right * s.toDouble());
        }
      }
    }
    for (final k in {1.0, math.sqrt(_most), _most}) {
      for (final c in cells) {
        final p = place(spot(c), k), r = k.ceil() + 1;
        for (var dr = -r; dr <= r; dr++) {
          for (var dc = -r; dc <= r; dc++) {
            yield (p.dy.floor() + dr) * kPlanetBoard + p.dx.floor() + dc;
          }
        }
      }
    }
  }
}

/// How far from the nearest letter a decoration may stand: it belongs to the
/// village.
const double kDecorReach = 9;

/// One picture of a house, [at] squares from its middle.
typedef TownPart = ({String pic, Offset at, double size});

/// How a villager gets past something that stands on their road: in at one door
/// and out at another, round it, or over it.
enum Passing { doors, around, over }

/// The ground of every building that isn't a plain house: left, right, back and
/// front of where it stands, in squares, for one drawn at size 1.
const kTownGround = <String, ({double left, double right, double back, double front})>{
  'farm': (left: -1.4, right: 1.4, back: -1.5, front: 0.5),
  'dock': (left: -1.2, right: 1.5, back: -1.35, front: 0.42),
  'mill': (left: -1.05, right: 1.6, back: -1.4, front: 0),
  'windmill': (left: -1, right: 1, back: -1.7, front: 0),
  'tower': (left: -0.85, right: 0.85, back: -1.4, front: 0),
  'fort': (left: -1.35, right: 1.35, back: -1.1, front: 0),
  'castle': (left: -1.35, right: 1.35, back: -1.2, front: 0),
  'statue': (left: -0.9, right: 0.9, back: -1, front: 0.1),
  'bridge': (left: -1.28, right: 1.28, back: -0.85, front: 0.85),
  'dam': (left: -1.2, right: 1.2, back: -0.95, front: 0.85),
  'den': (left: -1.15, right: 1.15, back: -1.5, front: 0.1),
  'cave': (left: -1.2, right: 1.2, back: -1.5, front: 0.1),
  'mine': (left: -1.2, right: 1.2, back: -1.5, front: 0.2),
  'igloo': (left: -1.2, right: 1.2, back: -1.5, front: 0.2),
  'tunnel': (left: -1.25, right: 1.25, back: -1.5, front: 0.1),
  'boat': (left: -1.2, right: 1.2, back: -0.9, front: 0.5),
  'canoe': (left: -1.2, right: 1.15, back: -0.6, front: 0.32),
  'swing': (left: -0.95, right: 0.95, back: -0.6, front: 0.35),
  'shrine_sight': (left: -1.1, right: 1.1, back: -1.65, front: 0.54),
  'shrine_wind': (left: -1.1, right: 1.1, back: -1.65, front: 0.54),
  'shrine_songs': (left: -1.1, right: 1.1, back: -1.65, front: 0.54),
  'shrine_plenty': (left: -1.1, right: 1.1, back: -1.65, front: 0.54),
  'bell': (left: -0.9, right: 0.9, back: -0.85, front: 0.15),
  'kite': (left: -1.05, right: 1.05, back: -1, front: 0.25),
  'balloon': (left: -1.05, right: 1.05, back: -0.95, front: 0.3),
};

/// How many squares of ground behind its foot a building of size 1 hides, and
/// how many to each side of it, for those that aren't about as big as a house
/// (3.0 and 1.1).
const kTownTall = <String, double>{
  'well': 2.2, 'boat': 2.7, 'canoe': 1.3, 'dam': 1.5, 'den': 2.2, 'igloo': 2.2, 'cave': 2.5, 'swing': 3.0,
  'tower': 4.2, 'windmill': 4.0, 'balloon': 3.8, 'kite': 2.2, 'statue': 3.0, 'bridge': 1.5, 'mill': 3.3,
  'shell': 1.5, 'garden': 1.3, 'hut': 2.7, 'dock': 2.6, //
};
const kTownHalf = <String, double>{
  'well': 0.62, 'boat': 1.2, 'canoe': 1.15, 'swing': 0.95, 'tower': 0.8, 'statue': 0.7, 'bell': 0.8, 'kite': 0.8, //
};

/// A house or building of a [TinyTown]. Offsets are (col, row) on the board.
class TinyThing {
  TinyThing._(this.pic, this.far, this.door, this.size, this.cells, this.run, this.block, this.parts);

  /// Just the building itself, for its picture on a card.
  TinyThing.alone(this.pic)
      : far = Offset.zero,
        door = Offset.zero,
        size = 1,
        cells = const [],
        run = null,
        block = null,
        parts = [(pic: pic, at: Offset.zero, size: 1)];

  /// Its picture (life_sheet.dart).
  final String pic;

  /// Where it stands, and the spot on the road before its door.
  final Offset far, door;
  final double size;

  /// Its own letters.
  final List<int> cells;

  bool get isShrine => pic.startsWith('shrine_');

  /// Its place in the village's building words, or the villager home it is.
  final int? run;
  final BlockHome? block;

  /// What it is drawn with, from the back to the front.
  final List<TownPart> parts;

  /// The deck chair beside a hut, or the fire beside a lodge.
  Offset? seat;

  Passing get passing => switch (pic) {
        'bridge' => Passing.over,
        'garden' || 'shell' || 'well' => Passing.around,
        // Walls with room for a door at the side.
        'fort' || 'castle' => Passing.doors,
        _ => kTownGround.containsKey(pic) ? Passing.around : Passing.doors,
      };

  /// The ground it takes up: left, right, back and front of [far], in squares
  /// (to the right and down, as you look at it).
  late final ({double left, double right, double back, double front}) ground = switch (pic) {
    'garden' => (left: -1.35 * size, right: 1.35 * size, back: -1.05 * size, front: 1.02 * size),
    'shell' || 'well' => (left: -0.6, right: 0.6, back: -0.8, front: 0.15),
    _ => switch (kTownGround[pic]) {
        final g? => (left: g.left * size, right: g.right * size, back: g.back * size, front: g.front * size),
        null => _walls(),
      },
  };

  ({double left, double right, double back, double front}) _walls() {
    var l = 0.0, r = 0.0, b = 0.0;
    for (final p in parts) {
      // Parts are placed with board offsets, so measure them by how far off
      // the middle they are: wings to the sides, more house to the back.
      final wide = 0.95 * p.size, off = p.at.distance;
      final side = parts.length > 1 && p.size < size ? off : 0.0;
      r = math.max(r, side + wide);
      l = math.min(l, -side - wide);
      b = math.min(b, -(side == 0 ? off : 0.0) - 1.3 * p.size);
    }
    return (left: l, right: r, back: b, front: 0);
  }

  /// Whether board spot [p] is under it, seen with [front] down and [right]
  /// to the right.
  bool holds(Offset p, Offset front, Offset right) {
    final q = p - far, s = q.dx * right.dx + q.dy * right.dy, d = q.dx * front.dx + q.dy * front.dy;
    return s > ground.left && s < ground.right && d > ground.back && d < ground.front;
  }
}
