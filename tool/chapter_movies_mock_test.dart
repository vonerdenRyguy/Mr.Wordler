import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_moves.dart';
import 'package:namer_app/people/person_view.dart';
import 'package:namer_app/screens/news_painter.dart';
import 'package:namer_app/screens/say_bubble.dart';
import 'package:namer_app/story/story_art.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/village_book.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// A mock-up, not part of the game: a little movie for each new region that
// tells one story, "Where is Miss M?" (spec-49, waiting for Ryan's yes).
// Pictures to build/shots/cm-<chapter>-<shot>.png, and with
// --dart-define=CLIP=4 the frames of chapter 4 to build/shots/cmf-*.png:
//   flutter test tool/chapter_movies_mock_test.dart

const _w = 411.0, _h = 891.0, _g = 640.0;

typedef Draw = void Function(Canvas c, double t);

class Shot {
  const Shot(this.by, this.text, this.draw, {this.girl = false, this.tail = .5, this.band, this.hush = 0, this.night = false, this.person, this.lines = const [], this.linesAt = 700});

  /// Who says it.
  final String by, text;
  final bool girl;
  final double tail;

  /// The country behind them (null: painted by [draw] itself), and how much of
  /// the Hush still lies on it.
  final Band? band;
  final double hush;
  final bool night;
  final Draw draw;

  /// A Keeper who is a person: who, where, and what they do.
  final (PersonLook, double, PersonMove?)? person;

  /// Words in the game's own tiles.
  final List<String> lines;
  final double linesAt;
}

class Chapter {
  const Chapter(this.title, this.place, this.shots);
  final String title, place;
  final List<Shot> shots;
}

// ── Drawing ─────────────────────────────────────────────────────────────────

Paint ink([double w = 4]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = WColors.ink;

void fill(Canvas c, Path p, Color color, [double w = 4]) => c
  ..drawPath(p, Paint()..color = color)
  ..drawPath(p, ink(w));

Path oval(double x, double y, double w, double h) => Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

void eyes(Canvas c, double x, double y, double apart, double r, {bool shut = false, double t = 0}) {
  final blink = shut || (t % 3.2) > 3.05;
  for (final s in const [-1.0, 1.0]) {
    final at = Offset(x + s * apart, y);
    if (blink) {
      c.drawArc(Rect.fromCenter(center: at, width: r * 2, height: r * 1.4), .2, math.pi - .4, false, ink(r * .45));
    } else {
      c
        ..drawOval(Rect.fromCenter(center: at, width: r * 1.7, height: r * 2.3), Paint()..color = WColors.ink)
        ..drawCircle(at.translate(r * .3, -r * .5), r * .38, Paint()..color = Colors.white);
    }
    c.drawCircle(at.translate(s * r * 1.9, r * 2), r * 1.25, Paint()..color = WColors.coral.withOpacity(.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .5));
  }
}

void smile(Canvas c, double x, double y, double w, {bool open = false, bool sad = false}) {
  final box = Rect.fromCenter(center: Offset(x, y), width: w, height: w * .8);
  if (open) return fill(c, Path()..addArc(box, 0, math.pi)..close(), const Color(0xFF8C2F39), 3);
  sad ? c.drawArc(box.translate(0, w * .35), math.pi + .35, math.pi - .7, false, ink()) : c.drawArc(box, .3, math.pi - .6, false, ink());
}

void mrW(Canvas c, double x, double t, {double y = _g, double size = 118, bool raised = true}) =>
    paintMrW(c, const Size(_w, _h), Offset(x, y - 3 * math.sin(t * 5).abs()), size, raised: raised);

/// Miss M: Mr. W's teacher. A W standing on its head.
void missM(Canvas c, double x, double t, {double y = _g, double u = 118, bool asleep = false, double alpha = 1, bool sit = false}) {
  c.saveLayer(null, Paint()..color = Colors.white.withOpacity(alpha));
  y -= asleep ? 0 : 3 * math.sin(t * 4.4).abs();
  final body = Rect.fromLTRB(x - u / 2, y - u * 1.36, x + u / 2, y - u * .24);
  for (final s in const [-1.0, 1.0]) {
    c.drawLine(Offset(x + s * u * .2, body.bottom), Offset(x + s * u * .21, y - u * .08), ink(u * .13));
    c.drawLine(Offset(x + s * u * .2, body.bottom), Offset(x + s * u * .21, y - u * .08), Paint()..strokeWidth = u * .08..color = const Color(0xFFE0A92B));
    fill(c, oval(x + s * u * .25, y - u * .06, u * .28, u * .14), const Color(0xFF8E3B4E), 3);
    final hand = asleep ? Offset(x + s * u * .52, body.bottom - u * .1) : Offset(x + s * u * .68, body.top + u * (s > 0 ? .28 + .05 * math.sin(t * 7) : .95));
    final from = Offset(x + s * u * .48, body.top + u * .62);
    c
      ..drawLine(from, hand, ink(u * .13))
      ..drawLine(from, hand, Paint()..strokeWidth = u * .08..strokeCap = StrokeCap.round..color = const Color(0xFFE0A92B));
    fill(c, oval(hand.dx, hand.dy, u * .19, u * .19), WColors.card, 3);
  }
  final tile = RRect.fromRectAndRadius(body, Radius.circular(u * .17));
  final gold = asleep ? const Color(0xFFCBC3B4) : WColors.sun;
  c
    ..drawRRect(tile.shift(Offset(0, u * .05)), Paint()..color = WColors.ink)
    ..drawRRect(tile, Paint()..color = gold)
    ..drawRRect(tile, ink());
  final e = body.top + u * .3;
  eyes(c, x, e, u * .17, u * .055, shut: asleep, t: t + 1.3);
  if (!asleep) smile(c, x, e + u * .1, u * .2);
  // Round glasses.
  for (final s in const [-1.0, 1.0]) {
    c.drawCircle(Offset(x + s * u * .17, e), u * .13, ink(3)..color = const Color(0xFF8E3B4E));
  }
  c.drawLine(Offset(x - u * .04, e), Offset(x + u * .04, e), ink(3)..color = const Color(0xFF8E3B4E));
  final m = TextPainter(text: TextSpan(text: 'M', style: TextStyle(fontFamily: WFonts.display, fontSize: u * .5, color: WColors.ink, height: 1)), textDirection: TextDirection.ltr)..layout();
  m.paint(c, Offset(x - m.width / 2, body.bottom - u * .12 - m.height));
  // Grey hair up in a bun, with a flower.
  final hair = Path()
    ..moveTo(body.left + u * .06, body.top + u * .08)
    ..quadraticBezierTo(x - u * .4, body.top - u * .2, x, body.top - u * .2)
    ..quadraticBezierTo(x + u * .4, body.top - u * .2, body.right - u * .06, body.top + u * .08)
    ..quadraticBezierTo(x, body.top - u * .06, body.left + u * .06, body.top + u * .08)
    ..close();
  fill(c, oval(x, body.top - u * .26, u * .34, u * .28), const Color(0xFFE4DFEA), 3);
  fill(c, hair, const Color(0xFFE4DFEA), 3);
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * math.pi / 5;
    c.drawCircle(Offset(x + u * .3 + math.cos(a) * u * .06, body.top - u * .08 + math.sin(a) * u * .06), u * .05, Paint()..color = WColors.coral);
  }
  c
    ..drawCircle(Offset(x + u * .3, body.top - u * .08), u * .035, Paint()..color = Colors.white)
    ..restore();
  if (asleep) {
    for (var i = 0; i < 3; i++) {
      final k = (t * .4 + i / 3) % 1;
      word(c, 'z', Offset(x + u * (.5 + .3 * k), body.top - u * .8 * k), 20 + 18 * k, WColors.ink.withOpacity(1 - k));
    }
  }
}

