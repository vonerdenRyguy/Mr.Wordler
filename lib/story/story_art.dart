import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';

// Placeholder pictures for the opening story, drawn in code until the painted
// ones are in assets/intro/ (see assets/intro/README.md). Every painter fills
// a layer box: 130% as wide as the screen and a little taller, so the scene
// can pan. x and y below are fractions of that box.

typedef StoryPaint = void Function(Canvas canvas, Size size);

/// Paints one placeholder layer. A layer never changes by itself: the story
/// moves the whole layer.
class StoryArtPainter extends CustomPainter {
  const StoryArtPainter(this.paintLayer);

  final StoryPaint paintLayer;

  @override
  void paint(Canvas canvas, Size size) => paintLayer(canvas, size);

  @override
  bool shouldRepaint(StoryArtPainter oldDelegate) => oldDelegate.paintLayer != paintLayer;
}

/// Where the Great Lantern's light is in scenes 1 and 2. The painted North
/// Peak has to keep its lantern here too, because the game draws the glow.
const kLanternAt = Offset(0.5, 0.285);

const _nightHigh = Color(0xFF0D1838);
const _nightMid = Color(0xFF1D3263);
const _nightLow = Color(0xFF45619A);
const _rock = Color(0xFF34466F);
const _rockFar = Color(0xFF2A3B68);
const _snow = Color(0xFFCBD6EE);
const _sand = Color(0xFFF3DDA4);

Paint _ink(Size s, [double w = 0.007]) => Paint()
  ..color = WColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = s.width * w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _filled(Canvas c, Size s, Path p, Color fill, {double line = 0.007}) {
  c.drawPath(p, Paint()..color = fill);
  c.drawPath(p, _ink(s, line));
}

Paint _down(Rect r, List<Color> colors, [List<double>? stops]) => Paint()
  ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops)
      .createShader(r);

void _softDisc(Canvas c, Offset at, double radius, Color color) {
  c.drawCircle(
    at,
    radius,
    Paint()
      ..shader = RadialGradient(colors: [color, color.withOpacity(0)]).createShader(Rect.fromCircle(center: at, radius: radius)),
  );
}

/// Night: a deep blue sky full of stars.
void paintNightSky(Canvas c, Size s) {
  final all = Offset.zero & s;
  c.drawRect(all, _down(all, const [_nightHigh, _nightMid, _nightLow], const [0, 0.42, 0.7]));
  final random = math.Random(7);
  for (var i = 0; i < 90; i++) {
    final at = Offset(random.nextDouble() * s.width, math.pow(random.nextDouble(), 1.4) * s.height * 0.55);
    final big = i % 11 == 0;
    final color = i % 4 == 0 ? const Color(0xFFFFE9B0) : WColors.white;
    if (big) {
      _softDisc(c, at, s.width * 0.014, color.withOpacity(0.5));
    }
    c.drawCircle(at, s.width * (big ? 0.0042 : 0.0015 + random.nextDouble() * 0.0016),
        Paint()..color = color.withOpacity(big ? 1 : 0.45 + random.nextDouble() * 0.4));
  }
}

