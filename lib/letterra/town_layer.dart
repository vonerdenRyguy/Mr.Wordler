import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../ui/tokens.dart';
import '../village/decorations.dart';
import 'close_sheet.dart';
import 'decor_sheet.dart';
import 'find_scene.dart';
import 'globe_art.dart';
import 'globe_painter.dart';
import 'life_sheet.dart';
import 'planet.dart';
import 'port.dart';
import 'street.dart';
import 'tiny_town.dart';
import 'town_life.dart';
import 'waves.dart';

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
  'barn': Color(0xFFB4372A),
  'mill': Color(0xFFE0A15A),
  'windmill': Color(0xFF9A6BD0),
  'tower': Color(0xFF8A63C9),
  'fort': Color(0xFF7A4A2A),
  'castle': Color(0xFF7A4A2A),
  'cabin': Color(0xFFB4502F),
  'lodge': Color(0xFF4F8A43),
};

/// Left out of a town seen from space.
const _small = {'lamp', 'sandshell', 'beach', 'camp'};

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

  /// A bit of string from [a] to [b].
  static _Quad line(Offset a, Offset b, double wide, int tint) {
    final d = b - a, k = d.distance / 8;
    return _Quad('line', a, k, wide: wide / math.max(d.distance, 1e-3), lean: math.atan2(-d.dx, d.dy), tint: tint);
  }
}

// The port: a pier from the sand out over the water, the village's flag, and
// the boats; one more for every BOAT and CANOE.
void _port(List<_Thing> out, Size size, GlobeProjection proj, GlobeVillage v, TinyTown town, double time) {
  final a = portAngle(v.slot, v.letters.keys), k = v.slot % 3;
  // From further off it is drawn bigger, as the planet draws it.
  final grow = math.max(1.0, size.shortestSide * 0.105 / proj.cellPixels / 3.4);
  void put(String pic, double side, double far, {double scale = 1.2, double bob = 0, double lean = 0}) {
    final s = standSpot(
        proj,
        size,
        Offset(kLanternCol + 0.5 + math.sin(a) * (kShoreEdge + far * grow) + math.cos(a) * side * grow,
            kLanternRow + 0.5 + math.cos(a) * (kShoreEdge + far * grow) - math.sin(a) * side * grow));
    if (s == null) return;
    final px = s.cell * grow * _unit * scale;
    out.add(_Thing(s.z)..quads.add(_Quad(pic, s.at.translate(0, bob * px), px / kLifeUnit, lean: s.lean + lean)));
  }

  final boats = math.min(town.boats, 3), canoes = math.min(town.canoes, boats);
  void boat(int i, double side, double far) => put(i > boats - canoes ? 'ship3' : 'ship${(k + i) % 3}', side, far,
      bob: 0.03 * math.sin(time * 1.4 + i * 2), lean: 0.05 * math.sin(time * 1.1 + i * 1.7));
  put('pflag$k', -1.3, -1.0, scale: 1.6);
  put('pier', 0, -0.7);
  for (var i = 0; i <= boats; i++) {
    boat(i, const [2.2, 6.4, 4.2, -2.4][i], const [3.4, 4.2, 6.6, 6.0][i]);
  }
}

// What moves on building [i] ([foot] is where it stands, a unit of its picture
// is [px] pixels), and whoever is up on it.
/// Small lights rising over a shrine.
void _light(List<(Offset, double, double)> specks, Offset Function(double, double, double) at, double px, double time,
    double seed) {
  for (var n = 0; n < 6; n++) {
    final p = (time * 0.2 + n / 6) % 1, a = n * 2.4 + seed;
    specks.add((at(0.62 * math.cos(a), 0.4 + 1.7 * p, -0.62 + 0.5 * math.sin(a)), px * 0.022,
        0.9 * math.min(1.0, p * 5) * (1 - p)));
  }
}