void word(Canvas c, String s, Offset at, double size, Color color) {
  final p = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: WFonts.display, fontSize: size, color: color)), textDirection: TextDirection.ltr)..layout();
  p.paint(c, at - Offset(p.width / 2, p.height / 2));
}

void glow(Canvas c, Offset at, double r, [double a = .7]) => c.drawCircle(
    at, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFE9A0).withOpacity(a), const Color(0x00FFE9A0)]).createShader(Rect.fromCircle(center: at, radius: r)));

void lamp(Canvas c, Offset at, double s, double t) {
  glow(c, at.translate(0, -s * .5), s * (1.7 + .1 * math.sin(t * 3)));
  c.drawArc(Rect.fromCenter(center: at.translate(0, -s * 1.02), width: s * .62, height: s * .6), math.pi, math.pi, false, ink(5));
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at.translate(0, -s * .5), width: s * .66, height: s * .8), Radius.circular(s * .16))), const Color(0xFFFFE28A));
  fill(c, oval(at.dx, at.dy - s * .44, s * .24, s * .4), const Color(0xFFFF9A3D), 0.01);
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at.translate(0, -s * .96), width: s * .8, height: s * .16), Radius.circular(s * .06))), const Color(0xFF8E3B4E));
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at.translate(0, -s * .06), width: s * .86, height: s * .18), Radius.circular(s * .06))), const Color(0xFF8E3B4E));
}

void cow(Canvas c, double x, double t, {bool mirror = false, bool quiet = true, double s = 1}) {
  c
    ..save()
    ..translate(x, _g)
    ..scale(mirror ? -s : s, s)
    ..drawOval(const Rect.fromLTWH(-80, -10, 170, 26), Paint()..color = const Color(0x33000000));
  for (final lx in const [-52.0, -30.0, 28.0, 50.0]) {
    fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(lx - 8, -40, 17, 42), const Radius.circular(6))), Colors.white);
  }
  c.drawPath(Path()..moveTo(-74, -92)..quadraticBezierTo(-100, -70, -92 + 5 * math.sin(t * 3), -44), ink(5));
  final body = Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-76, -112, 142, 80), const Radius.circular(36)));
  fill(c, body, Colors.white);
  c
    ..save()
    ..clipPath(body)
    ..drawOval(const Rect.fromLTWH(-60, -120, 60, 46), Paint()..color = const Color(0xFF6B4A3A))
    ..drawOval(const Rect.fromLTWH(10, -84, 46, 44), Paint()..color = const Color(0xFF6B4A3A))
    ..restore()
    ..drawPath(body, ink());
  for (final s in const [-1.0, 1.0]) {
    fill(c, oval(66 + s * 34, -128, 26, 16), Colors.white, 3);
    fill(c, oval(66 + s * 16, -150, 9, 18), const Color(0xFFF1E3C4), 3);
  }
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(36, -146, 60, 68), const Radius.circular(24))), Colors.white);
  fill(c, oval(66, -88, 56, 32), const Color(0xFFF7B7BE));
  c
    ..drawCircle(const Offset(56, -90), 3, Paint()..color = WColors.ink)
    ..drawCircle(const Offset(76, -90), 3, Paint()..color = WColors.ink);
  eyes(c, 66, -118, 13, 5, t: t);
  c.restore();
}

