import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'globe_painter.dart';
import 'planet.dart';

/// Squares from the Lantern to the middle of the painted foam.
const double _edge = kShoreEdge + 0.4;

/// How much of a wave there is [along] squares to the side of a port, for what
/// lies at it from [left] to [right] (squares): none, so the sea never runs
/// over a pier or a boat.
double waveRoom(double along, double left, double right) =>
    (math.max(left - along, along - right) / 1.6).clamp(0.0, 1.0).toDouble();

/// The sea up close: lines of foam roll in, wash up the beach and fade, and
/// the water behind them glints. Only to look at.
void paintWaves(Canvas canvas, Size size, GlobeProjection proj, List<GlobeVillage> villages, double time) {
  const around = 2 * math.pi * _edge;
  // The small docks of the empty harbors, by how far round the shore they are
  // (the villages' own ports are drawn over the water).
  final ports = <(double, double, double)>[
    for (final s in kAllHarbors)
      if (villages.every((v) => v.slot != s)) (slotAngle(s) * _edge, -3.2, 4.0),
  ];
  double room(double s) {
    var k = 1.0;
    for (final (at, left, right) in ports) {
      final d = (s - at + around * 1.5) % around - around / 2;
      k = math.min(k, waveRoom(d, left, right));
    }
    return k;
  }

  ({Offset p, bool front}) spot(double s, double d) {
    final a = s / _edge;
    final b = boardPoint(proj, kLanternRow + 0.5 + d * math.cos(a), kLanternCol + 0.5 + d * math.sin(a), 0);
    return (p: b.p, front: b.front);
  }

  // The stretch of shore in view.
  final middle = (proj.centerLon * _edge / 2).roundToDouble() * 2;
  final reach = (math.min(size.longestSide / proj.cellPixels * 0.9 + 12, 200) / 2).ceil() * 2;
  final view = (Offset.zero & size).inflate(proj.cellPixels * 10);
  final seen = [
    for (var s = -reach; s <= reach; s += 4)
      if ([_edge, _edge + 14].map((d) => spot(middle + s, d)).any((e) => e.front && view.contains(e.p))) middle + s
  ];
  if (seen.isEmpty) return;
  final from = seen.first - 4, to = seen.last + 4;

  final pos = <double>[], colors = <int>[];
  int white(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0)).value;
  const trains = 4;
  for (var n = 0; n < trains; n++) {
    List<(Offset, int)>? last;
    for (var s = from; s <= to; s += 1) {
      // Each bit of shore has its wave a little sooner or later, so they come
      // in as rolling arcs and not as one ring.
      final p = (time * 0.13 + n / trains + 0.09 * math.sin(s * 0.13) + 0.05 * math.sin(s * 0.31 + 1)) % 1;
      final near = Curves.easeOut.transform(p);
      // From out at sea up onto the sand.
      final d = _edge + 6.5 * (1 - near) - 0.9 * near + 0.16 * math.sin(s * 0.9 + n * 2);
      final gap = 0.6 + 0.6 * math.sin(s * 0.21 + n * 2.4 + (time * 0.13 + n / trains).floorToDouble());
      final a = math.min(1.0, p * 4) * math.min(1.0, (1 - p) * 4) * (0.5 + 0.5 * near) * gap.clamp(0.0, 1.0) * room(s);
      final wide = 0.22 + 0.45 * near;
      final crest = spot(s, d), back = spot(s, d + wide), fore = spot(s, d - wide * 0.35);
      final now = !crest.front || (a < 0.01 && last == null)
          ? null
          : [(fore.p, white(0)), (crest.p, white(a)), (back.p, white(a * 0.75)), (spot(s, d + wide * 2.6).p, white(0))];
      if (now != null && last != null && view.contains(now[1].$1)) {
        for (var i = 0; i < 3; i++) {
          for (final (q, c) in [last[i], now[i], now[i + 1], last[i], now[i + 1], last[i + 1]]) {
            pos
              ..add(q.dx)
              ..add(q.dy);
            colors.add(c);
          }
        }
      }
      last = now;
    }
  }
  // Glints on the open water.
  for (var s = from; s <= to; s += 1) {
    final i = s.round(), h = (math.sin(i * 12.9898) * 43758.5453) % 1;
    final a = math.pow(math.max(0.0, math.sin(time * (0.8 + h) + i * 1.9)), 4) * 0.85 * room(s);
    if (a < 0.03) continue;
    final at = spot(s + h, _edge + 2.5 + 15 * ((h * 7.3) % 1));
    if (!at.front || !view.contains(at.p)) continue;
    final w = proj.cellPixels * (0.18 + 0.2 * h), t = w * 0.24;
    final c = white(a.toDouble()), clear = white(0);
    final (l, u, r, d) = (Offset(-w, 0), Offset(0, -t), Offset(w, 0), Offset(0, t));
    for (final Offset(:dx, :dy) in [Offset.zero, l, u, Offset.zero, u, r, Offset.zero, r, d, Offset.zero, d, l]) {
      pos
        ..add(at.p.dx + dx)
        ..add(at.p.dy + dy);
      colors.add(dx == 0 && dy == 0 ? c : clear);
    }
  }
  if (pos.isEmpty) return;
  canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList(pos), colors: Int32List.fromList(colors)),
      BlendMode.dst,
      Paint());
}