void _moving(_Thing thing, List<_Quad> over, List<(Offset, double, double)> specks, TinyThing t, int i, TownLife? life,
    Offset foot, double px, double time, Offset? Function(TownWalker) standing) {
  // The models are drawn at three quarters, seen from 36 degrees up.
  Offset at(double x, double y, double z) => foot + Offset(x, -(y * 0.809 - z * 0.588)) * (px * 0.75);
  final k = px / kLifeUnit, stir = life?.stirs[i] ?? 0, seed = i * 1.7;
  final up = [
    for (final w in life?.walkers ?? const <TownWalker>[])
      if (w.perch?.thing == i) w
  ];
  void people({Offset by = Offset.zero}) {
    for (final w in up) {
      final p = w.perch!;
      _person(thing, over, w, at(p.x, p.y, p.z) + by, px / t.size, time);
    }
  }

  switch (t.pic) {
    case 'mill':
      thing.quads.add(_Quad('wheel', at(1.34, 0.62, 0.2), k, lean: time * 0.7 + seed));
    case 'shrine_sight' || 'shrine_songs' || 'shrine_plenty':
      // What is in it floats, with a little light rising round it.
      final (name, h) = switch (t.pic) {
        'shrine_sight' => ('float_sight', 1.05),
        'shrine_songs' => ('float_songs', 1.42),
        _ => ('float_plenty', 1.72),
      };
      final bob = 0.06 * math.sin(time * 1.5 + seed);
      thing.quads.add(_Quad(name, at(0, h + bob, -0.6), k, lean: t.pic == 'shrine_sight' ? 0 : 0.09 * math.sin(time * 0.9 + seed)));
      _light(specks, at, px, time, seed);
    case 'shrine_wind':
      thing.quads.add(_Quad('float_wind', at(0, 1.88, -0.5), k, lean: time * 0.9 + seed));
      _light(specks, at, px, time, seed);
    case 'windmill':
      thing.quads.add(_Quad('sails', at(0, 2.2, 0.06), k, lean: time * 0.55 + seed));
    case 'bell':
      thing.quads.add(_Quad('bellring', at(0, 1.74, -0.3), k, lean: (0.03 + 0.42 * stir) * math.sin(time * 5)));
    case 'swing':
      // To and fro, slowly when there is only the wind.
      final lean = (0.05 + 0.5 * stir) * math.sin(time * TownLife.swinging + seed), top = at(0.3, 1.8, -0.02);
      thing.quads.add(_Quad('seat', top, k, lean: lean));
      for (final w in up) {
        // Sitting on it, their own size whatever the tree's.
        final seat = top + Offset(-math.sin(lean), math.cos(lean)) * (1.24 * 0.75 * px), own = px / t.size;
        final hip = const Offset(0.02, 0.27) * own;
        _person(
            thing,
            over,
            w,
            seat + Offset(hip.dx * math.cos(lean) - hip.dy * math.sin(lean), hip.dx * math.sin(lean) + hip.dy * math.cos(lean)),
            own,
            time,
            lean: lean);
      }
      return;
    case 'balloon':
      // It only strains at its rope until somebody is in it.
      final rise = up.isEmpty ? 0.0 : up.first.lift;
      final lift = Offset(0.14 * rise * math.sin(time * 0.6),
              -(0.03 * math.sin(time * 1.3 + seed)) - rise * (0.55 + 0.1 * math.sin(time * 0.9))) *
          px;
      final base = at(0, 0.12, -0.45) + lift;
      thing.quads
        ..add(_Quad.line(at(0.72, 0.25, -0.2), base.translate(px * 0.2, 0), px * 0.02, 0xFFD9C39A))
        ..add(_Quad('airship', base, k));
      people(by: lift);
      thing.quads.add(_Quad('basket', base, k));
      return;
    case 'kite':
      // Flown by whoever is there, or tied to its post.
      final flying = life?.walkers.where((w) => w.going == i && w.pose == 'cheer_f3').firstOrNull;
      final hand = stir > 0 && flying != null ? standing(flying) : null;
      final from = hand?.translate(px / t.size * 0.28, -px / t.size * 0.72) ?? at(0.5, 1.0, -0.4);
      final a = foot + Offset(0.45 + 0.35 * math.sin(time * 0.7 + seed), -2.1 - 0.22 * math.sin(time * 1.1 + seed) - 0.25 * stir) * px;
      over
        ..add(_Quad.line(from, a, px * 0.015, 0xE6FFFFFF))
        ..add(_Quad('kiteup', a, k, lean: 0.3 + 0.18 * math.sin(time * 1.6 + seed)));
    case 'den':
      // The fox looks out now and then, and comes right out for a visitor.
      final now = (time * 0.11 + i * 0.37) % 1;
      final out = math.max(stir, ((0.16 - (now - 0.5).abs()) * 14).clamp(0.0, 1.0)).toDouble();
      if (out > 0) {
        final dark = (255 * out).round();
        thing.quads.add(_Quad(math.sin(time * 5) > 0.2 ? 'fox1' : 'fox0', at(0, 0, -0.05 + 0.3 * out), k * (0.62 + 0.22 * out),
            tint: Color.fromARGB(math.min(255, dark * 2), dark, dark, dark).value));
      }
    case 'cave':
      for (var n = 0; n < 5 && stir > 0; n++) {
        final p = (time * 0.42 + n / 5) % 1, side = n.isEven ? 1 : -1;
        over.add(_Quad('bat', at(side * p * (0.8 + 0.25 * n), 0.6 + 2.2 * p + 0.12 * math.sin(time * 7 + n), 0.1),
            px * (0.12 + 0.18 * p) / 110,
            tint: Color.fromRGBO(255, 255, 255, stir * math.min(1.0, (1 - p) * 4)).value,
            wide: 0.45 + 0.55 * math.sin(time * 16 + n * 2).abs()));
      }
    case 'dam':
      // Up on the logs, hopping when a new one comes.
      final hop = math.sin(time * (stir > 0.5 ? 7 : 2)).abs() * (0.03 + 0.12 * stir);
      thing.quads.add(_Quad('beaver', at(0.42, 0.5 + hop, -0.15), k * 0.95));
    case 'barn':
      for (final (n, (x, z)) in const [(-0.72, 0.5), (0.62, 0.62), (0.95, 0.38)].indexed) {
        final peck = math.sin(time * 1.6 + n * 2.2 + seed) > 0.35;
        thing.quads.add(_Quad(peck ? 'hen1' : 'hen0', at(x + 0.1 * math.sin(time * 0.35 + n * 2), 0, z), k,
            mirror: math.cos(time * 0.35 + n * 2) < 0));
      }
    case 'igloo':
      // A little snow of its own.
      for (var n = 0; n < 9; n++) {
        final p = (time * 0.16 + n * 0.37) % 1;
        specks.add((
          at(-1.1 + (n * 0.61) % 2.2 + 0.1 * math.sin(time + n), 2.6 * (1 - p), -0.4),
          px * 0.028,
          0.9 * math.min(1.0, (1 - p) * 5) * math.min(1.0, p * 5),
        ));
      }
  }
  if (up.isEmpty) return;
  people();
  if (kLifeSheet.containsKey('${t.pic}_rail')) thing.quads.add(_Quad('${t.pic}_rail', foot, k));
}