void oak(Canvas c, double x, double t, {bool talk = false, bool sad = false}) {
  final sway = 3 * math.sin(t * .9);
  c.drawOval(Rect.fromCenter(center: Offset(x, _g + 4), width: 260, height: 40), Paint()..color = const Color(0x33000000));
  final trunk = Path()
    ..moveTo(x - 92, _g + 8)
    ..quadraticBezierTo(x - 58, _g - 40, x - 60, _g - 210)
    ..lineTo(x + 60, _g - 210)
    ..quadraticBezierTo(x + 58, _g - 40, x + 96, _g + 8)
    ..quadraticBezierTo(x + 40, _g - 12, x + 10, _g + 6)
    ..quadraticBezierTo(x - 40, _g - 14, x - 92, _g + 8)
    ..close();
  fill(c, trunk, const Color(0xFF9A6A45), 5);
  for (final (a, b, d) in const [(-34.0, -30.0, -150.0), (30.0, 34.0, -160.0)]) {
    c.drawLine(Offset(x + a, _g - 24), Offset(x + b, _g + d + 100), ink(3)..color = const Color(0xFF6E472B));
  }
  final top = Path();
  for (final (dx, dy, r) in const [(-105.0, -230.0, 62.0), (-62.0, -290.0, 70.0), (10.0, -318.0, 80.0), (78.0, -282.0, 70.0), (112.0, -224.0, 58.0), (40.0, -226.0, 60.0), (-40.0, -228.0, 62.0)]) {
    top.addOval(Rect.fromCircle(center: Offset(x + dx + sway, _g + dy), radius: r));
  }
  c
    ..drawPath(top, ink(10))
    ..drawPath(top, Paint()..color = const Color(0xFF5FA74C));
  for (final (dx, dy, r) in const [(-62.0, -306.0, 40.0), (16.0, -338.0, 48.0), (86.0, -298.0, 38.0)]) {
    c.drawCircle(Offset(x + dx + sway, _g + dy), r, Paint()..color = const Color(0xFF7CC262));
  }
  // His face: mossy brows, a knot of a nose.
  eyes(c, x, _g - 142, 25, 9, t: t);
  for (final s in const [-1.0, 1.0]) {
    c.drawLine(Offset(x + s * 40, _g - (sad ? 160 : 170)), Offset(x + s * 13, _g - (sad ? 172 : 166)), ink(9)..color = const Color(0xFF4E8A3E));
  }
  fill(c, oval(x, _g - 116, 24, 18), const Color(0xFF7E5233), 3);
  smile(c, x, _g - 92, 46, open: talk && (t * 5).floor().isEven, sad: sad);
}

void tortoise(Canvas c, double x, double t, {double s = 1}) {
  c
    ..save()
    ..translate(x, _g)
    ..scale(s)
    ..drawOval(const Rect.fromLTWH(-110, -12, 240, 34), Paint()..color = const Color(0x33000000));
  const skin = Color(0xFFB9C77A);
  for (final lx in const [-70.0, 40.0]) {
    fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(lx, -34, 38, 40), const Radius.circular(14))), skin);
  }
  final up = 4 * math.sin(t * 1.4);
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(70, -104 + up, 104, -20), const Radius.circular(16))), skin);
  fill(c, oval(100, -112 + up, 78, 66), skin);
  eyes(c, 104, -122 + up, 15, 7, t: t);
  smile(c, 106, -100 + up, 24);
  // White brows: he is very old.
  for (final s in const [-1.0, 1.0]) {
    c.drawLine(Offset(104 + s * 24, -140 + up), Offset(104 + s * 9, -145 + up), ink(7)..color = Colors.white);
  }
  final shell = Path()
    ..moveTo(-104, -28)
    ..quadraticBezierTo(-96, -150, -8, -152)
    ..quadraticBezierTo(80, -150, 86, -28)
    ..close();
  fill(c, shell, const Color(0xFF8C7A55), 5);
  c
    ..save()
    ..clipPath(shell);
  for (final (dx, dy) in const [(-62.0, -60.0), (-8.0, -78.0), (46.0, -60.0)]) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(dx, dy), width: 44, height: 40), const Radius.circular(12)), Paint()..color = const Color(0xFFA8956A));
  }
  // The moss he is called after.
  for (final (dx, dy, r) in const [(-74.0, -122.0, 26.0), (-40.0, -146.0, 30.0), (0.0, -154.0, 32.0), (40.0, -144.0, 28.0), (70.0, -118.0, 22.0)]) {
    c.drawCircle(Offset(dx, dy), r, Paint()..color = const Color(0xFF6DB055));
  }
  c
    ..restore()
    ..drawPath(shell, ink(5));
  for (final (dx, dy) in const [(-44.0, -160.0), (18.0, -168.0)]) {
    c.drawLine(Offset(dx, dy + 14), Offset(dx + 2, dy - 4), ink(3)..color = const Color(0xFF3F7A35));
    c.drawCircle(Offset(dx + 2, dy - 8), 7, Paint()..color = Colors.white);
    c.drawCircle(Offset(dx + 2, dy - 8), 3, Paint()..color = WColors.sun);
  }
  c.restore();
}