/// North Peak far away, with the Great Lantern on top, unlit.
void paintPeak(Canvas c, Size s) {
  double x(double f) => s.width * f;
  double y(double f) => s.height * f;
  Path hill(List<Offset> points) {
    final p = Path()..moveTo(x(points.first.dx), y(points.first.dy));
    for (var i = 1; i < points.length - 1; i++) {
      final mid = Offset((points[i].dx + points[i + 1].dx) / 2, (points[i].dy + points[i + 1].dy) / 2);
      p.quadraticBezierTo(x(points[i].dx), y(points[i].dy), x(mid.dx), y(mid.dy));
    }
    p.lineTo(x(points.last.dx), y(points.last.dy));
    return p..close();
  }

  // The land either side, then the peak.
  c.drawPath(
      hill(const [Offset(0.06, 0.67), Offset(0.14, 0.55), Offset(0.24, 0.50), Offset(0.34, 0.53), Offset(0.5, 0.56), Offset(0.66, 0.51), Offset(0.77, 0.48), Offset(0.87, 0.55), Offset(0.95, 0.67)]),
      Paint()..color = _rockFar);
  final peak = Path()
    ..moveTo(x(0.2), y(0.67))
    ..quadraticBezierTo(x(0.37), y(0.55), x(0.43), y(0.41))
    ..quadraticBezierTo(x(0.46), y(0.355), x(0.5), y(0.355))
    ..quadraticBezierTo(x(0.54), y(0.355), x(0.57), y(0.41))
    ..quadraticBezierTo(x(0.63), y(0.55), x(0.8), y(0.67))
    ..close();
  c.drawPath(peak, Paint()..color = _rock);
  // Snow, in three soft drips.
  final snow = Path()
    ..moveTo(x(0.415), y(0.445))
    ..quadraticBezierTo(x(0.46), y(0.355), x(0.5), y(0.355))
    ..quadraticBezierTo(x(0.54), y(0.355), x(0.585), y(0.445))
    ..quadraticBezierTo(x(0.565), y(0.475), x(0.545), y(0.44))
    ..quadraticBezierTo(x(0.52), y(0.495), x(0.495), y(0.445))
    ..quadraticBezierTo(x(0.465), y(0.485), x(0.45), y(0.44))
    ..quadraticBezierTo(x(0.43), y(0.47), x(0.415), y(0.445))
    ..close();
  c.drawPath(snow, Paint()..color = _snow);
  c.drawPath(peak, _ink(s, 0.005));

  // The Great Lantern.
  final tower = Path()
    ..moveTo(x(0.467), y(0.372))
    ..lineTo(x(0.478), y(0.312))
    ..lineTo(x(0.522), y(0.312))
    ..lineTo(x(0.533), y(0.372))
    ..close();
  _filled(c, s, tower, const Color(0xFFE9DFC9), line: 0.005);
  for (final f in const [0.33, 0.352]) {
    c.drawLine(Offset(x(0.475), y(f)), Offset(x(0.525), y(f)), Paint()
      ..color = WColors.brick
      ..strokeWidth = s.width * 0.009);
  }
  final room = RRect.fromRectAndRadius(Rect.fromLTRB(x(0.475), y(0.262), x(0.525), y(0.308)), Radius.circular(x(0.008)));
  c.drawRRect(room, Paint()..color = const Color(0xFF4A5878));
  c.drawRRect(room, _ink(s, 0.005));
  _filled(c, s, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x(0.458), y(0.306), x(0.542), y(0.316)), Radius.circular(x(0.006)))), WColors.wood, line: 0.005);
  _filled(
      c,
      s,
      Path()
        ..moveTo(x(0.462), y(0.264))
        ..quadraticBezierTo(x(0.5), y(0.238), x(0.5), y(0.226))
        ..quadraticBezierTo(x(0.5), y(0.238), x(0.538), y(0.264))
        ..close(),
      WColors.brick,
      line: 0.005);
}

Path _swell(Size s, double top, double height, int humps) {
  final p = Path()..moveTo(0, s.height * top);
  final w = s.width / humps;
  for (var i = 0; i < humps; i++) {
    p.quadraticBezierTo(w * (i + 0.5), s.height * (top - height), w * (i + 1), s.height * top);
  }
  return p
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();
}

void _foam(Canvas c, Size s, int seed, double top, double bottom, Color color) {
  final random = math.Random(seed);
  final paint = Paint()
    ..color = color
    ..strokeWidth = s.width * 0.006
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 16; i++) {
    final at = Offset(random.nextDouble() * s.width, s.height * (top + random.nextDouble() * (bottom - top)));
    c.drawLine(at, at.translate(s.width * (0.03 + random.nextDouble() * 0.05), 0), paint);
  }
}

/// The dark sea, far out.
void paintNightSea(Canvas c, Size s) {
  final r = Rect.fromLTRB(0, s.height * 0.64, s.width, s.height);
  c.drawRect(r, _down(r, const [Color(0xFF2A4A82), Color(0xFF142A57)]));
  _foam(c, s, 3, 0.66, 0.78, const Color(0x3DAFC8F2));
}

/// The waves nearest us at night.
void paintNightWaves(Canvas c, Size s) {
  c.drawPath(_swell(s, 0.775, 0.022, 7), Paint()..color = const Color(0xFF1C3A70));
  c.drawPath(_swell(s, 0.82, 0.026, 5), Paint()..color = const Color(0xFF132C5A));
  c.drawPath(_swell(s, 0.875, 0.028, 4), Paint()..color = const Color(0xFF0C1F44));
}

