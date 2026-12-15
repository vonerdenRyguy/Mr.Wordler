import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../village/block_homes.dart';
import '../village/village_layout.dart' show VillagerSprite, paintVillagerFigure;
import '../villagers/walkers.dart';
import 'globe_painter.dart';
import 'home_house.dart';
import 'planet.dart' show harborTurn, kPlanetBoard, kShoreCellRad, kZoomGrow;

// The streets of a village on the planet (spec-22 C): what a tap finds, and
// the villagers walking on the blocks.

/// Zoom from which Build shows and the village is no longer one tap area.
const double kBuildZoom = 3 * kZoomGrow;

/// Zoom from which the streets answer taps and villagers walk.
const double kStreetZoom = 7 * kZoomGrow;

/// How near a tap has to be.
const double kTapReach = 28;

sealed class StreetHit {
  const StreetHit();
}

class StreetVillager extends StreetHit {
  const StreetVillager(this.id);
  final String id;
}

/// A building (its picture, or any letter of its word), by its place in
/// [GlobeVillage.buildingRuns].
class StreetBuilding extends StreetHit {
  const StreetBuilding(this.run);
  final int run;
}

/// A villager home: the house, and the letters in its walls.
class StreetHome extends StreetHit {
  const StreetHome(this.home);
  final BlockHome home;
}

class StreetLetter extends StreetHit {
  const StreetLetter(this.cell);
  final int cell;
}

/// What a tap at [p] means: a villager, else a villager home, else the letter right under the
/// finger, else the nearest thing within [kTapReach], buildings before letters.
StreetHit? streetHit(
  Offset p,
  GlobeProjection proj,
  GlobeVillage village, {
  Map<String, ({double r, double c})> villagers = const {},
}) {
  String? who;
  var whoD = kTapReach;
  villagers.forEach((id, at) {
    final spot = villagerSpot(proj, village, at);
    if (spot == null) return;
    // Half way up the figure.
    final d = (spot.at.translate(0, -spot.cell * 0.5) - p).distance;
    if (d <= whoD) {
      whoD = d;
      who = id;
    }
  });
  if (who != null) return StreetVillager(who!);

  // A home or a building is one thing, letters, roof and all; what is nearest
  // to you is drawn last, so that is what you touched.
  StreetHit? house;
  var houseZ = double.infinity;
  final housed = <int>{};
  void offer(TownThing? thing, StreetHit hit, List<int> cells) {
    if (thing == null) return;
    housed.addAll(cells);
    // (On one row a home is drawn over a building.)
    final z = thing.z - (thing is HomeHouse ? kShoreCellRad * 0.2 : 0);
    if (z >= houseZ || !thing.outline.contains(p)) return;
    houseZ = z;
    house = hit;
  }

  for (final h in blockHomesOf(village)) {
    offer(HomeHouse.of(proj, village, h), StreetHome(h), h.cells);
  }
  for (final (i, run) in village.buildingRuns.indexed) {
    offer(WordHouse.of(proj, village, run), StreetBuilding(i), run.cells);
  }

  // The nearest block whose top is under the finger is drawn last.
  int? under;
  var underY = double.negativeInfinity;
  int? near;
  var nearD = kTapReach;
  for (final cell in village.letters.keys) {
    if (housed.contains(cell)) continue;
    final top = blockTop(proj, cell);
    if (top == null) continue;
    final mid = (top[0] + top[1] + top[2] + top[3]) / 4;
    final d = (mid - p).distance;
    if (d < nearD) {
      nearD = d;
      near = cell;
    }
    if (d < 200 && mid.dy > underY && (Path()..addPolygon(top, true)).contains(p)) {
      underY = mid.dy;
      under = cell;
    }
  }
  if (under != null) {
    final z = boardPoint(proj, under ~/ kPlanetBoard + 0.5, under % kPlanetBoard + 0.5, 0).z;
    if (z < houseZ) return _letter(village, under);
  }
  if (house != null) return house;
  return near == null ? null : _letter(village, near);
}

/// Where a villager at [pos] stands on the screen. Their own block's top, but
/// before a home (whose front letters are its eaves) they step down onto the
/// grass, past the door.
VillagerSpot? villagerSpot(GlobeProjection proj, GlobeVillage? v, ({double r, double c}) pos) {
  var out = 0.0, high = 0.34;
  if (v != null) {
    final turn = harborTurn(v.slot);
    final r0 = pos.r.floor(), c0 = pos.c.floor();
    final fr = pos.r - r0, fc = pos.c - c0;
    double before(int r, int c) {
      final cell = r * kPlanetBoard + c;
      return blockHomesOf(v).any((h) => h.contains(cell)) || v.buildingRuns.any((r) => r.cells.contains(cell)) ? 1 : 0;
    }

    out = before(r0, c0) * (1 - fr) * (1 - fc) +
        (fr > 0 ? before(r0 + 1, c0) * fr : 0) +
        (fc > 0 ? before(r0, c0 + 1) * fc : 0);
    final (dr, dc) = switch (turn % 4) { 0 => (1, 0), 1 => (0, 1), 2 => (-1, 0), _ => (0, -1) };
    final ahead = (pos.r + dr).round() * kPlanetBoard + (pos.c + dc).round();
    // Over the letter before the house, if a word carries on there.
    if (!v.letters.containsKey(ahead)) high *= 1 - out;
    pos = (r: pos.r + dr * out * 1.05, c: pos.c + dc * out * 1.05);
  }
  final at = boardPoint(proj, pos.r + 0.5, pos.c + 0.5, high);
  final size = blockSpot(proj, pos.r, pos.c);
  if (!at.front || size == null) return null;
  return VillagerSpot(at.p, size.cell, at.z);
}

