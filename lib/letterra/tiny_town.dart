import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'globe_art.dart';
import 'globe_painter.dart';
import 'planet.dart';
import 'port.dart';

/// A village seen from afar: its words are the streets, exactly where they
/// are on the board, with its buildings and cottages round them and a road down
/// to the dock. Coming closer, the town draws in round its own letters, which
/// then take over.
class TinyTown {
  TinyTown._(this.streets, this._road, this._roadTo, this.things, this.paths, this.piers, this.boats, this.quay);

  /// Each word, from the middle of its first square to its last (row, col).
  final List<(Offset, Offset)> streets;

  /// From the pier to the door of [_roadTo], seen from the farthest away.
  final List<Offset> _road;
  final TinyThing _roadTo;

  List<Offset> road(double down) =>
      [for (final (i, p) in _road.indexed) p + (_roadTo.at(down) - _roadTo.far) * (i / (_road.length - 1))];
  final List<TinyThing> things;

  /// Which houses a path joins, so every door can be walked to.
  final List<(TinyThing, TinyThing)> paths;

  /// DOCK and BOAT words belong on the water, beside the village's own pier:
  /// how many of each.
  final int piers, boats;

  /// The way out to sea from here (a longitude).
  final double quay;

  static final _made = Expando<TinyTown>();

  static TinyTown of(GlobeVillage v) => _made[v] ??= _make(v);

  // Squares a thing keeps to itself from the farthest away: wide, and deep.
  static const double _wide = 18, _deep = 19;

  /// More houses than this and the streets between them can't be seen.
  static const int _most = 8;

  static bool _afloat(GlobeSprite s) => s == GlobeSprite.dock || s == GlobeSprite.boat || s == GlobeSprite.canoe;

  /// How big each thing is next to a cottage.
  static double sizeOf(GlobeSprite s) => switch (s) {
        GlobeSprite.well || GlobeSprite.statue || GlobeSprite.shell => 0.62,
        GlobeSprite.hut || GlobeSprite.swing || GlobeSprite.den || GlobeSprite.igloo => 0.8,
        GlobeSprite.cabin || GlobeSprite.garden || GlobeSprite.field || GlobeSprite.dam => 0.9,
        GlobeSprite.farm || GlobeSprite.tower || GlobeSprite.mill => 1.12,
        GlobeSprite.castle || GlobeSprite.fort => 1.25,
        _ => 1,
      };

  static TinyTown _make(GlobeVillage v) {
    final turn = harborTurn(v.slot).isOdd;
    final lon = v.letters.isEmpty ? slotAngle(v.slot) : portAngle(v.slot, v.letters.keys);
    Offset at(double d, [double side = 0]) => Offset(
        kLanternCol + 0.5 + d * math.sin(lon) + side * math.cos(lon), kLanternRow + 0.5 + d * math.cos(lon) - side * math.sin(lon));
    Offset mid(Iterable<int> cells) {
      var r = 0.0, c = 0.0;
      for (final i in cells) {
        r += i ~/ kPlanetBoard + 0.5;
        c += i % kPlanetBoard + 0.5;
      }
      return Offset(c / cells.length, r / cells.length);
    }

    final streets = <(Offset, Offset)>[];
    final words = <List<int>>[];
    for (final step in const [1, kPlanetBoard]) {
      for (final cell in v.letters.keys) {
        if (v.letters.containsKey(cell - step)) continue;
        final run = [for (var i = cell; v.letters.containsKey(i); i += step) i];
        if (run.length < 2) continue;
        words.add(run);
        streets.add((mid([run.first]), mid([run.last])));
      }
    }

    final things = <TinyThing>[];
    var piers = 0, boats = 0;
    void add(GlobeSprite s, Offset home, [double size = 1]) {
      if (s == GlobeSprite.dock) {
        piers++;
      } else if (s == GlobeSprite.boat || s == GlobeSprite.canoe) {
        boats++;
      } else if (things.length < _most) {
        things.add(TinyThing._(s, home, size * sizeOf(s)));
      }
    }
    final used = <int>{};
    final homes = blockHomesOf(v).take(3).toList();
    for (final run in v.buildingRuns) {
      used.addAll(run.cells);
      // Room for a home or two, however many buildings there are.
      final pic = GlobePainter.spriteForWord(run.word);
      if (things.length >= _most - math.min(homes.length, 2) && !_afloat(pic)) continue;
      add(pic, mid(run.cells));
    }
    if (v.buildingRuns.isEmpty) {
      // Only their names are known (an older phone in the family).
      for (final (i, w) in v.buildings.take(6).indexed) {
        add(GlobePainter.spriteForWord(w), at(kShoreEdge - 18.0 - (i ~/ 3) * _deep, (i % 3 - 1) * _wide));
      }
    }
    for (final h in homes) {
      add(cottageFor(h.band), mid(h.cells), h.cells.length > 8 ? 1.15 : 1);
      used.addAll(h.cells);
    }
    // The rest of the words get a cottage here and there, so a longer village
    // looks like a bigger town.
    words.sort((a, b) => b.length != a.length ? b.length.compareTo(a.length) : a.first.compareTo(b.first));
    final want = (v.letters.length / 11).ceil().clamp(0, 9);
    var extra = 0;
    for (final run in words) {
      if (extra >= want || things.length >= _most) break;
      if (run.any(used.contains)) continue;
      final m = mid(run);
      if (things.any((t) => (t.home - m).distance < 7)) continue;
      extra++;
      add(extra % 4 == 0 ? GlobeSprite.field : cottageFor(bandAt(m.dy.floor(), m.dx.floor())), m);
    }
    if (things.isEmpty) add(cottageFor(Band.sunnyShore), v.letters.isEmpty ? at(kShoreEdge - 16.0) : mid(v.letters.keys));

    // Make room: from far off the houses are much bigger than their words.
    // ([turn]: on the far harbors across is up and down the board.)
    final w = turn ? _deep : _wide, d = turn ? _wide : _deep;
    for (var round = 0; round < 60; round++) {
      var moved = false;
      for (var i = 0; i < things.length; i++) {
        for (var j = i + 1; j < things.length; j++) {
          final a = things[i], b = things[j];
          var gap = Offset((b.far.dx - a.far.dx) / w, (b.far.dy - a.far.dy) / d);
          if (gap.distance >= 1) continue;
          if (gap.distance < 0.01) gap = Offset.fromDirection(j * 2.4, 0.01);
          final push = gap / gap.distance * (1 - gap.distance) / 2;
          a.far -= Offset(push.dx * w, push.dy * d);
          b.far += Offset(push.dx * w, push.dy * d);
          moved = true;
        }
      }
      // Never out on the beach.
      for (final t in things) {
        const c = Offset(kLanternCol + 0.5, kLanternRow + 0.5);
        final out = t.far - c;
        if (out.distance > kShoreEdge - 11) t.far = c + out / out.distance * (kShoreEdge - 11.0);
      }
      if (!moved) break;
    }

    // A path to every door: each house to the nearest one already joined.
    final paths = <(TinyThing, TinyThing)>[];
    final joined = [things.first], left = things.skip(1).toList();
    while (left.isNotEmpty) {
      (TinyThing, TinyThing)? best;
      for (final a in joined) {
        for (final b in left) {
          if (best == null || (a.far - b.far).distance < (best.$1.far - best.$2.far).distance) best = (a, b);
        }
      }
      paths.add(best!);
      joined.add(best.$2);
      left.remove(best.$2);
    }

    // The road leaves from the word (or house) nearest the pier.
    final pier = at(kShoreEdge + 1.0);
    final roadTo = things.reduce((a, b) => (a.far - pier).distance <= (b.far - pier).distance ? a : b);
    final from = roadTo.far;
    final bend = (from - pier).distance * 0.14;
    final road = [
      for (var i = 0; i <= 8; i++)
        Offset.lerp(pier, from, i / 8)! + (at(1, math.sin(i / 8 * math.pi * 2) * bend) - at(1)),
    ];
    return TinyTown._(streets, road, roadTo, things, paths, piers, boats, lon);
  }