/// The Hush: soft grey mist, wide enough to drift in.
void paintHush(Canvas c, Size s) {
  final random = math.Random(21);
  for (var i = 0; i < 34; i++) {
    final at = Offset(random.nextDouble() * s.width, s.height * (0.3 + random.nextDouble() * 0.42));
    final radius = s.width * (0.16 + random.nextDouble() * 0.2);
    _softDisc(c, at, radius, Color.lerp(const Color(0xFFAEB4C2), const Color(0xFF7F879B), random.nextDouble())!.withOpacity(0.55));
  }
}

/// Your small boat, seen from the side, sail up. Sits with its waterline at
/// y 0.645, middle of the box.
void paintBoat(Canvas c, Size s) {
  final u = s.width * 0.36; // the boat's length
  c.save();
  c.translate(s.width * 0.5, s.height * 0.645);
  // Mast and sail.
  c.drawLine(Offset(0, -u * 0.1), Offset(0, -u * 0.98), _ink(s, 0.017));
  final sail = Path()
    ..moveTo(u * 0.05, -u * 0.93)
    ..quadraticBezierTo(u * 0.5, -u * 0.55, u * 0.44, -u * 0.25)
    ..lineTo(u * 0.05, -u * 0.25)
    ..close();
  _filled(c, s, sail, WColors.card);
  c.save();
  c.clipPath(sail);
  c.drawRect(Rect.fromLTRB(0, -u * 0.52, u, -u * 0.4), Paint()..color = WColors.coral);
  c.restore();
  c.drawPath(sail, _ink(s));
  final jib = Path()
    ..moveTo(-u * 0.05, -u * 0.86)
    ..quadraticBezierTo(-u * 0.14, -u * 0.5, -u * 0.36, -u * 0.25)
    ..lineTo(-u * 0.05, -u * 0.25)
    ..close();
  _filled(c, s, jib, WColors.tile);
  _filled(
      c,
      s,
      Path()
        ..moveTo(0, -u * 0.98)
        ..lineTo(-u * 0.17, -u * 0.93)
        ..lineTo(0, -u * 0.88)
        ..close(),
      WColors.sun,
      line: 0.005);
  // Hull, cut off where the water starts.
  c.save();
  c.clipRect(Rect.fromLTRB(-u, -u, u, u * 0.065));
  final hull = Path()
    ..moveTo(-u * 0.56, -u * 0.2)
    ..quadraticBezierTo(-u * 0.44, u * 0.12, -u * 0.2, u * 0.13)
    ..lineTo(u * 0.24, u * 0.13)
    ..quadraticBezierTo(u * 0.46, u * 0.1, u * 0.56, -u * 0.22)
    ..quadraticBezierTo(0, -u * 0.08, -u * 0.56, -u * 0.2)
    ..close();
  _filled(c, s, hull, const Color(0xFFB0763F));
  c.save();
  c.clipPath(hull);
  for (final f in const [0.0, 0.07]) {
    c.drawPath(
        Path()
          ..moveTo(-u * 0.6, -u * 0.11 + u * f)
          ..quadraticBezierTo(0, u * 0.01 + u * f, u * 0.6, -u * 0.13 + u * f),
        Paint()
          ..color = WColors.soil
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * 0.005);
  }
  c.restore();
  c.drawPath(hull, _ink(s));
  c.restore();
  // The water it sits in.
  final foam = Path()
    ..moveTo(-u * 0.5, u * 0.07)
    ..quadraticBezierTo(-u * 0.3, u * 0.02, -u * 0.12, u * 0.07)
    ..quadraticBezierTo(u * 0.08, u * 0.12, u * 0.25, u * 0.06)
    ..quadraticBezierTo(u * 0.38, u * 0.02, u * 0.5, u * 0.07);
  c.drawPath(foam, _ink(s, 0.012)..color = const Color(0xE6E4F1FB));
  c.restore();
}

/// Sunrise: warm at the edge of the sea, blue above.
void paintDawnSky(Canvas c, Size s) {
  final all = Offset.zero & s;
  c.drawRect(
      all,
      _down(all, const [Color(0xFF7FB9E6), Color(0xFFCFE0E6), Color(0xFFFFE3AE), Color(0xFFF9B896)],
          const [0, 0.28, 0.5, 0.66]));
  void cloud(double x, double y, double w) {
    final p = Paint()..color = const Color(0xE6FFF6E0);
    final at = Offset(s.width * x, s.height * y);
    final r = s.width * w;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: r * 4, height: r), Radius.circular(r / 2)), p);
    c.drawCircle(at.translate(-r * 0.6, -r * 0.4), r * 0.75, p);
    c.drawCircle(at.translate(r * 0.5, -r * 0.6), r, p);
  }

  cloud(0.24, 0.17, 0.045);
  cloud(0.7, 0.11, 0.055);
  cloud(0.52, 0.29, 0.032);
}

