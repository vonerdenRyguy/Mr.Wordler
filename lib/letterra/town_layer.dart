import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../ui/tokens.dart';
import 'globe_painter.dart';
import 'life_sheet.dart';
import 'planet.dart';
import 'street.dart';
import 'tiny_town.dart';
import 'town_life.dart';

/// From this many pixels a square the town is a layer of its own, with its
/// people about.
const double kTownAlive = 5;

/// Squares a unit of the pictures is (a villager is about 0.9 units tall, a
/// cottage about two wide).
const double _unit = 1.2;

/// The front door of each house that has one (as in town_life_part.js).
const _doorColor = <String, Color>{
  'cot_shore1': Color(0xFFF0805F),
  'cot_shore2': Color(0xFF2FA5B8),
  'cot_meadow1': Color(0xFF4FA84A),
  'cot_meadow2': Color(0xFFF0805F),
  'cot_meadow3': Color(0xFF4F8FD1),
  'cot_meadow4': Color(0xFFE2573F),
  'cot_woods1': Color(0xFFB4502F),
  'cot_river1': Color(0xFFE0A15A),
  'cot_hills1': Color(0xFF7A4A2A),
  'cot_mountains1': Color(0xFFB4372A),
  'cot_clouds1': Color(0xFF9A6BD0),
  'house': Color(0xFFE2573F),
};

/// Pictures drawn together, at one distance.
class _Thing {
  _Thing(this.z);
  final double z;
  final quads = <_Quad>[];
}

class _Quad {
  const _Quad(this.pic, this.foot, this.scale, {this.tint = 0xFFFFFFFF, this.mirror = false, this.lean = 0, this.wide = 1});
  final String pic;

  /// Where its ground point goes, and screen pixels to a pixel of the sheet.
  final Offset foot;
  final double scale;
  final int tint;
  final bool mirror;
  final double lean;

  /// How wide it is drawn next to how tall (a door half open, a wing).
  final double wide;
}

