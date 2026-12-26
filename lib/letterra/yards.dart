import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'globe_painter.dart';
import 'planet.dart';
import 'soft_mesh.dart';
import 'tiny_town.dart';

// The yards round the villagers' houses (Ryan, 2026-12-25): the letters a house
// stands on turn into its own garden. Kept plain on purpose: a lawn with a neat
// edge, exactly as big as its letters so no road is ever covered, and a row of
// flowers on each side of the front path. (Fences were tried and got chopped up
// by the roads.)

typedef _Yard = ({Color edge, Color lawn, Color flower});

_Yard _yardFor(Band band) => switch (band) {
      Band.sunnyShore || Band.deep => const (edge: Color(0xFF7DAE4C), lawn: Color(0xFF9CCB62), flower: Color(0xFFFF8A70)),
      Band.meadow => const (edge: Color(0xFF5F9E37), lawn: Color(0xFF8AC24A), flower: Color(0xFFFF6F9C)),
      Band.whisperWoods => const (edge: Color(0xFF3F7A35), lawn: Color(0xFF6DB04E), flower: Color(0xFFF2584F)),
      Band.ribbonRiver => const (edge: Color(0xFF4F9D7C), lawn: Color(0xFF86D09A), flower: Color(0xFF4FA5EA)),
      Band.ruinHills => const (edge: Color(0xFF8C9440), lawn: Color(0xFFBBCB66), flower: Color(0xFFA97BE0)),
      Band.echoMountains => const (edge: Color(0xFFA6B2D2), lawn: Color(0xFFF0F4FD), flower: Color(0xFFE5534C)),
      _ => const (edge: Color(0xFFAFC4E8), lawn: Color(0xFFF8FBFF), flower: Color(0xFFFFC93C)),
    };

// The ground a building has worn round its foot.
Color _wornFor(Band band) => switch (band) {
      Band.sunnyShore || Band.deep => const Color(0xB8CFA05C),
      Band.meadow => const Color(0xA68A7A3A),
      Band.whisperWoods => const Color(0xA65F5A2E),
      Band.ribbonRiver => const Color(0xA6717A45),
      Band.ruinHills => const Color(0xA68F7A48),
      Band.echoMountains => const Color(0x8C7C86A6),
      _ => const Color(0x809DB2DA),
    };

/// Under every building a patch of trodden ground that fades into the rest, so
/// it stands in the ground and not on top of it. As [paintYards].
void paintWorn(SoftMesh flat, GlobeProjection proj, TinyTown town, double k, Rect view) {
  for (final t in town.things) {
    // (A house has its yard; a bridge and a dam have their water.)
    if (t.block != null || t.pic == 'bridge' || t.pic == 'dam') continue;
    final g = t.ground, w = (g.right - g.left) / 2 + 0.95, d = (g.front - g.back) / 2 + 0.75;
    final mid = t.far + town.right * ((g.left + g.right) / 2) + town.front * ((g.front + g.back) / 2);
    Offset? on(Offset at) {
      final p = town.place(at, k), s = boardPoint(proj, p.dy, p.dx, 0);
      return s.front ? s.p : null;
    }

    final here = on(mid);
    if (here == null || !view.contains(here)) continue;
    final ring = [
      for (var i = 0; i < 22; i++)
        // Never quite round.
        on(mid + (town.right * (w * math.cos(i * math.pi / 11)) + town.front * (d * math.sin(i * math.pi / 11))) * (1 + 0.07 * math.sin(i * 1.7))),
    ];
    if (ring.contains(null)) continue;
    flat.faded(here, ring.cast<Offset>(), _wornFor(bandAt(t.far.dy.floor(), t.far.dx.floor())));
  }
}

/// The yards of [town], drawn [k] times their size; [cell] is how big a square
/// is there on the screen. They lie flat, so houses and people stand on them.
void paintYards(SoftMesh flat, GlobeProjection proj, TinyTown town, double k, double cell, Rect view) {
  final sideways = town.right.dy.abs() > 0.5;
  for (final t in town.things) {
    final b = t.block;
    if (b == null) continue;
    final w = (sideways ? b.rows : b.cols) / 2 - 0.02, d = (sideways ? b.cols : b.rows) / 2 - 0.02;
    final mid = Offset(b.col + b.cols / 2, b.row + b.rows / 2);
    // [x] to the right and [y] toward you from the yard's middle.
    Offset? on(double x, double y) {
      final p = town.place(mid + town.right * x + town.front * y, k), at = boardPoint(proj, p.dy, p.dx, 0);
      return at.front ? at.p : null;
    }

    final here = on(0, 0);
    if (here == null || !view.contains(here)) continue;
    final yard = _yardFor(b.band);
    void lawn(double less, Color color) {
      final pts = [for (final (x, y) in _round(w - less, d - less, 0.28 - less)) on(x, y)];
      if (!pts.contains(null)) flat.shape(pts.cast<Offset>(), color);
    }

    lawn(0, yard.edge);
    lawn(0.07, yard.lawn);
    final seen = ((cell - 12) / 6).clamp(0.0, 1.0).toDouble();
    if (seen <= 0) continue;
    // A straight row of flowers along the front, the same on both sides.
    final one = cell * squareLookAt(proj, town.place(mid, k)) / groundScale(mid);
    final flowers = <Offset>[];
    for (var x = 0.55; x <= w - 0.2; x += 0.25) {
      for (final side in [-x, x]) {
        final p = on(side, d - 0.24);
        if (p != null) flowers.add(p);
      }
    }
    void dots(double wide, Color color) {
      for (final p in flowers) {
        flat.disc(p, one * wide / 2, color.withOpacity(seen));
      }
    }

    dots(0.15, yard.edge);
    dots(0.11, yard.flower);
    dots(0.04, const Color(0xFFFFF6D8));
  }
}

// Points round a [w] by [d] (half sizes) box with rounded corners.
List<(double, double)> _round(double w, double d, double r) => [
      for (final (x, y, from) in [
        (w - r, r - d, -math.pi / 2),
        (w - r, d - r, 0.0),
        (r - w, d - r, math.pi / 2),
        (r - w, r - d, math.pi),
      ])
        for (var i = 0; i <= 5; i++) (x + math.cos(from + i * math.pi / 10) * r, y + math.sin(from + i * math.pi / 10) * r),
    ];