/// The ruins: broken walls whose stones have letters on them.
void stones(Canvas c, double x, List<String> rows, {double s = 40, double t = 0, Set<String> lit = const {}}) {
  for (final (r, row) in rows.indexed) {
    for (final (i, l) in row.split('').indexed) {
      if (l == ' ') continue;
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(x + i * s + (r.isOdd ? 4 : 0), _g - (rows.length - r) * s + 6, s - 3, s - 3), const Radius.circular(6));
      final on = lit.contains(l);
      if (on) glow(c, box.center, s * 1.1, .8);
      c
        ..drawRRect(box, Paint()..color = on ? const Color(0xFFFFE28A) : Color.lerp(const Color(0xFFB9B4A6), const Color(0xFFA29C8C), ((i * 7 + r * 3) % 5) / 5)!)
        ..drawRRect(box, ink(3));
      if (l != '.') word(c, l, box.center, s * .55, on ? WColors.ink : const Color(0xFF7C7668));
    }
  }
}

/// Echo: a mountain with a face.
void mountain(Canvas c, double x, double t, {bool talk = false}) {
  final p = Path()
    ..moveTo(x - 190, _g + 6)
    ..lineTo(x - 96, _g - 170)
    ..lineTo(x - 66, _g - 156)
    ..lineTo(x, _g - 300)
    ..lineTo(x + 74, _g - 168)
    ..lineTo(x + 100, _g - 184)
    ..lineTo(x + 190, _g + 6)
    ..close();
  fill(c, p, const Color(0xFF8FA3C4), 5);
  c
    ..save()
    ..clipPath(p)
    ..drawPath(Path()..moveTo(x, _g - 300)..lineTo(x + 190, _g + 6)..lineTo(x + 30, _g + 6)..lineTo(x + 44, _g - 120)..close(), Paint()..color = const Color(0x22304060))
    ..restore();
  final snow = Path()
    ..moveTo(x, _g - 300)
    ..lineTo(x + 47, _g - 216)
    ..lineTo(x + 24, _g - 232)
    ..lineTo(x + 6, _g - 206)
    ..lineTo(x - 16, _g - 230)
    ..lineTo(x - 39, _g - 212)
    ..close();
  fill(c, snow, Colors.white);
  eyes(c, x, _g - 140, 34, 11, t: t);
  smile(c, x, _g - 98, 54, open: talk);
}

void cloudFolk(Canvas c, double x, double y, double t, {double s = 1, bool talk = false}) {
  c
    ..save()
    ..translate(x, y + 6 * math.sin(t * 1.6))
    ..scale(s);
  final p = Path();
  for (final (dx, dy, r) in const [(-84.0, 8.0, 40.0), (-46.0, -26.0, 52.0), (10.0, -42.0, 62.0), (64.0, -18.0, 48.0), (94.0, 12.0, 36.0), (0.0, 12.0, 46.0), (-40.0, 16.0, 38.0), (46.0, 16.0, 38.0)]) {
    p.addOval(Rect.fromCircle(center: Offset(dx, dy), radius: r));
  }
  c
    ..drawPath(p, ink(9))
    ..drawPath(p, Paint()..color = Colors.white);
  c
    ..save()
    ..clipPath(p)
    ..drawOval(const Rect.fromLTWH(-130, 22, 270, 60), Paint()..color = const Color(0xFFE2DBFA))
    ..restore();
  eyes(c, 6, -20, 24, 9, t: t);
  smile(c, 6, 4, 32, open: talk && (t * 5).floor().isEven);
  c.restore();
}

/// A sheet of old paper with what [draw] puts on it.
void paper(Canvas c, Rect box, double tilt, void Function(Canvas c, Size s) draw) {
  c
    ..save()
    ..translate(box.center.dx, box.center.dy)
    ..rotate(tilt)
    ..translate(-box.width / 2, -box.height / 2);
  final r = RRect.fromRectAndRadius(Offset.zero & box.size, const Radius.circular(10));
  c
    ..drawRRect(r.shift(const Offset(0, 6)), Paint()..color = const Color(0x55000000))
    ..drawRRect(r, Paint()..color = const Color(0xFFF7E7C1))
    ..drawRRect(r, ink());
  draw(c, box.size);
  c.restore();
}