/// Draws [villages]' towns: houses, trees, and their people when [lives] has
/// any. Everything goes to the screen in one go, however big the town is.
void paintTowns(
  Canvas canvas,
  Size size,
  GlobeProjection proj,
  ui.Image sheet,
  List<GlobeVillage> villages, {
  Map<int, TownLife> lives = const {},
  double time = 0,
  Set<int> highlight = const {},
  ({List<int> cells, double t})? drop,
}) {
  final out = <_Thing>[], over = <_Quad>[], smoke = <(Offset, double, double)>[];
  for (final v in villages) {
    final town = TinyTown.of(v), life = lives[v.slot], k = town.spread(proj);
    for (final (i, t) in town.things.indexed) {
      final s = standSpot(proj, size, town.place(t.far, k));
      if (s == null) continue;
      final px = math.max(s.cell * k * _unit, 3.0) * t.size;
      var foot = s.at;
      if (drop != null && t.cells.isNotEmpty && listEquals(t.cells, drop.cells)) {
        if (drop.t <= 0) continue;
        foot = foot.translate(0, -(1 - drop.t) * px * 1.6);
      }
      if (highlight.isNotEmpty && t.cells.any(highlight.contains)) {
        canvas.drawOval(
            Rect.fromCenter(center: s.at, width: px * 2.5, height: px * 1.5), Paint()..color = WColors.sun.withOpacity(0.75));
      }
      // Low beds lie flat: whoever stands in them is in front.
      final thing = _Thing(s.z + (TinyTown.flat.contains(t.pic) ? 0.8 * k * kShoreCellRad : 0));
      for (final p in t.parts) {
        final at = p.at == Offset.zero ? s : standSpot(proj, size, town.place(t.far + p.at, k));
        if (at != null) thing.quads.add(_Quad(p.pic, at.at + (foot - s.at), px * p.size / t.size / kLifeUnit, lean: at.lean));
      }
      final door = _doorColor[t.pic], scale = px / kLifeUnit;
      if (life?.doors[(thing: i, side: 0)] case final open? when door != null) {
        // The front door, swinging out on its hinge.
        final at = foot.translate(-px * 0.1875, 0);
        thing.quads
          ..add(_Quad('door_in', foot, scale))
          ..add(_Quad('door_leaf', at, scale, tint: door.value, wide: math.cos(open * 1.4)));
      }
      out.add(thing);
      for (final side in const [-1, 1]) {
        // A side door stands out from the wall as it opens.
        final open = life?.doors[(thing: i, side: side)];
        if (open == null) continue;
        final g = t.ground, d = -0.4 * t.size - 0.2;
        final at = standSpot(proj, size, town.place(t.far + town.right * (side < 0 ? g.left : g.right) + town.front * d, k));
        if (at == null) continue;
        out.add(_Thing(at.z)
          ..quads.add(_Quad('door_side', at.at, scale / t.size,
              tint: (door ?? const Color(0xFF9A6236)).value, mirror: side < 0, wide: math.sin(open * math.pi / 2))));
      }
      if (t.pic == 'garden' && life != null) {
        // Butterflies over the flowers.
        for (var n = 0; n < 3; n++) {
          final a = time * 0.7 + n * 2.1;
          over.add(_Quad(
            'fly$n',
            foot.translate(px * (math.sin(a) * 0.95 + 0.12 * math.sin(time * 3 + n)), -px * (0.5 + 0.1 * math.sin(time * 2.4 + n * 2) - 0.35 * math.cos(a * 1.3))),
            px * 0.17 / 72,
            lean: 0.4 * math.cos(a),
            wide: 0.25 + 0.75 * math.sin(time * 13 + n).abs(),
          ));
        }
      }
      if (life == null) continue;
      if (t.pic == 'house' || t.block != null) {
        final busy = life.isIn(i) ? 1.0 : 0.45;
        for (var k = 0; k < 4; k++) {
          final p = (time * 0.22 + k / 4 + i * 0.13) % 1;
          smoke.add((
            foot.translate(px * (0.45 + 0.35 * p * p + 0.04 * math.sin(time + k * 2)), -px * (1.95 + p * 0.9)),
            px * (0.06 + 0.12 * p),
            0.7 * busy * math.min(1.0, p * 5) * (1 - p),
          ));
        }
      }
      if (life.bubbleAt(i) case final b?) over.add(_Quad(b, foot.translate(0, -px * 2.1), px * 0.62 / 160));
    }
    for (final d in town.decor) {
      final s = standSpot(proj, size, town.place(d.at, k));
      if (s == null) continue;
      final px = math.max(s.cell * k * _unit, 3.0) * d.size;
      // Trees nod a little in the wind.
      final sway = switch (d.pic) { 'palm' => 0.035, 'cherry' || 'leafy1' || 'leafy2' => 0.016, _ => 0.0 };
      out.add(_Thing(s.z)
        ..quads.add(_Quad(d.pic, s.at, px / kLifeUnit, lean: s.lean + sway * math.sin(time * 1.15 + d.at.dx * 1.7 + d.at.dy))));
    }
    if (life == null) continue;
    for (final w in life.walkers) {
      if (w.hidden) continue;
      final s = standSpot(proj, size, town.place(w.at, k));
      if (s == null) continue;
      final px = s.cell * k * _unit;
      _person(out, over, w, s.at, s.z, px, time);
      if (w.put case final put?) {
        final at = standSpot(proj, size, town.place(put.at, k));
        if (at != null) out.add(_Thing(at.z)..quads.add(_Quad(put.pic, at.at.translate(0, -px * 0.27), px / kLifeUnit)));
      }
    }
  }
  out.sort((a, b) => b.z.compareTo(a.z));
  _draw(canvas, sheet, [for (final t in out) ...t.quads]);
  for (final (at, r, o) in smoke) {
    canvas.drawCircle(at, r, Paint()..color = Color.fromRGBO(255, 255, 255, o));
  }
  _draw(canvas, sheet, over);
}