// A decoration at [foot], a unit [px] big: its picture, and over it the part
// that moves.
List<_Quad> _decor(String what, Offset foot, double px, double time, {double lean = 0}) {
  final kind = kDecorKinds[what]!, n = kind.frames < 2 ? 0 : (time * kind.speed).floor() % kind.frames;
  return [
    _Quad('d_$what', foot, px / kLifeUnit, lean: lean),
    if (n > 0) _Quad('d_${what}_$n', foot, px / kLifeUnit, lean: lean),
  ];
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
  Placed? placing,
}) {
  final out = <_Thing>[], over = <_Quad>[], smoke = <(Offset, double, double)>[];
  final says = <({Offset at, String text, double t, double stays})>[];
  for (final v in villages) {
    final town = TinyTown.of(v), life = lives[v.slot], k = town.spread(proj), f = town.far(proj);
    for (final (i, t) in town.things.indexed) {
      final s = standSpot(proj, size, town.place(town.standing(i, proj), k));
      if (s == null) continue;
      final px = math.max(s.cell * k * _unit, 3.0) * t.size * (1 + (TinyTown.farBig - 1) * f);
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
      _moving(thing, over, smoke, t, i, life, foot, px, time,
          (w) => standSpot(proj, size, town.place(w.at, k))?.at);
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
      if (t.block != null || const {'house', 'cabin', 'lodge', 'mill'}.contains(t.pic)) {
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
      // From space: no small things, and no tree in front of a building.
      if (f > 0.5 && (_small.contains(d.pic) || town.farSpots.any((p) => (p - d.at).distance < 6.5))) continue;
      final s = standSpot(proj, size, town.place(d.at, k));
      if (s == null) continue;
      final px = math.max(s.cell * k * _unit, 3.0) * d.size;
      // Trees nod a little in the wind.
      final sway = switch (d.pic) { 'palm' => 0.035, 'cherry' || 'leafy1' || 'leafy2' => 0.016, _ => 0.0 };
      out.add(_Thing(s.z)
        ..quads.add(_Quad(d.pic, s.at, px / kLifeUnit, lean: s.lean + sway * math.sin(time * 1.15 + d.at.dx * 1.7 + d.at.dy)))
        ..quads.addAll([
          if (d.pic == 'camp')
            _Quad('fire${(time * 9).floor() % 4}', s.at.translate(0, -px * 0.02), px * 0.42 / 150, wide: 1 + 0.06 * math.sin(time * 11)),
        ]));
    }
    for (final d in town.placed) {
      // (Seen from space only the big ones, among the buildings.)
      if (f > 0.5 && kDecorKinds[d.what]!.wide < 1.1) continue;
      final s = standSpot(proj, size, town.place(d.at, k));
      if (s == null) continue;
      // Low ones lie flat: whoever is on them is in front.
      final low = const {'picnic', 'pond', 'flowers'}.contains(d.what);
      out.add(_Thing(s.z + (low ? kDecorKinds[d.what]!.deep * k * kShoreCellRad : 0))
        ..quads.addAll(_decor(d.what, s.at, math.max(s.cell * k * _unit, 3.0), time, lean: s.lean)));
    }
    if (placing != null && v.mine) {
      // The one you are finding a place for: on a bright ring, bobbing a little.
      final kind = kDecorKinds[placing.what]!, s = standSpot(proj, size, town.place(TinyTown.spot(placing.cell), k));
      if (s != null) {
        final beat = 0.5 + 0.5 * math.sin(time * 4), px = s.cell * k;
        final ring = Rect.fromCenter(
            center: s.at, width: px * (kind.wide * 2 + 0.9 + 0.15 * beat), height: px * (kind.deep * 2 + 0.9 + 0.15 * beat) * 0.62);
        canvas.drawOval(ring, Paint()..color = WColors.sun.withOpacity(0.55));
        canvas.drawOval(
            ring,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = WColors.white);
        over.addAll(_decor(placing.what, s.at.translate(0, -px * 0.08 * beat), px * _unit, time, lean: s.lean));
      }
    }
    if (f > 0 && town.things.isEmpty && town.cells.isNotEmpty) {
      // Words but no building yet: a little camp waits where one will stand.
      final s = standSpot(proj, size, town.place(town.middle, k));
      if (s != null) {
        final px = math.max(s.cell * k * _unit, 3.0) * TinyTown.farBig;
        out.add(_Thing(s.z)
          ..quads.add(_Quad('camp', s.at, px / kLifeUnit, tint: Color.fromRGBO(255, 255, 255, f).value))
          ..quads.add(_Quad('fire${(time * 9).floor() % 4}', s.at, px * 0.42 / 150, tint: Color.fromRGBO(255, 255, 255, f).value)));
      }
    }
    _port(out, size, proj, v, town, time);
    // (Nobody is about where the roads have faded.)
    if (life == null || f > 0.5) continue;
    for (final w in life.walkers) {
      if (w.hidden || w.perch != null) continue;
      final s = standSpot(proj, size, town.place(w.at, k));
      if (s == null) continue;
      final px = s.cell * k * _unit;
      final thing = _Thing(s.z - kShoreCellRad * 0.05);
      out.add(thing);
      final talk = life.talk;
      final talking = talk != null && identical(talk.who, w);
      _person(thing, over, w, s.at, px, time, quiet: talking);
      // Only close enough in to read it.
      if (talking && px >= 14) says.add((at: s.at.translate(0, -px * (1.15 * w.size + w.hop)), text: talk.text, t: talk.t, stays: talk.stays));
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
  for (final say in says) {
    _speech(canvas, size, say.at, say.text, say.t, say.stays);
  }
}

// A speech bubble over a villager's head: it pops up, stays, and fades.
void _speech(Canvas canvas, Size size, Offset tip, String text, double t, double stays) {
  final k = math.min(1.0, math.min(t / 0.22, (stays - t) / 0.3)).clamp(0.0, 1.0);
  if (k <= 0) return;
  final pop = t < 0.3 ? 0.7 + 0.3 * Curves.easeOutBack.transform((t / 0.3).clamp(0.0, 1.0)) : 1.0;
  final tp = TextPainter(
    text: TextSpan(
        text: text,
        style: TextStyle(
            fontFamily: WFonts.body,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            height: 1.2,
            color: WColors.ink.withOpacity(k))),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 4,
  )..layout(maxWidth: 190);
  const padX = 10.0, padY = 6.0, tail = 8.0;
  final w = tp.width + padX * 2, h = tp.height + padY * 2;
  // Kept on screen, the tail still pointing at their head.
  final left = (tip.dx - w / 2).clamp(6.0, math.max(6.0, size.width - w - 6)).toDouble();
  final box = Rect.fromLTWH(left, tip.dy - tail - h, w, h);
  canvas.save();
  canvas.translate(tip.dx, tip.dy);
  canvas.scale(pop);
  canvas.translate(-tip.dx, -tip.dy);
  final r = RRect.fromRectAndRadius(box, const Radius.circular(12));
  final tx = tip.dx.clamp(box.left + 14, box.right - 14).toDouble();
  final tailPath = Path()
    ..moveTo(tx - 7, box.bottom - 1)
    ..lineTo(tip.dx, tip.dy)
    ..lineTo(tx + 7, box.bottom - 1)
    ..close();
  final shape = Path.combine(PathOperation.union, Path()..addRRect(r), tailPath);
  canvas.drawPath(shape.shift(const Offset(0, 3)), Paint()..color = WColors.ink.withOpacity(0.25 * k));
  canvas.drawPath(shape, Paint()..color = WColors.card.withOpacity(k));
  canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = WColors.ink.withOpacity(k));
  tp.paint(canvas, Offset(box.left + padX, box.top + padY));
  canvas.restore();
}

// A villager: pale parts from the sheet, coloured in as they look.
void _person(_Thing thing, List<_Quad> over, TownWalker w, Offset foot, double px, double time,
    {double lean = 0, bool quiet = false}) {
  px *= w.size;
  final lies = w.pose.startsWith('lounge'), head = w.size < 1 ? 1.24 : 1.0; // a child has a big head

  final k = px / kLifeUnit, m = w.mirror && !lies, look = w.look;
  // Standing about, they breathe and tip their heads a little.
  final rest = w.pose.startsWith('idle') || lies, beat = time + w.folk.id.hashCode % 7;
  final nod = rest ? 0.05 * math.sin(beat * 1.1) : 0.0;
  if (!lies && w.perch == null) thing.quads.add(_Quad('shadow', foot, px * 0.62 / 96 * w.seen));
  final at = foot.translate(0, -w.hop * px);
  void put(String pic, Offset p, [Color tint = const Color(0xFFFFFFFF), double scale = 1]) {
    if (_onSheet(pic)) thing.quads.add(_Quad(pic, p, k * scale * (pic.startsWith('h_') ? head : 1), tint: tint.withOpacity(w.seen).value, mirror: m, lean: lean + (pic.startsWith('h_') ? nod : 0)));
  }

  final (hx, hy, gx, gy) = kLifeJoints[w.pose] ?? kMoreJoints[w.pose]!;
  Offset joint(double x, double y) {
    final q = Offset(m ? -x : x, -y) * px;
    return at + Offset(q.dx * math.cos(lean) - q.dy * math.sin(lean), q.dx * math.sin(lean) + q.dy * math.cos(lean));
  }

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
  if (w.bubble case final b? when !quiet) over.add(_Quad(b, neck.translate(0, -px * 0.5), px * 0.5 * w.pop / 160));
}

/// Draws [w] by themselves, their feet at [foot] and a unit [px] big (they are
/// about 0.9 units tall); [time] in seconds makes them breathe.
void paintTownPerson(Canvas canvas, ui.Image sheet, TownWalker w, Offset foot, double px, double time) {
  final thing = _Thing(0), over = <_Quad>[];
  _person(thing, over, w, foot, px, time);
  _draw(canvas, sheet, [...thing.quads, ...over]);
}

/// Draws [thing] in front of a picture whose sky ends at [horizon], inside
/// [box]. The long soft shadow in its picture may lie on the grass, but not on
/// the sky: up there only what is solid is drawn. [ground] is the shape of the
/// grass, when that isn't flat.
void paintUnderSky(Canvas canvas, Rect box, double horizon, void Function() thing, {Path? ground}) {
  if (ground != null) {
    canvas.saveLayer(box, _solidOnly);
    thing();
    canvas
      ..restore()
      ..save()
      ..clipPath(ground);
    thing();
    return canvas.restore();
  }
  final sky = Rect.fromLTRB(box.left, box.top, box.right, horizon);
  canvas
    ..save()
    ..clipRect(Rect.fromLTRB(box.left, horizon, box.right, box.bottom));
  thing();
  canvas
    ..restore()
    ..save()
    ..clipRect(sky)
    ..saveLayer(sky, _solidOnly);
  thing();
  canvas
    ..restore()
    ..restore();
}

final _solidOnly = Paint()
  ..colorFilter = const ColorFilter.matrix([1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 3.4, -612]);

/// Draws one of the town's pictures by itself, standing at [foot]: a tree, a
/// house, a decoration. A unit is [px] big, as for the people.
void paintTownThing(Canvas canvas, String pic, Offset foot, double px,
    {Color tint = const Color(0xFFFFFFFF), bool mirror = false, double lean = 0}) {
  final sheet = GlobeArt.loaded?.life;
  if (sheet == null || !_onSheet(pic)) return;
  _draw(canvas, sheet, [_Quad(pic, foot, px / kLifeUnit, tint: tint.value, mirror: mirror, lean: lean)]);
}

/// Draws the building or home [pic] by itself, standing at [foot], with what
/// moves on it: the mill's wheel, the beaver, the snow over an igloo.
void paintTownBuilding(Canvas canvas, String pic, Offset foot, double px, double time) {
  final sheet = GlobeArt.loaded?.life;
  if (sheet == null || !_onSheet(pic)) return;
  final thing = _Thing(0), over = <_Quad>[], specks = <(Offset, double, double)>[];
  thing.quads.add(_Quad(pic, foot, px / kLifeUnit));
  _moving(thing, over, specks, TinyThing.alone(pic), 0, null, foot, px, time, (_) => null);
  _draw(canvas, sheet, thing.quads);
  for (final (at, r, o) in specks) {
    canvas.drawCircle(at, r, Paint()..color = Color.fromRGBO(255, 255, 255, o));
  }
  _draw(canvas, sheet, over);
}

/// How far the picture [pic] reaches from where it stands, in units of its own
/// size: to the left, up, right and down. Null when there is no such picture.
Rect? townThingBox(String pic) {
  if (kCloseSheet[pic] case (_, _, final w, final h, final ax, final ay, final unit) when GlobeArt.closeUp.value != null) {
    return Rect.fromLTRB(-ax / unit, -ay / unit, (w - ax) / unit, (h - ay) / unit);
  }
  return switch (kLifeSheet[pic] ?? kDecorSheet[pic]) {
      (_, _, final w, final h, final ax, final ay) =>
      Rect.fromLTRB(-ax / kLifeUnit, -ay / kLifeUnit, (w - ax) / kLifeUnit, (h - ay) / kLifeUnit),
    null => null,
  };
}

/// Draws [find] standing at [foot], a unit [px] big. Whoever is stuck waves both
/// arms and wriggles as [time] goes by, with a "!" over their head. [seen] is
/// less than 1 in the fog (people stay solid).
void paintFind(Canvas canvas, ui.Image sheet, FindScene find, Offset foot, double px, double time, {double seen = 1}) {
  final thing = _Thing(0), over = <_Quad>[], who = find.who;
  _Quad quad(String pic) => _Quad(pic, foot, px / kLifeUnit, tint: Color.fromRGBO(255, 255, 255, seen).value);
  if (who == null) return _draw(canvas, sheet, [quad(find.pic)]);
  seen = 1;
  final beat = time + who.id.hashCode % 5;
  // A good struggle, then a breather.
  final tries = (math.sin(beat * 1.3) * 1.6 + 0.6).clamp(0.0, 1.0);
  final w = TownWalker.standing(who,
      pose: math.sin(beat * 9) * tries > 0.1 ? 'cheer_f2' : 'cheer_f3', hop: 0.05 * tries * math.sin(beat * 9).abs())
    ..seen = seen;
  thing.quads.add(quad('${find.pic}_b'));
  _person(thing, over, w, foot.translate(0, px * (switch (find.pic) { 'stuck_log' => 0.04, 'stuck_bramble' => 0.1, _ => 0.2 })), px, time, lean: 0.12 * tries * math.sin(beat * 6));
  thing.quads.add(quad('${find.pic}_f'));
  _draw(canvas, sheet, thing.quads);
  // The "!": white with a dark edge, nodding.
  final r = px * 0.2, at = foot.translate(px * 0.5, -px * (1.12 + 0.04 * math.sin(beat * 3)));
  final bubble = Path.combine(
      PathOperation.union,
      Path()..addOval(Rect.fromCircle(center: at, radius: r)),
      Path()
        ..addPolygon([at + Offset(-r * 0.75, r * 0.4), at + Offset(-r * 1.15, r * 1.35), at + Offset(0, r * 0.9)], true));
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = math.max(1.2, px * 0.035)
    ..color = WColors.ink.withOpacity(seen);
  canvas.drawPath(bubble, Paint()..color = WColors.card.withOpacity(seen));
  canvas.drawPath(bubble, ink);
  final mark = Paint()..color = const Color(0xFFE2573F).withOpacity(seen);
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: at.translate(0, -r * 0.2), width: r * 0.32, height: r * 0.85), Radius.circular(r * 0.16)),
      mark);
  canvas.drawCircle(at.translate(0, r * 0.52), r * 0.19, mark);
}