void map(Canvas c, Size s) {
  final way = Path()
    ..moveTo(s.width * .16, s.height * .88)
    ..quadraticBezierTo(s.width * .9, s.height * .8, s.width * .56, s.height * .56)
    ..quadraticBezierTo(s.width * .1, s.height * .42, s.width * .6, s.height * .2);
  for (final m in way.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += 15) {
      c.drawPath(m.extractPath(d, d + 8), ink(4)..color = const Color(0xFFC8372D));
    }
  }
  word(c, 'MEADOW', Offset(s.width * .38, s.height * .78), 20, const Color(0xFF4E8A3E));
  word(c, 'WOODS', Offset(s.width * .74, s.height * .64), 20, const Color(0xFF2F6B43));
  word(c, 'RIVER', Offset(s.width * .26, s.height * .48), 20, const Color(0xFF23669E));
  word(c, 'RUINS', Offset(s.width * .66, s.height * .12), 24, const Color(0xFFC8372D));
  c.drawCircle(Offset(s.width * .16, s.height * .88), 7, Paint()..color = const Color(0xFFC8372D));
}

/// The top of the planet at night, with the Great Lantern.
void peak(Canvas c, double t, {double lit = 0, int panes = 0}) {
  const s = Size(_w, _h);
  paintNightSky(c, s);
  c
    ..save()
    ..translate(0, 130);
  paintPeak(c, s);
  c.restore();
  final at = Offset(kLanternAt.dx * _w, kLanternAt.dy * _h + 130);
  if (lit == 0) glow(c, at, 60, .25);
  if (lit > 0) {
    glow(c, at, 420 * lit, .95 * lit);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + t * .12;
      c.drawPath(
          Path()
            ..moveTo(at.dx, at.dy)
            ..lineTo(at.dx + 900 * math.cos(a - .07), at.dy + 900 * math.sin(a - .07))
            ..lineTo(at.dx + 900 * math.cos(a + .07), at.dy + 900 * math.sin(a + .07))
            ..close(),
          Paint()..color = const Color(0xFFFFE9A0).withOpacity(.16 * lit));
    }
  }
}

/// The Lantern up close, a window for everyone.
void bigLantern(Canvas c, double t, List<(String, Color, bool)> people, {double y = 566, double s = 1}) {
  const x = _w / 2;
  c
    ..save()
    ..translate(x, y)
    ..scale(s)
    ..translate(-x, -y);
  if (people.any((p) => p.$3)) glow(c, Offset(x, y - 120), 260 + 8 * math.sin(t * 3), .8);
  fill(c, Path()..moveTo(x - 118, y - 220)..lineTo(x, y - 292)..lineTo(x + 118, y - 220)..close(), const Color(0xFFB5763C), 5);
  fill(c, oval(x, y - 298, 26, 26), WColors.sun);
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - 104, y - 222, x + 104, y), const Radius.circular(12))), const Color(0xFF6E472B), 5);
  final wide = 196 / people.length;
  for (final (i, (name, color, on)) in people.indexed) {
    final pane = RRect.fromRectAndRadius(Rect.fromLTWH(x - 98 + i * wide + 4, y - 210, wide - 8, 198), const Radius.circular(9));
    c.drawRRect(pane, Paint()..color = on ? const Color(0xFFFFE28A) : const Color(0xFF39435E));
    if (on) glow(c, pane.center, 60, .9);
    c.drawRRect(pane, ink());
    fill(c, oval(pane.center.dx, pane.top + 36, 34, 34), color, 3);
    word(c, name, Offset(pane.center.dx, pane.top + 36), 20, Colors.white);
  }
  fill(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - 122, y - 4, x + 122, y + 26), const Radius.circular(8))), const Color(0xFFB5763C), 5);
  c.restore();
}

// ── The story ───────────────────────────────────────────────────────────────

final bess = PersonLook.parse('1,sidebraid,5,kind,none,overalls,0,straw,2,none,g,2')!;
final wren = PersonLook.parse('4,curls,0,grin,none,captain,5,cap,5,none,g,0')!;
const _names = [('A', Color(0xFFE8604C), true), ('B', Color(0xFF3F7FB8), true), ('C', Color(0xFF5FA74C), false), ('D', Color(0xFF8A63C9), false)];

