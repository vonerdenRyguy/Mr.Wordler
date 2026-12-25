import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'planet.dart';

// What the roads on the planet are paved with (Ryan, 2026-12-25: they looked
// plain, "maybe use the letters that made those roads"). Every square of a
// road is a stepping stone with the letter that made it, and each region has
// its own: driftwood on the Shore, garden stones in the Meadow, slices of log
// in the Woods, river pebbles, old blocks in the Hills, frosty slate up the
// Mountains and puffs of cloud on the Cloud Cap. All of it is one picture,
// drawn once, so a whole town's roads are two draw calls.

/// How the roads look. Only the first is used in the game; the others are for
/// comparing (tool/road_shots_test.dart).
enum RoadLook { regionLetters, regionPlain, letterStones, dirt }

RoadLook roadLook = RoadLook.regionLetters;

const double kStoneCell = 88;
const _bands = [
  Band.sunnyShore,
  Band.meadow,
  Band.whisperWoods,
  Band.ribbonRiver,
  Band.ruinHills,
  Band.echoMountains,
  Band.cloudCap,
];

int _rowOf(Band band) {
  if (roadLook == RoadLook.letterStones) return 1;
  final i = _bands.indexOf(band);
  return i < 0 ? (band == Band.deep ? 0 : 6) : i;
}

/// The ground under the stones: a soft glow, the edge, the side and the top.
List<Color> roadColors(Band band) => switch (roadLook == RoadLook.letterStones || roadLook == RoadLook.dirt ? 1 : _rowOf(band)) {
      0 => const [Color(0x2EF3E3B0), Color(0xFFCDAA6C), Color(0xFFE2C48A), Color(0xFFEBD3A0)],
      1 => const [Color(0x2EE8D68A), Color(0xFFBFA563), Color(0xFFDCB57A), Color(0xFFE9CB96)],
      2 => const [Color(0x2E9CC26A), Color(0xFF5F6B35), Color(0xFF8D7447), Color(0xFFA88A58)],
      3 => const [Color(0x2ECFE3D0), Color(0xFF9E9478), Color(0xFFC6BA9A), Color(0xFFD8CEB2)],
      4 => const [Color(0x2EEAD9A0), Color(0xFFA5844E), Color(0xFFC7A56C), Color(0xFFD8BA84)],
      5 => const [Color(0x2ED9D6EE), Color(0xFF726D86), Color(0xFF9590A8), Color(0xFFABA7BC)],
      _ => const [Color(0x40FFFFFF), Color(0xFFAFC2E2), Color(0xFFD3E0F3), Color(0xFFE6EEFA)],
    };

/// Where [band]'s stone is on [roadSheet]; [letter] for the letter alone.
Rect stoneRect(Band band, {String? letter, int n = 0}) {
  final col = letter == null ? n % 3 : 3 + (letter.codeUnitAt(0) - 65).clamp(0, 25);
  return Rect.fromLTWH(col * kStoneCell, _rowOf(band) * kStoneCell, kStoneCell, kStoneCell);
}

ui.Image? _sheet;
ui.Image roadSheet() => _sheet ??= _draw();

ui.Image _draw() {
  final rec = ui.PictureRecorder(), canvas = Canvas(rec);
  for (var row = 0; row < _bands.length; row++) {
    for (var n = 0; n < 3; n++) {
      canvas.save();
      canvas.translate(n * kStoneCell, row * kStoneCell);
      canvas.clipRect(const Rect.fromLTWH(0, 0, kStoneCell, kStoneCell));
      _stone(canvas, row, n);
      canvas.restore();
    }
    // Carved: a light lip under a dark letter.
    final ink = const [
      Color(0xFF5B4128), Color(0xFF5E4A33), Color(0xFF4A2F18), Color(0xFF33505A), //
      Color(0xFF57401F), Color(0xFF332F47), Color(0xFFB07A12),
    ][row];
    for (var i = 0; i < 26; i++) {
      for (final (dy, color) in [(2.4, const Color(0x99FFFFFF)), (0.0, ink)]) {
        final tp = TextPainter(
          text: TextSpan(
              text: String.fromCharCode(65 + i),
              style: TextStyle(fontFamily: 'LilitaOne', fontSize: 50, height: 1, color: color)),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
        )..layout();
        tp.paint(canvas,
            Offset((3.5 + i) * kStoneCell - tp.width / 2, (row + .5) * kStoneCell - tp.height / 2 - 1 + dy));
        tp.dispose();
      }
    }
  }
  return rec.endRecording().toImageSync((29 * kStoneCell).round(), (_bands.length * kStoneCell).round());
}