/// Something to find, big enough to see from any distance, in a soft light
/// (GlobeView); it moves unless [still].
class FindGlow extends StatefulWidget {
  const FindGlow({super.key, required this.find, required this.px, this.still = false});
  final FindScene? find;

  /// Pixels to a unit of the picture.
  final double px;
  final bool still;

  @override
  State<FindGlow> createState() => _FindGlowState();
}

class _FindGlowState extends State<FindGlow> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((now) => _time.value = now.inMicroseconds / 1e6);

  void _update() {
    final run = !widget.still && !Platform.environment.containsKey('FLUTTER_TEST');
    if (run != _ticker.isActive) run ? _ticker.start() : _ticker.stop();
  }

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(FindGlow old) {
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
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _FindGlowPainter(widget.find, widget.px, _time)));
}

class _FindGlowPainter extends CustomPainter {
  _FindGlowPainter(this.find, this.px, this.time) : super(repaint: time);
  final FindScene? find;
  final double px;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = size.center(Offset.zero), sheet = GlobeArt.loaded?.life;
    final light = Rect.fromCenter(
        center: foot.translate(0, -px * 0.3), width: size.width, height: size.width * 0.86);
    canvas.drawOval(
        light,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFF0B8).withOpacity(0.92 + 0.07 * math.sin(time.value * 2)),
            const Color(0xC8FFDF85),
            const Color(0x00FFDF85),
          ], stops: const [0, 0.55, 1]).createShader(light));
    if (find case final find? when sheet != null) paintFind(canvas, sheet, find, foot, px, time.value);
  }

  @override
  bool shouldRepaint(_FindGlowPainter old) => old.px != px || !identical(old.find, find);
}