class VillagerSpot {
  const VillagerSpot(this.at, this.cell, this.z);
  final Offset at;
  final double cell;
  final double z;

  /// Whether [house] stands between you and them.
  bool behind(TownThing house) =>
      z > house.z && house.outline.getBounds().overlaps(Rect.fromCircle(center: at, radius: cell));
}

StreetHit _letter(GlobeVillage v, int cell) {
  if (!v.loose.contains(cell)) {
    final run = v.buildingRuns.indexWhere((r) => r.cells.contains(cell));
    if (run >= 0) return StreetBuilding(run);
  }
  return StreetLetter(cell);
}

/// The villagers who moved in, on top of the blocks. They stroll while this
/// is on screen, and stand still with Reduce motion.
class StreetVillagers extends StatefulWidget {
  const StreetVillagers({super.key, required this.proj, required this.walkers, required this.sprites, this.village});

  final GlobeProjection proj;
  final VillagerWalkers walkers;
  final List<VillagerSprite> sprites;

  /// Whose homes they live in: smoke rises while someone is in, and they pass
  /// a house on the grass before its door.
  final GlobeVillage? village;

  @override
  State<StreetVillagers> createState() => _StreetVillagersState();
}

class _StreetVillagersState extends State<StreetVillagers> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _last;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = _last == null ? 0.0 : (now - _last!).inMicroseconds / 1e6;
      _last = now;
      widget.walkers.tick(dt.clamp(0.0, 0.1));
    });
  }

  void _updateTicker() {
    final run = !widget.walkers.isEmpty && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (run == _ticker.isActive) return;
    _last = null;
    run ? _ticker.start() : _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateTicker();
  }

  @override
  void didUpdateWidget(StreetVillagers old) {
    super.didUpdateWidget(old);
    _updateTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _VillagersPainter(widget.proj, widget.walkers, widget.sprites, widget.village),
          ),
        ),
      );
}

class _VillagersPainter extends CustomPainter {
  _VillagersPainter(this.proj, this.walkers, this.sprites, this.village) : super(repaint: walkers);

  final GlobeProjection proj;
  final VillagerWalkers walkers;
  final List<VillagerSprite> sprites;
  final GlobeVillage? village;

  // Round puffs rising from the chimney, smaller and clearer as they go.
  void _smoke(Canvas canvas, Offset at, double cell) {
    final now = DateTime.now().millisecondsSinceEpoch / 1000;
    for (var i = 0; i < 4; i++) {
      final t = (now / 2.6 + i / 4) % 1.0;
      canvas.drawCircle(
        at.translate(math.sin(t * 5 + i) * cell * 0.10 + t * cell * 0.22, -t * cell * 1.1),
        cell * (0.08 + 0.13 * t),
        Paint()..color = Colors.white.withOpacity(0.85 * (1 - t) * (t < 0.12 ? t / 0.12 : 1)),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = village;
    final turn = v == null ? 0 : harborTurn(v.slot);
    final homes = [
      if (v != null)
        for (final h in blockHomesOf(v))
          if (HomeHouse.of(proj, v, h) case final house?) house,
    ];
    final buildings = [
      if (v != null)
        for (final run in v.buildingRuns)
          if (WordHouse.of(proj, v, run) case final house?) house,
    ];
    for (final house in homes) {
      final door = house.home.door(turn);
      if (sprites.any((s) => walkers.isInside(s.id) && walkers.cellOf(s.id) == door)) {
        _smoke(canvas, house.chimney, house.cell);
      }
    }
    final seen = [
      for (final s in sprites)
        if (!walkers.isInside(s.id))
          if (villagerSpot(proj, v, walkers.positionOf(s.id)) case final at?) (s, at),
    ]..sort((a, b) => a.$2.at.dy.compareTo(b.$2.at.dy));
    for (final (s, at) in seen) {
      canvas.save();
      for (final house in [...homes, ...buildings]) {
        if (at.behind(house)) canvas.clipPath(house.notHere);
      }
      canvas.translate(at.at.dx, at.at.dy);
      canvas.scale(at.cell / 40);
      final phase = walkers.walkPhaseOf(s.id);
      // A gentle bob while standing, so nobody looks frozen.
      final idle = phase == 0
          ? (math.sin(DateTime.now().millisecondsSinceEpoch / 450 + s.id.hashCode % 7) * 0.5 + 0.5) * 1.2
          : 0.0;
      paintVillagerFigure(canvas, Offset.zero, s.id, s.name,
          best: s.best, walk: phase, facing: walkers.facingOf(s.id), bob: idle, harbor: s.harbor);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_VillagersPainter old) =>
      old.proj != proj || old.sprites != sprites || old.walkers != walkers || old.village != village;
}
