import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'globe_painter.dart';
import 'planet.dart';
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

/// The yards of [town], drawn [k] times their size; [cell] is how big a square
/// is there on the screen. They lie flat, so houses and people stand on them.
void paintYards(Canvas canvas, GlobeProjection proj, TinyTown town, double k, double cell, Rect view) {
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
      if (!pts.contains(null)) canvas.drawPath(Path()..addPolygon(pts.cast<Offset>(), true), Paint()..color = color);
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
    void dots(double wide, Color color) => canvas.drawPoints(
        ui.PointMode.points,
        flowers,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = one * wide
          ..color = color.withOpacity(seen));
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