// A lumpy round shape in the middle of a cell.
Path _lump(math.Random r, double rx, double ry, {int points = 9, double rough = .08, double power = 1}) {
  const c = kStoneCell / 2;
  final pts = [
    for (var i = 0; i < points; i++)
      () {
        final a = i * 2 * math.pi / points, k = 1 - r.nextDouble() * rough;
        double sq(double v) => v.sign * math.pow(v.abs(), power).toDouble();
        return Offset(c + sq(math.cos(a)) * rx * k, c + sq(math.sin(a)) * ry * k);
      }(),
  ];
  Offset mid(int i) => (pts[i % points] + pts[(i + 1) % points]) / 2;
  final path = Path()..moveTo(mid(0).dx, mid(0).dy);
  for (var i = 1; i <= points; i++) {
    path.quadraticBezierTo(pts[i % points].dx, pts[i % points].dy, mid(i).dx, mid(i).dy);
  }
  return path..close();
}

void _stone(Canvas canvas, int row, int n) {
  final r = math.Random(row * 31 + n);
  const c = kStoneCell / 2;
  Paint fill(int color) => Paint()..color = Color(color);
  Paint line(int color, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = Color(color);
  // A stone: its shadow, its side, its top and the light on it.
  void stone(Path p, int side, int top, int light, {double thick = 6}) {
    canvas.drawPath(p.shift(Offset(0, thick + 2)), fill(0x33000000));
    canvas.drawPath(p.shift(Offset(0, thick / 2)), fill(side));
    canvas.drawPath(p.shift(Offset(0, -thick / 2)), fill(top));
    canvas.save();
    canvas.clipPath(p.shift(Offset(0, -thick / 2)));
    canvas.drawPath(p.shift(Offset(0, -thick / 2 + 1.5)), line(light, 5));
    canvas.restore();
  }

  switch (row) {
    case 0: // Driftwood boards.
      for (var i = 0; i < 3; i++) {
        final y = 11.0 + i * 22, x = 5 + r.nextDouble() * 5, end = kStoneCell - 5 - r.nextDouble() * 5;
        final board = RRect.fromLTRBR(x, y, end, y + 20, const Radius.circular(5));
        canvas.drawRRect(board.shift(const Offset(0, 4)), fill(0x55573C1E));
        canvas.drawRRect(board, fill([0xFFDDBF8E, 0xFFE6CB9C, 0xFFD5B682][(i + n) % 3]));
        canvas.drawLine(Offset(x + 6, y + 3), Offset(end - 6, y + 3), line(0x77FFFFFF, 2));
        canvas.drawLine(Offset(x + 12 + n * 6, y + 13), Offset(end - 20 - n * 5, y + 13), line(0x449A7445, 2));
        for (final nail in [x + 6, end - 6]) {
          canvas.drawCircle(Offset(nail, y + 10), 2, fill(0xFF9A7445));
        }
      }
    case 1: // Garden stones with daisies.
      stone(_lump(r, 37, 35, power: .62), 0xFFB79E76, 0xFFF1E4C8, 0x99FFFFFF);
      if (n > 0) {
        final at = n == 1 ? const Offset(12, 70) : const Offset(75, 15);
        for (final (dx, dy, k) in [(0.0, 0.0, 1.0), (n == 1 ? 11.0 : -11.0, 5.0, .75)]) {
          final p = at + Offset(dx, dy);
          for (var i = 0; i < 6; i++) {
            canvas.drawCircle(p + Offset.fromDirection(i * math.pi / 3, 4.2 * k), 3 * k, fill(0xFFFFFFFF));
          }
          canvas.drawCircle(p, 2.8 * k, fill(0xFFFFC93C));
        }
      }
    case 2: // A slice of log, with its rings and a little moss.
      final log = _lump(r, 38, 36, rough: .05);
      stone(log, 0xFF5E3F22, 0xFF7D5630, 0x33FFFFFF, thick: 9);
      for (final (k, color) in const [(.86, 0xFFE3BE86), (.66, 0xFFD5AB70), (.61, 0xFFE3BE86), (.4, 0xFFD5AB70), (.35, 0xFFE3BE86)]) {
        canvas.save();
        canvas.translate(c, c - 4.5);
        canvas.scale(k);
        canvas.translate(-c, -c);
        canvas.drawPath(log, fill(color));
        canvas.restore();
      }
      if (n < 2) {
        final m = n == 0 ? const Offset(14, 64) : const Offset(72, 62);
        canvas.drawOval(Rect.fromCenter(center: m, width: 24, height: 15), fill(0xFF5E8F35));
        canvas.drawOval(Rect.fromCenter(center: m.translate(-2, -3), width: 15, height: 8), fill(0xFF86B84B));
      }
    case 3: // A smooth river stone among pebbles.
      for (final (x, y, s, color) in [
        (10.0, 14.0, 9.0, 0xFFA9B8B4),
        (77.0, 72.0, 10.0, 0xFF93A7AB),
        (n == 1 ? 76.0 : 12.0, n == 1 ? 14.0 : 74.0, 7.0, 0xFFD9D3C0),
      ]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y + 2), width: s * 1.8, height: s * 1.3), fill(0x33000000));
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: s * 1.8, height: s * 1.3), fill(color));
      }
      stone(_lump(r, 38, 33, rough: .07), 0xFF6E8A91, 0xFFC4D6D8, 0xAAFFFFFF);
      canvas.drawOval(Rect.fromCenter(center: const Offset(30, 24), width: 18, height: 7), fill(0x77FFFFFF));
    case 4: // An old block, cracked, grass in the joints.
      stone(_lump(r, 38, 36, points: 12, rough: .07, power: .4), 0xFF9A7B49, 0xFFEAD5A4, 0x88FFFFFF, thick: 8);
      final crack = n == 0
          ? [const Offset(14, 20), const Offset(24, 27), const Offset(21, 35)]
          : n == 1
              ? [const Offset(72, 58), const Offset(62, 64), const Offset(63, 72)]
              : [const Offset(66, 12), const Offset(70, 21), const Offset(77, 24)];
      canvas.drawPoints(ui.PointMode.polygon, crack, line(0xAA9A7B49, 2.5));
      if (n != 1) {
        for (final (dx, lean) in const [(0.0, -4.0), (4.0, 0.0), (8.0, 4.0)]) {
          canvas.drawLine(Offset(66 + dx, 84), Offset(66 + dx + lean, 72), line(0xFF7E9A3B, 3));
        }
      }
    case 5: // Slate with frost on its rim.
      stone(_lump(r, 39, 36, points: 7, rough: .1, power: .8), 0xFF55506B, 0xFFC3C0D6, 0xDDFFFFFF, thick: 8);
      canvas.drawLine(const Offset(20, 60), const Offset(44, 68), line(0x448680A0, 2.5));
      if (n != 2) {
        final m = n == 0 ? const Offset(20, 18) : const Offset(68, 20);
        canvas.drawOval(Rect.fromCenter(center: m, width: 26, height: 13), fill(0xFFFFFFFF));
      }
    default: // A puff of cloud.
      for (final (x, y, s) in const [(24.0, 50.0, 19.0), (64.0, 50.0, 19.0), (44.0, 56.0, 23.0), (34.0, 34.0, 20.0), (56.0, 33.0, 19.0)]) {
        canvas.drawCircle(Offset(x, y + 5), s, fill(0xFFB4C6E6));
      }
      for (final (x, y, s) in const [(24.0, 47.0, 19.0), (64.0, 47.0, 19.0), (44.0, 52.0, 23.0), (34.0, 32.0, 20.0), (56.0, 31.0, 19.0)]) {
        canvas.drawCircle(Offset(x, y), s, fill(0xFFFFFFFF));
      }
  }
}