// A villager: pale parts from the sheet, coloured in as they look.
void _person(List<_Thing> out, List<_Quad> over, TownWalker w, Offset foot, double z, double px, double time) {
  final lies = w.pose.startsWith('lounge');
  final k = px / kLifeUnit, m = w.mirror && !lies, look = w.look;
  // Standing about, they breathe and tip their heads a little.
  final rest = w.pose.startsWith('idle') || lies, beat = time + w.folk.id.hashCode % 7;
  final nod = rest ? 0.05 * math.sin(beat * 1.1) : 0.0;
  final thing = _Thing(z - kShoreCellRad * 0.05);
  if (!lies) thing.quads.add(_Quad('shadow', foot, px * 0.62 / 96 * w.seen));
  final at = foot.translate(0, -w.hop * px);
  void put(String pic, Offset p, [Color tint = const Color(0xFFFFFFFF), double scale = 1]) {
    if (kLifeSheet.containsKey(pic)) thing.quads.add(_Quad(pic, p, k * scale, tint: tint.withOpacity(w.seen).value, mirror: m, lean: pic.startsWith('h_') ? nod : 0));
  }

  final (hx, hy, gx, gy) = kLifeJoints[w.pose]!;
  Offset joint(double x, double y) => at + Offset(m ? -x : x, -y) * px;
  put('p_${w.pose}_all', at, look.outfit);
  put('p_${w.pose}_pants', at, look.pants);
  put('p_${w.pose}_skin', at, look.skin);
  put('p_${w.pose}_plain', at);
  final neck = joint(hx, hy + (rest ? 0.006 * math.sin(beat * 2.6) : 0));
  final d = switch (w.pose) {
    'bend_q1' || 'bend_q2' || 'bend_q3' || 'bend_q4' => 'n${w.pose[6]}',
    _ => w.pose.split('_')[1][0],
  };
  final hair = look.hair.name;
  if (w.folk.best) put('h_${d}_scarf', neck);
  put('h_${d}_skin', neck, look.skin);
  put('h_${d}_plain', neck);
  put('h_${d}_${hair}_hair', neck, look.hairColor);
  put('h_${d}_${hair}_outfit', neck, look.outfit);
  put('h_${d}_${hair}_plain', neck);
  if (w.held case final held?) put(held, joint(gx, gy - 0.03), const Color(0xFFFFFFFF), 0.95);
  out.add(thing);
  if (w.bubble case final b?) over.add(_Quad(b, neck.translate(0, -px * 0.5), px * 0.5 * w.pop / 160));
}

void _draw(Canvas canvas, ui.Image sheet, List<_Quad> quads) {
  if (quads.isEmpty) return;
  final n = quads.length;
  final pos = Float32List(n * 12), tex = Float32List(n * 12), colors = Int32List(n * 6);
  for (final (i, q) in quads.indexed) {
    final (l, t, w, h, ax, ay) = kLifeSheet[q.pic]!;
    final c = math.cos(q.lean) * q.scale, s = math.sin(q.lean) * q.scale;
    void corner(int at, double u, double v) {
      final x = (q.mirror ? ax - u : u - ax) * q.wide, y = v - ay;
      pos[i * 12 + at * 2] = q.foot.dx + x * c - y * s;
      pos[i * 12 + at * 2 + 1] = q.foot.dy + x * s + y * c;
      tex[i * 12 + at * 2] = l + u;
      tex[i * 12 + at * 2 + 1] = t + v;
      colors[i * 6 + at] = q.tint;
    }

    corner(0, 0, 0);
    corner(1, w, 0);
    corner(2, w, h);
    corner(3, 0, 0);
    corner(4, w, h);
    corner(5, 0, h);
  }
  canvas.drawVertices(
    ui.Vertices.raw(ui.VertexMode.triangles, pos, textureCoordinates: tex, colors: colors),
    BlendMode.modulate,
    Paint()
      ..shader = ui.ImageShader(sheet, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium),
  );
}