bool _onSheet(String pic) => kLifeSheet.containsKey(pic) || kDecorSheet.containsKey(pic);

// From this size up (1 is as big as on the town's own sheet, in the screen's
// own points) a picture comes from the close-up sheet.
const _closeFrom = 0.4;

// Draws [quads] in their order, all that follow each other from one sheet in
// one go. [life] is the town's own sheet; the rest is on the decorations', and
// what is drawn large is on the close-ups', when they are here.
void _draw(Canvas canvas, ui.Image life, List<_Quad> quads) {
  final decor = GlobeArt.loaded?.decor, close = GlobeArt.closeUp.value;
  _Sheet sheetOf(_Quad q) => close != null && q.scale > _closeFrom && kCloseSheet.containsKey(q.pic)
      ? _Sheet.close
      : (kLifeSheet.containsKey(q.pic) ? _Sheet.life : _Sheet.decor);
  for (var from = 0; from < quads.length;) {
    final on = sheetOf(quads[from]);
    var to = from + 1;
    while (to < quads.length && sheetOf(quads[to]) == on) {
      to++;
    }
    final image = switch (on) { _Sheet.close => close, _Sheet.life => life, _Sheet.decor => decor };
    if (image != null) _drawFrom(canvas, image, on, quads.sublist(from, to));
    from = to;
  }
}