/// The rising sun, with a wide warm glow. Its middle is at (0.44, 0.5).
void paintSun(Canvas c, Size s) {
  final at = Offset(s.width * 0.44, s.height * 0.5);
  _softDisc(c, at, s.width * 0.42, const Color(0xB3FFE08A));
  c.drawCircle(at, s.width * 0.085, Paint()..color = const Color(0xFFFFE08A));
  c.drawCircle(at, s.width * 0.065, Paint()..color = const Color(0xFFFFF3C4));
}

void _tree(Canvas c, Size s, double x, double y, double r) {
  final at = Offset(s.width * x, s.height * y);
  final u = s.width * r;
  c.drawLine(at, at.translate(0, -u * 1.2), Paint()
    ..color = WColors.wood
    ..strokeWidth = u * 0.4
    ..strokeCap = StrokeCap.round);
  _filled(c, s, Path()..addOval(Rect.fromCircle(center: at.translate(0, -u * 2), radius: u * 1.15)), const Color(0xFF5DAA3C), line: 0.005);
  c.drawCircle(at.translate(-u * 0.35, -u * 2.35), u * 0.4, Paint()..color = const Color(0xFF8ACD52));
}

/// The Sunny Shore, on the right, and the morning sea around it.
void paintIsland(Canvas c, Size s) {
  double x(double f) => s.width * f;
  double y(double f) => s.height * f;
  final sea = Rect.fromLTRB(0, y(0.6), s.width, s.height);
  c.drawRect(sea, _down(sea, const [Color(0xFF8CCBEB), Color(0xFF3F9FD8)]));
  // The sun's path on the water.
  for (var i = 0; i < 7; i++) {
    final w = 0.04 + i * 0.014;
    c.drawLine(Offset(x(0.44 - w), y(0.612 + i * 0.019)), Offset(x(0.44 + w), y(0.612 + i * 0.019)), Paint()
      ..color = const Color(0x99FFF3C4)
      ..strokeWidth = x(0.008)
      ..strokeCap = StrokeCap.round);
  }
  final far = Path()
    ..moveTo(x(0.55), y(0.63))
    ..quadraticBezierTo(x(0.66), y(0.46), x(0.8), y(0.45))
    ..quadraticBezierTo(x(0.95), y(0.44), x(1.02), y(0.5))
    ..lineTo(x(1.02), y(0.66))
    ..close();
  _filled(c, s, far, const Color(0xFFA6D67A), line: 0.005);
  final beach = Path()
    ..moveTo(x(0.48), y(0.655))
    ..quadraticBezierTo(x(0.62), y(0.585), x(0.8), y(0.585))
    ..lineTo(x(1.02), y(0.575))
    ..lineTo(x(1.02), y(0.78))
    ..quadraticBezierTo(x(0.8), y(0.79), x(0.68), y(0.715))
    ..quadraticBezierTo(x(0.56), y(0.68), x(0.48), y(0.655))
    ..close();
  _filled(c, s, beach, _sand, line: 0.005);
  final grass = Path()
    ..moveTo(x(0.62), y(0.612))
    ..quadraticBezierTo(x(0.74), y(0.54), x(1.02), y(0.53))
    ..lineTo(x(1.02), y(0.685))
    ..quadraticBezierTo(x(0.86), y(0.66), x(0.62), y(0.612))
    ..close();
  _filled(c, s, grass, WColors.leaf, line: 0.005);
  _tree(c, s, 0.76, 0.545, 0.026);
  _tree(c, s, 0.83, 0.585, 0.034);
  _tree(c, s, 0.69, 0.585, 0.022);
  _tree(c, s, 0.9, 0.555, 0.028);
}

/// The dock, reaching out from the beach to the middle of the picture.
void paintDock(Canvas c, Size s) {
  double x(double f) => s.width * f;
  double y(double f) => s.height * f;
  for (final f in const [0.455, 0.56, 0.665]) {
    _filled(c, s, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x(f), y(0.672), x(f + 0.026), y(0.748)), Radius.circular(x(0.008)))), WColors.soil, line: 0.005);
  }
  final deck = RRect.fromRectAndRadius(Rect.fromLTRB(x(0.43), y(0.667), x(0.78), y(0.69)), Radius.circular(x(0.008)));
  c.drawRRect(deck, Paint()..color = const Color(0xFFC08A52));
  for (var f = 0.478; f < 0.77; f += 0.048) {
    c.drawLine(Offset(x(f), y(0.669)), Offset(x(f), y(0.688)), _ink(s, 0.003));
  }
  c.drawRRect(deck, _ink(s));
}