/// What a tap at [p] in [v]'s town means: a villager, else the house under the
/// finger, else the road there (its word), else whatever is nearest within
/// [kTapReach].
StreetHit? townHit(Offset p, Size size, GlobeProjection proj, GlobeVillage v, TownLife? life) {
  final town = TinyTown.of(v), k = town.spread(proj);
  String? who;
  var best = kTapReach;
  for (final w in life?.walkers ?? const <TownWalker>[]) {
    if (w.hidden) continue;
    final s = standSpot(proj, size, town.place(w.at, k));
    if (s == null) continue;
    final d = (s.at.translate(0, -s.cell * k * _unit * 0.45) - p).distance;
    if (d < best) {
      best = d;
      who = w.folk.id;
    }
  }
  if (who != null) return StreetVillager(who);
  TinyThing? house;
  var bestOff = kTapReach, houseZ = double.infinity;
  for (final t in town.things) {
    for (final part in t.parts) {
      final s = standSpot(proj, size, town.place(t.far + part.at, k));
      if (s == null) continue;
      final px = s.cell * k * _unit * part.size, scale = px / kLifeUnit;
      final (_, _, _, h, _, ay) = kLifeSheet[part.pic]!;
      final rect = Rect.fromLTRB(s.at.dx - px * 0.85, s.at.dy - ay * scale, s.at.dx + px * 0.85, s.at.dy + (h - ay) * scale);
      final off = [0.0, rect.left - p.dx, p.dx - rect.right, rect.top - p.dy, p.dy - rect.bottom].reduce(math.max);
      if (off > bestOff || (off == bestOff && s.z > houseZ)) continue;
      bestOff = off;
      houseZ = s.z;
      house = t;
    }
  }
  if (bestOff > 0) {
    int? road;
    for (final c in town.cells) {
      final s = standSpot(proj, size, town.place(TinyTown.spot(c), k));
      if (s == null) continue;
      final off = math.max(0.0, (s.at - p).distance - s.cell * k * 0.5);
      if (off < bestOff || (off == bestOff && house == null)) {
        bestOff = off;
        road = c;
      }
    }
    if (road != null) return StreetLetter(road);
  }
  if (house == null) return null;
  if (house.run case final run?) return StreetBuilding(run);
  if (house.block case final block?) return StreetHome(block);
  return null;
}

/// The towns up close, with their people walking about. Everyone stands still
/// with Reduce motion.
class TownLayer extends StatefulWidget {
  const TownLayer({
    super.key,
    required this.proj,
    required this.villages,
    required this.lives,
    required this.sheet,
    this.still = false,
    this.highlight = const {},
    this.drop,
  });

  final GlobeProjection proj;
  final List<GlobeVillage> villages;
  final Map<int, TownLife> lives;
  final ui.Image sheet;
  final bool still;
  final Set<int> highlight;
  final ({List<int> cells, double t})? drop;

  @override
  State<TownLayer> createState() => _TownLayerState();
}

class _TownLayerState extends State<TownLayer> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  Duration? _last;
  late final Ticker _ticker = createTicker((now) {
    final dt = _last == null ? 0.0 : (now - _last!).inMicroseconds / 1e6;
    _last = now;
    for (final life in widget.lives.values) {
      life.tick(dt.clamp(0.0, 0.1));
    }
    _time.value += dt;
  });

  void _update() {
    // Trees, smoke and butterflies move even where nobody lives yet (tests wait
    // for things to settle, so not there).
    final run = !widget.still &&
        (widget.lives.values.any((l) => !l.isEmpty) || !Platform.environment.containsKey('FLUTTER_TEST'));
    if (run == _ticker.isActive) return;
    _last = null;
    run ? _ticker.start() : _ticker.stop();
  }

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(TownLayer old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _TownPainter(widget, _time))),
      );
}

class _TownPainter extends CustomPainter {
  _TownPainter(this.of, this.time) : super(repaint: time);
  final TownLayer of;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    paintTowns(canvas, size, of.proj, of.sheet, of.villages,
        lives: of.lives, time: time.value, highlight: of.highlight, drop: of.drop);
  }

  @override
  bool shouldRepaint(_TownPainter old) => true;
}