enum _Sheet { life, decor, close }

void _drawFrom(Canvas canvas, ui.Image sheet, _Sheet on, List<_Quad> quads) {
  final n = quads.length;
  final pos = Float32List(n * 12), tex = Float32List(n * 12), colors = Int32List(n * 6);
  for (final (i, q) in quads.indexed) {
    final double l, t, w, h, ax, ay;
    var scale = q.scale;
    if (on == _Sheet.close) {
      final double unit;
      (l, t, w, h, ax, ay, unit) = kCloseSheet[q.pic]!;
      scale *= kLifeUnit / unit;
    } else {
      (l, t, w, h, ax, ay) = (on == _Sheet.life ? kLifeSheet : kDecorSheet)[q.pic]!;
    }
    final c = math.cos(q.lean) * scale, s = math.sin(q.lean) * scale;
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

/// A decoration's picture, for the shop and its card. Shows nothing until the
/// art is loaded (and in tests, a plain flower icon).
class DecorPicture extends StatelessWidget {
  const DecorPicture(this.what, {super.key, this.trueSize = false, this.horizon});
  final String what;

  /// Small things stay smaller than big ones, instead of filling the space.
  final bool trueSize;

  /// Where the sky behind it ends, as a part of its height (null: no sky).
  final double? horizon;

  @override
  Widget build(BuildContext context) => GlobeArt.loaded == null
      ? const Center(child: Icon(Icons.local_florist_rounded, size: 40, color: WColors.grass))
      : CustomPaint(painter: _DecorPainter(what, trueSize, horizon), size: Size.infinite);
}

class _DecorPainter extends CustomPainter {
  _DecorPainter(this.what, this.trueSize, this.horizon);
  final String what;
  final bool trueSize;
  final double? horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final art = GlobeArt.loaded;
    if (art == null) return;
    // Its shadow falls to the right: the piece itself is what is centred.
    final (_, _, w, h, ax, ay) = kDecorSheet['d_$what']!;
    final wide = math.min(ax * 2, w), tallest = kDecorSheet['d_carousel']!.$4;
    var k = math.min(size.width / wide, size.height / h);
    if (trueSize) k = math.min(k, size.height / tallest * 1.7);
    final foot = Offset(size.width / 2, size.height - (size.height - h * k) / 2 - (h - ay) * k);
    void piece() => _draw(canvas, art.life, [_Quad('d_$what', foot, k)]);
    final sky = horizon;
    // Its shadow may reach past its own box.
    sky == null
        ? piece()
        : paintUnderSky(canvas, (Offset.zero & size).inflate(size.width), size.height * sky, piece);
  }

  @override
  bool shouldRepaint(_DecorPainter old) => old.what != what || old.horizon != horizon;
}

/// A building's picture for cards and the Journal, just as it stands in the
/// town. [silhouette]: a flat shape (not built yet). Shows [fallback] until the
/// art is loaded (and in tests).
class BuildingPicture extends StatelessWidget {
  const BuildingPicture(this.word, {super.key, this.silhouette, required this.fallback});

  final String word;
  final Color? silhouette;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final sheet = GlobeArt.loaded?.life;
    if (sheet == null) return fallback;
    return CustomPaint(painter: _BuildingPainter(sheet, word, silhouette), size: Size.infinite);
  }
}