final chapters = <Chapter>[
  Chapter('Chapter 1', 'Sunny Shore', [
    Shot('Mr. W', 'My teacher, Miss M, went up to light the Lantern again.', (c, t) {
      const s = Size(_w, _h);
      paintMorning(c, s);
      paintMorningHills(c, s);
      mrW(c, 120, t, y: 770, size: 130);
      paper(c, const Rect.fromLTWH(196, 400, 180, 214), .06, (c, z) {
        c.save();
        c.clipRect(Rect.fromLTWH(12, 12, z.width - 24, z.height - 48));
        c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFFBFE6F7));
        c.restore();
        missM(c, z.width / 2, 0, y: z.height - 40, u: 84);
        word(c, 'Miss M', Offset(z.width / 2, z.height - 18), 20, WColors.ink);
      });
    }, tail: .28),
    Shot('Mr. W', 'She never came back. Will you help me find her?', (c, t) {
      const s = Size(_w, _h);
      paintMorning(c, s);
      paintMorningHills(c, s);
      mrW(c, _w / 2, t, y: 760, size: 190);
    }),
  ]),
  Chapter('Chapter 2', 'The Meadow', [
    Shot('Bess', 'When the Hush came, even the cows went quiet.', (c, t) {
      cow(c, 312, t, mirror: true, s: .92);
    }, girl: true, tail: .24, band: Band.meadow, hush: .75, person: (bess, .25, null)),
    Shot('Bess', 'Miss M slept here that night. She left her lamp!', (c, t) => lamp(c, const Offset(286, _g), 104, t),
        girl: true, tail: .27, band: Band.meadow, hush: .3, person: (bess, .28, PersonMove.wave)),
    Shot('Mr. W', 'It is still warm! She went into the woods.', (c, t) {
      cow(c, 306, t, s: .8);
      lamp(c, const Offset(196, _g - 58), 62, t);
      mrW(c, 112, t);
    }, tail: .28, band: Band.meadow),
  ]),
  Chapter('Chapter 3', 'Whisper Woods', [
    Shot('Hollow Oak', 'I am very old. I remember every word said under me.', (c, t) => oak(c, _w / 2, t, talk: true), band: Band.whisperWoods, hush: .75),
    Shot('Hollow Oak', 'Miss M asked me, "Why did it go so quiet?"', (c, t) {
      oak(c, 262, t);
      missM(c, 88, t, alpha: .5, u: 100);
    }, tail: .64, band: Band.whisperWoods, hush: .4),
    Shot('Hollow Oak', 'I told her. People stopped talking to each other.', (c, t) {
      oak(c, 262, t, sad: true);
      mrW(c, 82, t, size: 96, raised: false);
    }, tail: .64, band: Band.whisperWoods, hush: .1),
  ]),
  Chapter('Chapter 4', 'Ribbon River', [
    Shot('Wren', 'I rowed Miss M over the river. She was in a hurry!', (c, t) {
      paintTownThing(c, 'canoe', Offset(292, _g - 6 + 3 * math.sin(t * 2)), 128);
    }, girl: true, tail: .25, band: Band.ribbonRiver, hush: .7, person: (wren, .26, PersonMove.wave)),
    Shot('Wren', 'She dropped her map. Look, it is made of words!', (c, t) {
      paper(c, const Rect.fromLTWH(176, 392, 208, 236), .05 + .02 * math.sin(t * 2), map);
    }, girl: true, tail: .2, band: Band.ribbonRiver, hush: .3, person: (wren, .2, null)),
    Shot('Mr. W', 'It goes up to the old ruins. Come on!', (c, t) {
      paper(c, const Rect.fromLTWH(206, 452, 150, 172), .1, (c, s) => c..save()..scale(.72)..drawColor(Colors.transparent, BlendMode.dst)..restore());
      c.save();
      c.translate(206 + 12, 452 + 4);
      c.rotate(.1);
      c.scale(.72);
      map(c, const Size(208, 236));
      c.restore();
      mrW(c, 112, t);
    }, tail: .28, band: Band.ribbonRiver),
  ]),
  Chapter('Chapter 5', 'Ruin Hills', [
    Shot('Mossback', 'This was a library. Everyone ran away. I am slow, so I stayed.', (c, t) {
      stones(c, 236, const ['..  ', '... ', '....'], s: 44);
      tortoise(c, 120, t, s: .95);
    }, tail: .5, band: Band.ruinHills, hush: .75),
    Shot('Mossback', 'Miss M read every stone. Then she found the secret.', (c, t) {
      stones(c, 26, const [' ...    ', '......  ', '........'], s: 45);
      missM(c, 104, t, alpha: .5, u: 92, y: _g + 40);
      c.save();
      c.translate(0, 46);
      tortoise(c, 262, t, s: .8);
      c.restore();
    }, tail: .82, band: Band.ruinHills, hush: .35),
    Shot('Mossback', 'The Lantern burns on the words we say to', (c, t) {
      tortoise(c, 180, t);
    }, tail: .66, band: Band.ruinHills, lines: const ['EACH', 'OTHER'], linesAt: 300),
  ]),
  Chapter('Chapter 6', 'Echo Mountains', [
    Shot('Echo', 'Hello! Hello! I keep every voice. Want to hear hers?', (c, t) => mountain(c, _w / 2, t, talk: true), band: Band.echoMountains, hush: .7),
    Shot('Miss M\'s voice', 'I can\'t light it alone.', (c, t) {
      mountain(c, _w / 2, t, talk: true);
      for (final (i, (x, y, z)) in const [(300.0, 352.0, 40.0), (92.0, 400.0, 32.0), (330.0, 440.0, 25.0), (60.0, 470.0, 19.0)].indexed) {
        final a = 1 - i * .2;
        for (final d in const [Offset(-2, 0), Offset(2, 0), Offset(0, 2), Offset(0, -2)]) {
          word(c, 'alone', Offset(x, y + 4 * math.sin(t * 2 + i)) + d, z, WColors.ink.withOpacity(a));
        }
        word(c, 'alone', Offset(x, y + 4 * math.sin(t * 2 + i)), z, WColors.sun.withOpacity(a));
      }
    }, girl: true, band: Band.echoMountains, hush: .35),
    Shot('Mr. W', 'That is her! She is still up there. Hurry!', (c, t) {
      mountain(c, 280, t);
      mrW(c, 92, t);
    }, tail: .24, band: Band.echoMountains),
  ]),
  Chapter('Chapter 7', 'Cloud Cap', [
    Shot('Nimbus', 'Words that nobody says float up to me. I have so many.', (c, t) {
      cloudFolk(c, _w / 2, 500, t, talk: true, s: 1.1);
      for (final (i, (s, x, y)) in const [('SORRY', 78.0, 372.0), ('THANKS', 320.0, 366.0), ('HELLO', 88.0, 628.0), ('I MISS YOU', 296.0, 622.0)].indexed) {
        word(c, s, Offset(x, y + 6 * math.sin(t * 1.4 + i)), 25, const Color(0xFF7C74A8));
      }
    }, band: Band.cloudCap, hush: .7),
    Shot('Nimbus', 'Miss M is here. She talked all alone until she had no words left.', (c, t) {
      cloudFolk(c, 290, 440, t, s: .74);
      missM(c, 160, t, asleep: true, u: 140);
    }, tail: .7, band: Band.cloudCap, hush: .85),
    Shot('Miss M', 'Hello, W! You took your time.', (c, t) {
      glow(c, const Offset(270, 560), 190);
      missM(c, 280, t, u: 140);
      mrW(c, 104, t);
      for (var i = 0; i < 26; i++) {
        final x = (i * 71 % 411).toDouble(), y = (i * 97 + t * 120) % 520 + 220;
        c.drawCircle(Offset(x, y), 5, Paint()..color = [WColors.coral, WColors.sun, const Color(0xFF6FB8F0), const Color(0xFF8BD66A)][i % 4]);
      }
    }, girl: true, tail: .68, band: Band.cloudCap),
  ]),
  Chapter('Chapter 8', 'North Peak', [
    Shot('Miss M', 'I tried to light it all alone. That was my mistake.', (c, t) {
      peak(c, t);
      missM(c, 96, t, y: 800, u: 112);
      mrW(c, 318, t, y: 800, size: 104);
    }, girl: true, tail: .24, night: true),
    Shot('Miss M', 'It needs a word from each of us. Everyone has a window!', (c, t) {
      paintNightSky(c, const Size(_w, _h));
      bigLantern(c, t, _names, y: 640);
      missM(c, 66, t, y: 800, u: 90);
      mrW(c, 344, t, y: 800, size: 90);
    }, girl: true, tail: .16, night: true),
    Shot('Mr. W', 'Light yours. Then we wait for the others.', (c, t) {
      paintNightSky(c, const Size(_w, _h));
      bigLantern(c, t, [for (final (i, n) in _names.indexed) (n.$1, n.$2, i == 0)], y: 640);
      mrW(c, 344, t, y: 800, size: 90);
    }, tail: .84, night: true),
  ]),
  Chapter('The end', 'When every window is lit', [
    Shot('Miss M', 'Look! The words are coming home.', (c, t) {
      peak(c, t, lit: 1);
      for (final (i, l) in 'HELLOTHANKS'.split('').indexed) {
        // Two strings of letters flying in from both sides.
        final left = i < 5, k = left ? i : i - 5;
        word(c, l, left ? Offset(36 + k * 30, 540 - k * 24 + 6 * math.sin(t * 2 + k)) : Offset(246 + k * 28, 430 + k * 24 + 6 * math.sin(t * 2 + k)), 34, WColors.sun);
      }
      missM(c, 280, t, y: 790, u: 110);
      mrW(c, 130, t, y: 790, size: 110);
    }, girl: true, tail: .68, night: true),
    Shot('Miss M', 'The Hush is gone. Now keep talking to each other!', (c, t) {
      cow(c, 352, t, mirror: true, s: .55);
      c.save();
      c.translate(0, 34);
      tortoise(c, 76, t, s: .56);
      c.restore();
      missM(c, 262, t, u: 88, y: _g + 60);
      mrW(c, 156, t, size: 88, y: _g + 60);
      cloudFolk(c, 300, 392, t, s: .5);
    }, girl: true, tail: .6, band: Band.meadow),
  ]),
];

