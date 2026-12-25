import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'globe_painter.dart';
import 'planet.dart';
import 'tiny_town.dart';

// The yards round the villagers' houses (Ryan, 2026-12-25: letters by the
// houses are too much, "think of something cool around the houses"). The
// letters a house stands on turn into its own fenced garden, with a gap in the
// fence wherever a road comes in. Every region has its own kind.

enum _Fence { rope, picket, rails, reeds, wall }

typedef _Yard = ({
  Color edge,
  Color lawn,
  Color stripe,
  _Fence fence,
  Color dark,
  Color light,
  Color bush,
  List<Color> blossoms,
});

_Yard _yardFor(Band band) => switch (band) {
      Band.sunnyShore || Band.deep => const (
          edge: Color(0xFFCDB27A), lawn: Color(0xFFF1DFB2), stripe: Color(0xFFE8D29D), //
          fence: _Fence.rope, dark: Color(0xFF8A6238), light: Color(0xFFF7EBD0),
          bush: Color(0xFF9DB868), blossoms: [Color(0xFFFF9478), Color(0xFFFFFFFF), Color(0xFFFFC7B2)],
        ),
      Band.meadow => const (
          edge: Color(0xFF6DAA3A), lawn: Color(0xFF92D452), stripe: Color(0xFFA3DF62), //
          fence: _Fence.picket, dark: Color(0xFFB9AD98), light: Color(0xFFFFFFFF),
          bush: Color(0xFF4E9A3B), blossoms: [Color(0xFFFF6F9C), Color(0xFFFFFFFF), Color(0xFFFFCB3D)],
        ),
      Band.whisperWoods => const (
          edge: Color(0xFF2F6B31), lawn: Color(0xFF62A647), stripe: Color(0xFF70B452), //
          fence: _Fence.rails, dark: Color(0xFF5A3B1F), light: Color(0xFFB07F4B),
          bush: Color(0xFF2F7A3A), blossoms: [Color(0xFFE5453F), Color(0xFFFFF1DC), Color(0xFFE5453F)],
        ),
      Band.ribbonRiver => const (
          edge: Color(0xFF4F9D7C), lawn: Color(0xFF84CF97), stripe: Color(0xFF95DAA6), //
          fence: _Fence.reeds, dark: Color(0xFF8D7B33), light: Color(0xFFDCC868),
          bush: Color(0xFF3E9268), blossoms: [Color(0xFF4FA5EA), Color(0xFFFFFFFF), Color(0xFF9BD0FF)],
        ),
      Band.ruinHills => const (
          edge: Color(0xFF8F9238), lawn: Color(0xFFBECB62), stripe: Color(0xFFCAD670), //
          fence: _Fence.wall, dark: Color(0xFF8E7A58), light: Color(0xFFDCCBA4),
          bush: Color(0xFF7C9440), blossoms: [Color(0xFFA97BE0), Color(0xFFC9A5F2), Color(0xFFF4CB4B)],
        ),
      Band.echoMountains => const (
          edge: Color(0xFFA9B3CF), lawn: Color(0xFFEDF1FB), stripe: Color(0xFFDFE6F6), //
          fence: _Fence.rails, dark: Color(0xFF4A3B3A), light: Color(0xFFF7FAFF),
          bush: Color(0xFF35705C), blossoms: [Color(0xFFE5453F), Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
        ),
      _ => const (
          edge: Color(0xFFB9CBEB), lawn: Color(0xFFFBFDFF), stripe: Color(0xFFEAF1FC), //
          fence: _Fence.picket, dark: Color(0xFFC98F1E), light: Color(0xFFFFD75E),
          bush: Color(0xFFD5E3F8), blossoms: [Color(0xFFFF9EC2), Color(0xFFFFD75E), Color(0xFF9BD0FF)],
        ),
    };

/// How far a yard reaches past its house's block of letters, in squares.
const double _past = 0.42;

/// Half the gap in a fence at the front gate, in squares.
const double _gate = 0.4;

/// The yards of [town], drawn [k] times their size; [cell] is how big a square
/// is there on the screen. [under] is what lies flat (below the road's stones),
/// the rest stands on it.
void paintYards(Canvas canvas, GlobeProjection proj, TinyTown town, double k, double cell, Rect view,
    {required bool under}) {
  final standing = ((cell - 10) / 6).clamp(0.0, 1.0).toDouble();
  if (!under && standing <= 0) return;
  for (final t in town.things) {
    final b = t.block;
    if (b == null) continue;
    final sideways = town.right.dy.abs() > 0.5;
    final w = (sideways ? b.rows : b.cols) / 2 + _past, d = (sideways ? b.cols : b.rows) / 2 + _past;
    final mid = Offset(b.col + b.cols / 2, b.row + b.rows / 2);
    final one = cell * squareAt(proj, town.place(mid, k));
    // [x] to the right and [y] toward you from the yard's middle, [up] off it:
    // straight up the screen, as the houses stand.
    Offset board(double x, double y) => mid + town.right * x + town.front * y;
    Offset? on(double x, double y, [double up = 0]) {
      final p = town.place(board(x, y), k), at = boardPoint(proj, p.dy, p.dx, 0);
      return at.front ? at.p.translate(0, -up * one) : null;
    }

    final here = on(0, 0);
    if (here == null || !view.contains(here)) continue;
    final yard = _yardFor(b.band);

    if (under) {
      Path? lawn(double more) {
        final pts = [for (final (x, y) in _round(w + more, d + more, 0.4)) on(x, y)];
        return pts.contains(null) ? null : (Path()..addPolygon(pts.cast<Offset>(), true));
      }

      final rim = lawn(0.09), top = lawn(0);
      if (rim == null || top == null) continue;
      canvas
        ..drawPath(rim, Paint()..color = yard.edge)
        ..drawPath(top, Paint()..color = yard.lawn);
      if (one < 9) continue;
      // Mown (or raked) in stripes.
      canvas
        ..save()
        ..clipPath(top);
      for (var x = -w; x < w; x += 0.7) {
        final strip = [on(x, -d), on(x + 0.35, -d), on(x + 0.35, d), on(x, d)];
        if (!strip.contains(null)) canvas.drawPath(Path()..addPolygon(strip.cast<Offset>(), true), Paint()..color = yard.stripe);
      }
      canvas.restore();
      continue;
    }

    // Round the fence, leaving out the gate and every road in.
    final step = switch (yard.fence) { _Fence.picket || _Fence.reeds => 0.2, _Fence.wall => 0.3, _ => 0.52 };
    final posts = <(double, double)?>[];
    final edge = <(double, double)>[];
    void side(double x0, double y0, double x1, double y1) {
      // (Along the sides the posts stand one behind another: fewer of them.)
      final long = (x1 - x0).abs() + (y1 - y0).abs();
      final n = (long / (x0 == x1 ? math.max(step, 0.36) : step)).round();
      for (var i = 0; i < n; i++) {
        edge.add((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n));
      }
    }

    side(-w, -d, w, -d);
    side(w, -d, w, d);
    side(w, d, -w, d);
    side(-w, d, -w, -d);
    bool open(double x, double y) {
      if (y > d - 0.01 && x.abs() < _gate) return true;
      final front = y.abs() > d - 0.01;
      final out = front ? board(x, y + y.sign * 0.2) : board(x + x.sign * 0.2, y);
      return town.cells.contains(out.dy.floor() * kPlanetBoard + out.dx.floor());
    }

    for (final (x, y) in edge) {
      posts.add(open(x, y) ? null : (x, y));
    }
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    Color c(Color color, [double o = 1]) => color.withOpacity(color.opacity * o * standing);
    final tall = switch (yard.fence) { _Fence.wall => 0.13, _Fence.rope => 0.3, _Fence.reeds => 0.34, _ => 0.3 };

    // The rails (or the rope, or the wall), piece by piece between the gaps.
    void rail(double up, double wide, Color color) {
      final path = Path();
      Offset? last;
      for (var i = 0; i <= posts.length; i++) {
        final at = posts[i % posts.length];
        final p = at == null ? null : on(at.$1, at.$2, up);
        if (p != null) {
          if (last == null) {
            path.moveTo(p.dx, p.dy);
          } else if (yard.fence == _Fence.rope) {
            final m = (last + p) / 2;
            path.quadraticBezierTo(m.dx, m.dy + one * 0.13, p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        last = p;
      }
      canvas.drawPath(path, paint..strokeWidth = one * wide..color = c(color));
    }

    void uprights(double from, double to, double wide, Color color) {
      final pts = <Offset>[];
      for (final at in posts) {
        if (at == null) continue;
        final a = on(at.$1, at.$2, from), z = on(at.$1, at.$2, to);
        if (a != null && z != null) pts.addAll([a, z]);
      }
      canvas.drawPoints(ui.PointMode.lines, pts, paint..strokeWidth = one * wide..color = c(color));
    }

    rail(0, 0.16, const Color(0x33203010));
    // Bushes and flowers just inside, thicker by the house's front corners.
    final green = <Offset>[], shade = <Offset>[], petals = [for (final _ in yard.blossoms) <Offset>[]];
    final rnd = math.Random(b.cell);
    for (final (x, y) in _round(w - 0.24, d - 0.24, 0.1, step: 0.3)) {
      // (Not on the path to the door, nor hidden behind the house.)
      if (y < -d * 0.4 || y > d - 0.5 && x.abs() < _gate + 0.12 || rnd.nextInt(5) == 0) continue;
      final p = on(x, y, 0.08);
      if (p == null) continue;
      shade.add(p.translate(0, one * 0.06));
      green.add(p);
      for (var i = 0; i < 3; i++) {
        petals[rnd.nextInt(petals.length)]
            .add(p + Offset((rnd.nextDouble() - 0.5) * 0.24, (rnd.nextDouble() - 0.75) * 0.2) * one);
      }
    }
    void dots(List<Offset> at, double wide, Color color) {
      if (at.isNotEmpty) canvas.drawPoints(ui.PointMode.points, at, paint..strokeWidth = one * wide..color = c(color));
    }

    dots(shade, 0.32, const Color(0x40203010));
    dots(green, 0.29, yard.bush);
    for (final (i, p) in petals.indexed) {
      dots(p, 0.1, yard.blossoms[i]);
    }

    switch (yard.fence) {
      case _Fence.wall:
        rail(0.03, 0.27, yard.dark);
        rail(tall, 0.22, yard.light);
        // The joints between its stones.
        uprights(0.05, tall + 0.05, 0.03, yard.dark);
      case _Fence.rope:
        uprights(0, tall, 0.12, yard.dark);
        rail(tall * 0.85, 0.06, yard.light);
      case _Fence.rails:
        uprights(0, tall, 0.13, yard.dark);
        rail(tall * 0.35, 0.075, b.band == Band.echoMountains ? const Color(0xFF7C6460) : yard.light);
        rail(tall * 0.75, 0.075, b.band == Band.echoMountains ? const Color(0xFF7C6460) : yard.light);
        // Log ends, or caps of snow.
        uprights(tall, tall + 0.02, 0.15, yard.light);
      case _Fence.picket || _Fence.reeds:
        rail(tall * 0.35, 0.09, yard.dark);
        rail(tall * 0.7, 0.09, yard.dark);
        uprights(0, tall, 0.13, yard.dark);
        uprights(0.03, tall, 0.088, yard.light);
    }
  }
}

/// How big a square at [at] looks beside one where the camera looks.
double squareAt(GlobeProjection proj, Offset at) => squareLookAt(proj, at) / groundScale(at);

// Points round a [w] by [d] (half sizes) box with rounded corners.
List<(double, double)> _round(double w, double d, double r, {double step = 0.5}) {
  final out = <(double, double)>[];
  void line(double x0, double y0, double x1, double y1) {
    final n = math.max(1, (((x1 - x0).abs() + (y1 - y0).abs()) / step).round());
    for (var i = 0; i < n; i++) {
      out.add((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n));
    }
  }

  void corner(double x, double y, double from) {
    for (var i = 0; i < 4; i++) {
      final a = from + i * math.pi / 8;
      out.add((x + math.cos(a) * r, y + math.sin(a) * r));
    }
  }

  line(-w + r, -d, w - r, -d);
  corner(w - r, -d + r, -math.pi / 2);
  line(w, -d + r, w, d - r);
  corner(w - r, d - r, 0);
  line(w - r, d, -w + r, d);
  corner(-w + r, d - r, math.pi / 2);
  line(-w, d - r, -w, -d + r);
  corner(-w + r, -d + r, math.pi);
  return out;
}