/// Mr. W, small, waiting on the dock with his feet at (0.6, 0.668).
void paintMrWOnDock(Canvas c, Size s) => paintMrW(c, s, Offset(s.width * 0.6, s.height * 0.668), s.width * 0.125, raised: true);

/// The morning waves nearest us.
void paintDayWaves(Canvas c, Size s) {
  c.drawPath(_swell(s, 0.775, 0.02, 7), Paint()..color = const Color(0xFF3C9BD6));
  c.drawPath(_swell(s, 0.82, 0.024, 5), Paint()..color = const Color(0xFF2E86C8));
  c.drawPath(_swell(s, 0.875, 0.026, 4), Paint()..color = const Color(0xFF2472AE));
}

/// Scene 5's backdrop: a warm morning and the hills behind Mr. W.
void paintMorning(Canvas c, Size s) {
  final all = Offset.zero & s;
  c.drawRect(all, _down(all, const [Color(0xFFBFE6F7), Color(0xFFFFEBC0), Color(0xFFFBC9A4)], const [0, 0.42, 0.7]));
  final sun = Offset(s.width * 0.5, s.height * 0.44);
  final ray = Paint()..color = const Color(0x40FFF3C4);
  for (var i = 0; i < 14; i++) {
    final a = i * math.pi / 7;
    c.drawPath(
        Path()
          ..moveTo(sun.dx, sun.dy)
          ..lineTo(sun.dx + math.cos(a) * s.height, sun.dy + math.sin(a) * s.height)
          ..lineTo(sun.dx + math.cos(a + 0.2) * s.height, sun.dy + math.sin(a + 0.2) * s.height)
          ..close(),
        ray);
  }
  _softDisc(c, sun, s.width * 0.5, const Color(0xCCFFE9A8));
}

void paintMorningHills(Canvas c, Size s) {
  double x(double f) => s.width * f;
  double y(double f) => s.height * f;
  Path hill(double from, double top, double to, double base) => Path()
    ..moveTo(x(from), y(1))
    ..lineTo(x(from), y(base))
    ..quadraticBezierTo(x((from + to) / 2), y(top), x(to), y(base))
    ..lineTo(x(to), y(1))
    ..close();
  _filled(c, s, hill(-0.2, 0.5, 0.6, 0.72), const Color(0xFFA6D67A), line: 0.005);
  _filled(c, s, hill(0.42, 0.48, 1.25, 0.74), const Color(0xFF9BD46A), line: 0.005);
  _filled(c, s, hill(-0.15, 0.6, 1.15, 0.7), WColors.leaf, line: 0.005);
  _tree(c, s, 0.2, 0.645, 0.035);
  _tree(c, s, 0.82, 0.64, 0.04);
}

/// Mr. W up close, feet at (0.5, 0.71).
void paintMrWClose(Canvas c, Size s) => paintMrW(c, s, Offset(s.width * 0.5, s.height * 0.71), s.width * 0.36, raised: false);

/// His waving arm, on its own so the story can wave it round the shoulder.
void paintMrWArm(Canvas c, Size s) {
  final at = Offset(s.width * kMrWShoulder.dx, s.height * kMrWShoulder.dy);
  final u = s.width * 0.36;
  _limb(c, s, [at, at.translate(u * 0.2, -u * 0.12), at.translate(u * 0.34, -u * 0.42)], u * 0.11);
  _hand(c, s, at.translate(u * 0.35, -u * 0.5), u * 0.11);
}

/// Where scene 5's waving arm turns (its shoulder), in the layer box.
const kMrWShoulder = Offset(0.655, 0.535);

void _limb(Canvas c, Size s, List<Offset> p, double width) {
  final path = Path()
    ..moveTo(p[0].dx, p[0].dy)
    ..quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy);
  c.drawPath(path, _ink(s, (width + s.width * 0.012) / s.width));
  c.drawPath(path, _ink(s, width / s.width)..color = const Color(0xFFE0A92B));
}

void _hand(Canvas c, Size s, Offset at, double r) => _filled(c, s, Path()..addOval(Rect.fromCircle(center: at, radius: r)), WColors.card);