// ── The screen ──────────────────────────────────────────────────────────────

class _Scene extends CustomPainter {
  _Scene(this.shot, this.t, {this.front = false});
  final Shot shot;
  final double t;

  /// Only the Hush, over a Keeper who is a person.
  final bool front;

  @override
  void paint(Canvas c, Size size) {
    if (front) {
      if (shot.hush == 0) return;
      for (final (i, (x, y, r)) in const [(-10.0, 700.0, 80.0), (90.0, 740.0, 70.0), (200.0, 720.0, 76.0), (310.0, 744.0, 72.0), (410.0, 700.0, 84.0), (-20.0, 470.0, 54.0), (430.0, 420.0, 60.0)].indexed) {
        c.drawCircle(Offset(x + 10 * math.sin(t * .6 + i), y + 60 * (1 - shot.hush)), r,
            Paint()..color = const Color(0xFFD5D9E6).withOpacity((shot.hush * .85).clamp(0, 1))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
      }
      return;
    }
    if (shot.band case final band?) {
      NewsPainter(NewsCast(band: band, actors: const [], speakerX: .5), AlwaysStoppedAnimation(t / 60), low: _h - _g).paint(c, size);
    }
    shot.draw(c, t);
  }

  @override
  bool shouldRepaint(_Scene old) => true;
}

// The Hush takes the colour out of things.
ColorFilter _grey(double k) {
  final s = 1 - k * .85, r = .2126 * (1 - s), g = .7152 * (1 - s), b = .0722 * (1 - s), up = 26 * k;
  return ColorFilter.matrix([r + s, g, b, 0, up, r, g + s, b, 0, up, r, g, b + s, 0, up + 4 * k, 0, 0, 0, 1, 0]);
}

Widget screen(Chapter chapter, int at, double t) {
  final shot = chapter.shots[at];
  Widget tiles(String word) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final (i, l) in word.split('').indexed)
          Padding(
            padding: const EdgeInsets.all(2),
            child: Opacity(
              opacity: ((t - .6 - i * .1) * 8).clamp(0.0, 1.0),
              child: SizedBox(width: 60, height: 60, child: LetterTile(letter: l, isBoard: true)),
            ),
          ),
      ]);
  final speaker = Villager(id: 'x', name: shot.by, cell: 1, girl: shot.girl);
  Widget scene = Stack(fit: StackFit.expand, children: [
    CustomPaint(painter: _Scene(shot, t)),
    if (shot.person case (final look, final x, final doing))
      Positioned(
        left: _w * x - PersonFigure.footFor(232).dx,
        top: _g - PersonFigure.footFor(232).dy,
        child: PersonFigure(look: look, letter: '', height: 232, time: t, doing: doing),
      ),
  ]);
  if (shot.hush > 0) scene = ColorFiltered(colorFilter: _grey(shot.hush), child: scene);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildWordlerTheme(),
    home: Material(
      child: Stack(fit: StackFit.expand, children: [
        scene,
        CustomPaint(painter: _Scene(shot, t, front: true)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 34, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (var i = 0; i < chapter.shots.length; i++)
                Expanded(
                  child: Container(
                    height: 10,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                        color: i <= at ? WColors.sun : Colors.white.withOpacity(.8),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: WColors.ink, width: 1.5)),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: 2)),
                child: Text('Skip', style: WText.button.copyWith(fontSize: 16, color: WColors.ink)),
              ),
            ]),
            const SizedBox(height: 8),
            if (at == 0)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  decoration: BoxDecoration(color: WColors.sun, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: 2.5)),
                  child: Text('${chapter.title}: ${chapter.place}', style: WText.heading.copyWith(fontSize: 19)),
                ),
              ),
            Transform.scale(
              scale: .6 + .4 * Curves.easeOutBack.transform((t / .4).clamp(0.0, 1.0)),
              alignment: Alignment(shot.tail * 2 - 1, 1),
              child: SayBubble(by: speaker, text: shot.text, tail: shot.tail, onSpeak: () {}),
            ),
          ]),
        ),
        if (shot.lines.isNotEmpty) Positioned(left: 0, right: 0, top: shot.linesAt, child: Column(children: [for (final l in shot.lines) tiles(l)])),
        Positioned(
          left: 0,
          right: 0,
          bottom: 40,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
              decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: WColors.ink, width: 2)),
              child: Text(at == chapter.shots.length - 1 ? 'Let\'s go!' : 'Tap to go on', style: WText.button.copyWith(color: WColors.ink)),
            ),
          ),
        ),
      ]),
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    PeopleArt.enabled = true;
  });
  testWidgets('chapter movies', (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey();
    Future<void> shoot(Chapter chapter, int at, double t, String name, double ratio, {bool settle = false}) async {
      for (var i = 0; i < (settle ? 6 : 1); i++) {
        await tester.pumpWidget(RepaintBoundary(key: key, child: screen(chapter, at, t + i * .0001)));
        if (settle) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    for (final (n, chapter) in chapters.indexed) {
      for (var i = 0; i < chapter.shots.length; i++) {
        await shoot(chapter, i, 2.2, 'cm-${n + 1}-${i + 1}', 1.5, settle: chapter.shots[i].person != null);
      }
    }
    const clip = String.fromEnvironment('CLIP');
    var n = 0;
    for (final which in clip.split(',').where((s) => s.isNotEmpty)) {
      final chapter = chapters[int.parse(which) - 1];
      for (var i = 0; i < chapter.shots.length; i++) {
        for (var t = 0.0; t < 3.8; t += 1 / 15) {
          await shoot(chapter, i, t, 'cmf-${'${n++}'.padLeft(4, '0')}', 1);
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 9)));
}