class _BuildingPainter extends CustomPainter {
  _BuildingPainter(this.sheet, this.word, this.silhouette);

  final ui.Image sheet;
  final String word;
  final Color? silhouette;

  @override
  void paint(Canvas canvas, Size size) => paintBuildingPicture(canvas, size, sheet, word, silhouette: silhouette);

  @override
  bool shouldRepaint(_BuildingPainter old) => old.sheet != sheet || old.word != word || old.silhouette != silhouette;
}

/// [word]'s building, fitted into [size] at the canvas's origin.
void paintBuildingPicture(Canvas canvas, Size size, ui.Image sheet, String word, {Color? silhouette}) {
  final pic = TinyTown.picFor(word);
  final thing = _Thing(0)..quads.add(_Quad(pic, Offset.zero, 1)), over = <_Quad>[];
  _moving(thing, over, [], TinyThing.alone(pic), 0, null, Offset.zero, kLifeUnit.toDouble(), 0.4, (_) => null);
  final all = [...thing.quads, ...over];
  Rect? box;
  for (final q in all) {
    final (_, _, w, h, ax, ay) = kLifeSheet[q.pic]!;
    // (A string may hang out of the picture; a turned sail reaches as far.)
    if (q.pic == 'line') continue;
    final r = q.lean.abs() > 0.2
        ? Rect.fromCircle(center: q.foot, radius: math.max(ax, ay) * q.scale)
        : Rect.fromLTWH(q.foot.dx - ax * q.scale, q.foot.dy - ay * q.scale, w * q.scale, h * q.scale);
    box = box?.expandToInclude(r) ?? r;
  }
  final fit = applyBoxFit(BoxFit.contain, box!.size, size).destination, k = fit.width / box.width;
  final tint = silhouette;
  canvas.save();
  if (tint != null) canvas.saveLayer(Offset.zero & size, Paint()..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn));
  canvas.translate(size.width / 2, size.height / 2);
  canvas.scale(k);
  canvas.translate(-box.center.dx, -box.center.dy);
  _draw(canvas, sheet, all);
  if (tint != null) canvas.restore();
  canvas.restore();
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
  // A decoration right under the finger, the nearest to you first.
  ({int index, double z})? piece;
  for (final d in town.placed) {
    final s = standSpot(proj, size, town.place(d.at, k));
    if (s == null || piece != null && s.z > piece.z) continue;
    final kind = kDecorKinds[d.what]!, wide = math.max(22.0, s.cell * k * kind.wide), scale = s.cell * k * _unit / kLifeUnit;
    final top = kDecorSheet['d_${d.what}']!.$6 * scale;
    final rect = Rect.fromLTRB(
        s.at.dx - wide, s.at.dy - math.max(30.0, top), s.at.dx + wide, s.at.dy + math.max(8.0, s.cell * k * kind.deep * 0.6));
    if (rect.contains(p)) piece = (index: d.index, z: s.z);
  }
  if (piece != null) return StreetDecor(piece.index);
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
  if (house.isShrine) return StreetShrine(house.pic);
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
    this.finds = const [],
    this.placing,
  });

  /// The decoration you are finding a place for.
  final Placed? placing;

  final GlobeProjection proj;

  /// What is still to be found, standing on its squares.
  final List<GroundMark> finds;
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
    paintWaves(canvas, size, of.proj, of.villages, time.value);
    for (final m in of.finds) {
      final s = standSpot(of.proj, size, Offset(m.cell % kPlanetBoard + 0.5, m.cell ~/ kPlanetBoard + 0.5));
      if (s == null || s.cell < kTownAlive) continue;
      paintFind(canvas, of.sheet, m.find!, s.at, s.cell * _unit * m.find!.size, time.value, seen: m.seen ? 1 : 0.88);
    }
    paintTowns(canvas, size, of.proj, of.sheet, of.villages,
        lives: of.lives, time: time.value, highlight: of.highlight, drop: of.drop, placing: of.placing);
  }

  @override
  bool shouldRepaint(_TownPainter old) => true;
}