/// Mr. W: the gold W tile of the app's tips, with a face, arms, legs and a
/// lantern keeper's cap. [feet] is where he stands, [width] his tile's width.
void paintMrW(Canvas c, Size s, Offset feet, double width, {required bool raised}) {
  final u = width;
  final line = (0.02 * u / s.width).clamp(0.004, 0.008);
  final body = Rect.fromLTRB(feet.dx - u / 2, feet.dy - u * 1.36, feet.dx + u / 2, feet.dy - u * 0.24);
  // Legs and boots.
  for (final side in const [-1.0, 1.0]) {
    final top = Offset(feet.dx + side * u * 0.2, body.bottom - u * 0.05);
    final foot = Offset(feet.dx + side * u * 0.21, feet.dy - u * 0.06);
    _limb(c, s, [top, Offset.lerp(top, foot, 0.5)!, foot], u * 0.1);
    _filled(c, s, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: foot.translate(side * u * 0.05, 0), width: u * 0.27, height: u * 0.13), Radius.circular(u * 0.06))), WColors.soil, line: line);
  }
  // His left arm hangs; the other one waves (its own layer up close).
  _limb(c, s, [Offset(body.left + u * 0.04, body.top + u * 0.62), Offset(body.left - u * 0.2, body.top + u * 0.74), Offset(body.left - u * 0.14, body.top + u * 0.94)], u * 0.1);
  _hand(c, s, Offset(body.left - u * 0.12, body.top + u * 0.98), u * 0.095);
  if (raised) {
    final shoulder = Offset(body.right - u * 0.04, body.top + u * 0.6);
    _limb(c, s, [shoulder, shoulder.translate(u * 0.24, -u * 0.08), shoulder.translate(u * 0.3, -u * 0.42)], u * 0.1);
    _hand(c, s, shoulder.translate(u * 0.31, -u * 0.5), u * 0.1);
  }
  // The tile.
  final tile = RRect.fromRectAndRadius(body, Radius.circular(u * 0.17));
  c.drawRRect(tile.shift(Offset(0, u * 0.05)), Paint()..color = WColors.ink);
  c.drawRRect(tile, Paint()..color = WColors.sun);
  c.save();
  c.clipRRect(tile);
  c.drawRect(Rect.fromLTRB(body.left, body.bottom - u * 0.1, body.right, body.bottom), Paint()..color = const Color(0xFFE0A92B));
  c.restore();
  c.drawRRect(tile, _ink(s, line));
  // Face.
  final eyes = body.top + u * 0.3;
  for (final side in const [-1.0, 1.0]) {
    final at = Offset(feet.dx + side * u * 0.16, eyes);
    c.drawOval(Rect.fromCenter(center: at, width: u * 0.09, height: u * 0.13), Paint()..color = WColors.ink);
    c.drawCircle(at.translate(u * 0.018, -u * 0.03), u * 0.02, Paint()..color = WColors.white);
    _softDisc(c, at.translate(side * u * 0.14, u * 0.11), u * 0.09, WColors.coral);
  }
  c.drawArc(Rect.fromCenter(center: Offset(feet.dx, eyes + u * 0.07), width: u * 0.2, height: u * 0.16), 0.25, math.pi - 0.5, false, _ink(s, line));
  // His letter.
  final w = TextPainter(
    text: TextSpan(text: 'W', style: TextStyle(fontFamily: WFonts.display, fontSize: u * 0.5, color: WColors.ink, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout();
  w.paint(c, Offset(feet.dx - w.width / 2, body.bottom - u * 0.14 - w.height));
  // The cap.
  final cap = Path()
    ..moveTo(body.left + u * 0.14, body.top + u * 0.03)
    ..quadraticBezierTo(body.left + u * 0.16, body.top - u * 0.26, feet.dx, body.top - u * 0.27)
    ..quadraticBezierTo(body.right - u * 0.16, body.top - u * 0.26, body.right - u * 0.14, body.top + u * 0.03)
    ..close();
  _filled(c, s, cap, const Color(0xFF3F7FB8), line: line);
  _filled(c, s, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(body.left + u * 0.06, body.top - u * 0.03, body.right - u * 0.06, body.top + u * 0.07), Radius.circular(u * 0.05))), const Color(0xFF2B5A86), line: line);
  // A little lantern badge, for the Lantern's first keeper.
  _filled(c, s, Path()..addOval(Rect.fromCircle(center: Offset(feet.dx, body.top - u * 0.11), radius: u * 0.065)), WColors.tileGlow, line: line * 0.8);
}
