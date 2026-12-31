import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Many flat shapes with smooth edges, all in one drawing. Hundreds of little
/// drawPath calls (every bit of road and every lawn) took most of a frame on
/// the phone; one drawVertices call takes next to nothing. Later shapes cover
/// earlier ones.
class SoftMesh {
  // Kept from drawing to drawing, so nothing is made anew while you slide.
  static Float32List _pos = Float32List(8192);
  static Int32List _colors = Int32List(4096);
  int _n = 0;

  /// Half as wide as an edge fades, in pixels.
  static const _soft = 0.4;

  void _room(int more) {
    if (_n + more <= _colors.length) return;
    final size = math.max(_colors.length * 2, _n + more);
    _colors = Int32List(size)..setRange(0, _n, _colors);
    _pos = Float32List(size * 2)..setRange(0, _n * 2, _pos);
  }

  void _dot(double x, double y, int color) {
    _pos[_n * 2] = x;
    _pos[_n * 2 + 1] = y;
    _colors[_n++] = color;
  }

  /// A round spot; its edge fades [soft] pixels to each side.
  void disc(ui.Offset c, double r, ui.Color color, {double soft = _soft}) {
    final full = color.value, none = full & 0xFFFFFF, n = r < 4 ? 8 : 14;
    final inner = math.max(0.0, r - soft), outer = r + soft;
    _room(n * 9);
    var ax = 1.0, ay = 0.0;
    for (var i = 1; i <= n; i++) {
      final a = i * 2 * math.pi / n, bx = math.cos(a), by = math.sin(a);
      _dot(c.dx, c.dy, full);
      _dot(c.dx + ax * inner, c.dy + ay * inner, full);
      _dot(c.dx + bx * inner, c.dy + by * inner, full);
      _strip(c.dx + ax * inner, c.dy + ay * inner, c.dx + bx * inner, c.dy + by * inner, //
          c.dx + ax * outer, c.dy + ay * outer, c.dx + bx * outer, c.dy + by * outer, full, none);
      ax = bx;
      ay = by;
    }
  }

  // From the line a-b in colour [full] to the line c-d in colour [none].
  void _strip(double ax, double ay, double bx, double by, double cx, double cy, double dx, double dy, int full, int none) {
    _dot(ax, ay, full);
    _dot(bx, by, full);
    _dot(cx, cy, none);
    _dot(bx, by, full);
    _dot(cx, cy, none);
    _dot(dx, dy, none);
  }

  /// A line through [at], [half] as wide to each side at each point, with round
  /// ends and corners.
  void line(List<ui.Offset> at, List<double> half, ui.Color color, {double soft = _soft}) {
    if (at.isEmpty) return;
    final full = color.value, none = full & 0xFFFFFF;
    disc(at.first, half.first, color, soft: soft);
    if (at.length < 2) return;
    disc(at.last, half.last, color, soft: soft);
    // Which way it runs at each point: between its two neighbours, so pieces
    // meet without a gap.
    ui.Offset across(int i) {
      final d = at[math.min(i + 1, at.length - 1)] - at[math.max(i - 1, 0)], l = d.distance;
      return l == 0 ? ui.Offset.zero : ui.Offset(-d.dy / l, d.dx / l);
    }

    _room((at.length - 1) * 18);
    var n0 = across(0);
    for (var i = 1; i < at.length; i++) {
      final a = at[i - 1], b = at[i], n1 = across(i), wa = half[i - 1], wb = half[i];
      final a0 = a + n0 * (wa - soft), a1 = a - n0 * (wa - soft), b0 = b + n1 * (wb - soft), b1 = b - n1 * (wb - soft);
      final a2 = a + n0 * (wa + soft), a3 = a - n0 * (wa + soft), b2 = b + n1 * (wb + soft), b3 = b - n1 * (wb + soft);
      _strip(a0.dx, a0.dy, b0.dx, b0.dy, a1.dx, a1.dy, b1.dx, b1.dy, full, full);
      _strip(a0.dx, a0.dy, b0.dx, b0.dy, a2.dx, a2.dy, b2.dx, b2.dy, full, none);
      _strip(a1.dx, a1.dy, b1.dx, b1.dy, a3.dx, a3.dy, b3.dx, b3.dy, full, none);
      n0 = n1;
    }
  }

  /// A shape with no dents in it that fades away from its middle outward.
  void faded(ui.Offset mid, List<ui.Offset> at, ui.Color color) {
    final full = color.value, none = full & 0xFFFFFF;
    _room(at.length * 9);
    for (var i = 0; i < at.length; i++) {
      final a = at[i], b = at[(i + 1) % at.length], c = ui.Offset.lerp(mid, a, 0.7)!, d = ui.Offset.lerp(mid, b, 0.7)!;
      _dot(mid.dx, mid.dy, full);
      _dot(c.dx, c.dy, full);
      _dot(d.dx, d.dy, full);
      _strip(c.dx, c.dy, d.dx, d.dy, a.dx, a.dy, b.dx, b.dy, full, none);
    }
  }

  /// A shape with no dents in it.
  void shape(List<ui.Offset> at, ui.Color color) {
    final full = color.value, none = full & 0xFFFFFF;
    var mid = ui.Offset.zero;
    for (final p in at) {
      mid += p;
    }
    mid = mid / at.length.toDouble();
    ui.Offset out(ui.Offset p, double by) {
      final d = p - mid, l = d.distance;
      return l == 0 ? p : p + d * (by / l);
    }

    _room(at.length * 9);
    for (var i = 0; i < at.length; i++) {
      final p = at[i], q = at[(i + 1) % at.length];
      final a = out(p, -_soft), b = out(q, -_soft), c = out(p, _soft), d = out(q, _soft);
      _dot(mid.dx, mid.dy, full);
      _dot(a.dx, a.dy, full);
      _dot(b.dx, b.dy, full);
      _strip(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy, d.dx, d.dy, full, none);
    }
  }

  void paint(ui.Canvas canvas) {
    if (_n == 0) return;
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_pos, 0, _n * 2),
          colors: Int32List.sublistView(_colors, 0, _n)),
      ui.BlendMode.dst,
      ui.Paint(),
    );
    _n = 0;
  }
}