  static GlobeSprite cottageFor(Band band) => switch (band) {
        Band.sunnyShore || Band.deep => GlobeSprite.cotShore,
        Band.meadow => GlobeSprite.cotMeadow,
        Band.whisperWoods => GlobeSprite.cotWoods,
        Band.ribbonRiver => GlobeSprite.cotRiver,
        Band.ruinHills => GlobeSprite.cotHills,
        Band.echoMountains => GlobeSprite.cotMountains,
        Band.cloudCap || Band.northPeak => GlobeSprite.cotClouds,
      };

  /// How far a town has drawn in round its letters: 0 seen from space, 1 when
  /// they take over.
  static double down(GlobeProjection proj) => ((proj.cellPixels - 1.6) / 4.4).clamp(0.0, 1.0).toDouble();

  /// Where a tap opens [v]'s village: its dock and every house of its town.
  static Rect? hit(GlobeProjection proj, GlobeVillage v) {
    var rect = proj.villageHit(v.slot);
    if (rect == null) return null;
    final near = down(proj);
    for (final t in of(v).things) {
      final at = t.at(near), foot = boardPoint(proj, at.dy, at.dx, 0);
      final wide = proj.cellPixels * 11 * scale(near) * t.size;
      if (foot.front) rect = rect!.expandToInclude(Rect.fromCenter(center: foot.p.translate(0, -wide * 0.4), width: wide, height: wide));
    }
    return rect;
  }

  static double scale(double down) => TinyThing.scale(down);

  /// Squares no tree may stand on: round the houses, in front of them (a tree
  /// there would hide the house) and along the road.
  Iterable<int> get keepClear sync* {
    final sea = Offset(math.sin(quay), math.cos(quay));
    for (final (p, r) in [
      for (final t in things) ...[(t.far, 9), (t.far + sea * 10, 9)],
      for (final (a, b) in paths) ((a.far + b.far) / 2, 7),
      for (final q in _road) (q, 6),
    ]) {
      for (var dr = -r; dr <= r; dr++) {
        for (var dc = -r; dc <= r; dc++) {
          if (dr * dr + dc * dc <= r * r) yield (p.dy.floor() + dr) * kPlanetBoard + p.dx.floor() + dc;
        }
      }
    }
  }
}

/// A house of a [TinyTown]. Offsets are (col, row) on the board.
class TinyThing {
  TinyThing._(this.sprite, this.home, this.size) : far = home;
  final GlobeSprite sprite;

  /// The middle of its own letters.
  final Offset home;
  final double size;

  /// Where it stands seen from the farthest away, with room round it.
  Offset far;

  /// Where it stands after coming [down] (0-1). Houses and the gaps between
  /// them shrink by the same amount ([scale]), so they never pile up.
  Offset at(double down) => Offset.lerp(home, far, scale(down))!;
  static double scale(double down) => 1 - 0.45 * down;
}
