import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../village/block_homes.dart';
import 'close_up.dart';
import 'globe_painter.dart';
import 'planet.dart';

// A villager home on the planet, made of its own letters: the block's letter
// tiles tip up and become the roof, every one still readable, and walls with
// a door and lit windows stand under them. Nothing is a picture laid on top:
// it is drawn on the same squares as the letter blocks around it.

/// What a home is built of in each region.
class HomeStyle {
  const HomeStyle(this.wall, this.wallLow, this.roof, this.trim, this.door, this.stone,
      {this.logs = false, this.bricks = false, this.snow = false, required this.blooms});

  final Color wall;
  final Color wallLow;

  /// Ridge, eaves and tower caps: the part of the roof that isn't letters.
  final Color roof;
  final Color trim;
  final Color door;

  /// Chimney and doorstep.
  final Color stone;
  final bool logs;
  final bool bricks;
  final bool snow;

  /// What grows beside the door.
  final List<Color> blooms;

  static HomeStyle of(Band band) => switch (band) {
        Band.sunnyShore || Band.deep => const HomeStyle(
            Color(0xFFFFF3DF), Color(0xFFF7CDB6), Color(0xFF2FA9B8), Colors.white, Color(0xFFF2836B), Color(0xFFEBD3AE),
            blooms: [Color(0xFFF4A9A0), Colors.white, Color(0xFF6CC7A0)]),
        Band.meadow => const HomeStyle(
            Color(0xFFFFF4DE), Color(0xFFFFDF9E), Color(0xFFDD4F38), Colors.white, Color(0xFF4FA84A), Color(0xFFC98F6B),
            blooms: [Color(0xFFFF6F9D), Color(0xFFFFC93C), Colors.white]),
        Band.whisperWoods => const HomeStyle(
            Color(0xFFB57B46), Color(0xFF8F5C30), Color(0xFF3F8A46), Color(0xFFEBD3A4), Color(0xFF5A3A20), Color(0xFFA29D96),
            logs: true, blooms: [Color(0xFFE2573F), Color(0xFFFFF3DF), Color(0xFFE2573F)]),
        Band.ribbonRiver => const HomeStyle(
            Color(0xFFE6F3F9), Color(0xFFBFE0EE), Color(0xFF3A6FC0), Colors.white, Color(0xFFE0A15A), Color(0xFFB9B4AC),
            blooms: [Color(0xFF5F9C4A), Color(0xFF8CC56A), Color(0xFF5F9C4A)]),
        Band.ruinHills => const HomeStyle(
            Color(0xFFDCD1B4), Color(0xFFC2B492), Color(0xFF8459C4), Color(0xFFF3EAD2), Color(0xFF7A4A2A), Color(0xFFB3A683),
            bricks: true, blooms: [Color(0xFF6BA84A), Color(0xFFB79BE8), Color(0xFF8CC56A)]),
        Band.echoMountains => const HomeStyle(
            Color(0xFFC08A5E), Color(0xFF9D683F), Color(0xFFEAF4FC), Color(0xFFFFE2AE), Color(0xFFB4372A), Color(0xFF8B8299),
            snow: true, blooms: [Colors.white, Color(0xFFEAF4FC), Colors.white]),
        Band.cloudCap || Band.northPeak => const HomeStyle(
            Color(0xFFFFFDF6), Color(0xFFEDE3FF), Color(0xFFF0AE22), Colors.white, Color(0xFF9A6BD0), Color(0xFFF4EEFF),
            blooms: [Colors.white, Color(0xFFF7C3E6), Colors.white]),
      };
}

Color _shade(Color c, double by) =>
    by >= 0 ? Color.lerp(c, Colors.white, by)! : Color.lerp(c, const Color(0xFF3B2A1E), -by)!;

/// One home as it stands on the screen. [rise] 0 is the flat letters, 1 the
/// finished house: in between they are folding up into it.
class HomeHouse {
  HomeHouse._(this.proj, this.village, this.home, this.rise, this.turn, this.band)
      : wide = home.wide(turn).toDouble(),
        deep = home.deep(turn).toDouble();

  final GlobeProjection proj;
  final GlobeVillage village;
  final BlockHome home;
  final double rise;
  final int turn;

  /// Whose style of house it is.
  final Band band;

  /// Squares across and back, as you see it.
  final double wide;
  final double deep;

  // How high the front edge of the roof and its ridge show, in squares.
  late final double _eaveH, _ridgeH;

  // The wall from its foot to the roof.
  double get _wallH => _eaveH + (_front - deep);
  double get _ridgeV => 0;

  /// Pixels a square is at its door.
  late final double cell;

  /// How far off its front row is, for taking turns with the blocks.
  late final double z;

  /// Null when the home can't be seen.
  static HomeHouse? of(GlobeProjection proj, GlobeVillage village, BlockHome home, {double rise = 1, Band? band}) {
    final h = HomeHouse._(proj, village, home, rise.clamp(0.0, 1.15).toDouble(), harborTurn(village.slot), band ?? home.band);
    return h._measure() ? h : null;
  }

  late final Offset _up;

  bool _measure() {
    final left = _ground(0, deep), right = _ground(wide, deep), back = _ground(wide / 2, 0);
    if (!left.front || !right.front || !back.front) return false;
    final across = right.p - left.p;
    cell = across.distance / wide;
    if (!(Offset.zero & proj.size).inflate(cell * (wide + deep + 2)).contains(left.p)) return false;
    // Just after the blocks beside its front row.
    z = _ground(wide / 2, deep - 0.4).z;
    // Homes stand up straight on the screen wherever they are, like the
    // painted buildings, so the door always faces you. Heights are what you
    // see: the wall is tall enough for its door, and the ridge comes down when
    // there are letters behind it.
    _up = Offset(across.dy, -across.dx) / wide;
    const flat = 0.14;
    _eaveH = ui.lerpDouble(flat, deep > 2 ? 0.44 : 0.38, rise)!;
    final clear = [for (var u = 0.5; u < wide; u++) u].every(_free);
    _ridgeH = ui.lerpDouble(flat, !clear ? 0.0 : deep > 2 ? 0.30 : 0.24, rise)!;
    return true;
  }

  // [u] squares from the left, [v] from the back.
  ({Offset p, bool front, double z}) _ground(double u, double v) {
    final r0 = home.row.toDouble(), c0 = home.col.toDouble();
    final (row, col) = switch (turn % 4) {
      0 => (r0 + v, c0 + u),
      1 => (r0 + home.rows - u, c0 + v),
      2 => (r0 + home.rows - v, c0 + home.cols - u),
      _ => (r0 + u, c0 + home.cols - v),
    };
    return boardPoint(proj, row, col, 0);
  }

  Offset _at(double u, double v, double h) => _ground(u, v).p + _up * h;

  // Whether the square in column [u], just behind (or before) the house, has
  // no letter on it.
  bool _free(double u, {bool front = false}) {
    final c = u.clamp(0.0, wide - 0.01).floor(), r = front ? deep.round() : -1;
    final (row, col) = switch (turn % 4) {
      0 => (home.row + r, home.col + c),
      1 => (home.row + home.rows - 1 - c, home.col + r),
      2 => (home.row + home.rows - 1 - r, home.col + home.cols - 1 - c),
      _ => (home.row + c, home.col + home.cols - 1 - r),
    };
    return !village.letters.containsKey(row * home.boardWidth + col);
  }

  // The wall stands a step out on the grass, so the letters keep (nearly) the
  // rows of the words beside them.
  double get _front => deep + 0.24 * math.min(1, rise);

  // A spot on the roof: [s] 0 at the ridge, 1 at the eaves.
  Offset _roof(double u, double s, [double off = 0]) {
    // A little narrower at the ridge, so it reads as leaning back.
    final lean = 0.05 * wide * (1 - s) * math.min(1, rise);
    return _at(u + lean * (1 - 2 * u / wide), deep * s, ui.lerpDouble(_ridgeH, _eaveH, s)! + off);
  }

  // The letters take the roof from just under the ridge to just over the eaves.
  double _row(double r) => ui.lerpDouble(r / deep, 0.045 + r / deep * 0.865, math.min(1, rise))!;

  /// A letter's tile on the roof, corners from its back left.
  List<Offset> tile(int c) {
    final r = c ~/ home.boardWidth - home.row, q = c % home.boardWidth - home.col;
    final (u, v) = switch (turn % 4) {
      0 => (q, r),
      1 => (home.rows - 1 - r, q),
      2 => (home.cols - 1 - q, home.rows - 1 - r),
      _ => (r, home.cols - 1 - q),
    };
    const g = 0.03;
    return [
      _roof(u + g, _row(v + g), 0.02),
      _roof(u + 1 - g, _row(v + g), 0.02),
      _roof(u + 1 - g, _row(v + 1 - g), 0.02),
      _roof(u + g, _row(v + 1 - g), 0.02),
    ];
  }

  /// The whole house on the screen, without its chimney and towers.
  late final Path outline = Path()
    ..addPolygon([
      _roof(-0.07, 0, 0.1),
      _roof(wide + 0.07, 0, 0.1),
      _roof(wide + 0.07, 1),
      _at(wide, _front, 0),
      _at(0, _front, 0),
      _roof(-0.07, 1),
    ], true);

  /// Everywhere on the screen but the house.
  Path get notHouse => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect((Offset.zero & proj.size).inflate(200))
    ..addPath(outline, Offset.zero);

  /// Where smoke comes out.
  Offset get chimney => _at(_chimneys.lastOrNull ?? wide / 2, _ridgeV, _ridgeH + (_chimneys.isEmpty ? 0.1 : 0.62));

  // Never before a letter: every one of them can be read.
  late final List<double> _chimneys = [
    for (final u in switch (home.kind) {
      HomeKind.longhouse when wide >= 3 => [0.55, wide - 0.55],
      HomeKind.greatHall when wide >= 4 => [0.65, wide - 0.65],
      HomeKind.palace => [wide * 0.34],
      _ => [wide - 0.55],
    })
      if (_free(u)) u else if (_free(wide - u)) wide - u,
  ];

  // ── Painting ─────────────────────────────────────────────────────────────

  late final HomeStyle _style = HomeStyle.of(band);

  void _poly(Canvas canvas, List<Offset> points, Color color) =>
      canvas.drawPath(Path()..addPolygon(points, true), Paint()..color = color);

  // Something flat on the front wall.
  List<Offset> _onWall(double u, double h, double w, double t, [double out = 0]) => [
        _at(u - w / 2, _front + out, h + t),
        _at(u + w / 2, _front + out, h + t),
        _at(u + w / 2, _front + out, h),
        _at(u - w / 2, _front + out, h),
      ];

  // The same with a round top.
  List<Offset> _arch(double u, double h, double w, double t) => [
        _at(u - w / 2, _front, h),
        _at(u - w / 2, _front, h + t * 0.62),
        for (var i = 1; i < 8; i++)
          _at(u - math.cos(i * math.pi / 8) * w / 2, _front, h + t * 0.62 + math.sin(i * math.pi / 8) * t * 0.38),
        _at(u + w / 2, _front, h + t * 0.62),
        _at(u + w / 2, _front, h),
      ];

  void paint(Canvas canvas, {required int Function(int cell) colorOf}) {
    final grown = math.min(1.0, rise);
    final s = _style;
    final detail = cell > 12 && grown > 0.45;
    // Its shadow, over the grass and whatever stands to the right.
    _poly(canvas, [
      _at(wide, 0.1, 0),
      _at(wide + 0.26 * grown, 0.3, 0),
      _at(wide + 0.26 * grown, _front + 0.13, 0),
      _at(0.2, _front + 0.13, 0),
      _at(0, _front, 0),
    ], Color.fromRGBO(30, 50, 25, 0.22 * grown));

    if (detail) {
      for (final u in _chimneys) {
        _chimney(canvas, u);
      }
      _crown(canvas);
    }

    _wall(canvas, detail);

    // The roof under the letters, and its thickness along the eaves.
    const over = 0.07;
    final roofSide = _shade(s.roof, -0.28);
    _poly(canvas, [
      _roof(-over, 0),
      _roof(wide + over, 0),
      _roof(wide + over, 1, -0.05),
      _roof(-over, 1, -0.05),
    ], roofSide);
    _poly(canvas, [_roof(-over, 0), _roof(wide + over, 0), _roof(wide + over, 1), _roof(-over, 1)], s.roof);
    _tiles(canvas, colorOf);
    _eaves(canvas, detail, grown);
    _ridge(canvas, grown);
    if (detail) _frontTowers(canvas);
    if (detail) _blooms(canvas);
  }

  // In the middle, or the nearest place with no letter before it.
  double get _doorAt {
    if (_free(wide / 2, front: true) && _free(wide / 2 - 0.1, front: true)) return wide / 2;
    final spots = [for (var u = 0.5; u < wide; u++) if (_free(u, front: true)) u]
      ..sort((a, b) => (a - wide / 2).abs().compareTo((b - wide / 2).abs()));
    return spots.firstOrNull ?? wide / 2;
  }

  void _wall(Canvas canvas, bool detail) {
    final s = _style;
    final top = _at(wide / 2, _front, _wallH), low = _at(wide / 2, _front, 0);
    canvas.drawPath(
        Path()..addPolygon([_at(0.02, _front, _wallH), _at(wide - 0.02, _front, _wallH), _at(wide - 0.02, _front, 0), _at(0.02, _front, 0)], true),
        Paint()
          ..shader = ui.Gradient.linear(top, low + const Offset(0, 0.5),
              [_shade(s.wall, -0.3), s.wall, s.wall], const [0.2, 0.5, 1]));
    if (!detail) return;
    if (s.logs) {
      for (var i = 0; i < 6; i++) {
        final h = _wallH * i / 6;
        _poly(canvas, _onWall(wide / 2, h, wide - 0.04, _wallH * 0.045), _shade(s.wallLow, -0.12));
        _poly(canvas, _onWall(wide / 2, h + _wallH * 0.1, wide - 0.04, _wallH * 0.03), _shade(s.wall, 0.16));
      }
    } else if (s.bricks) {
      for (var i = 0; i < wide * 7; i++) {
        final u = 0.16 + (i * 0.37) % (wide - 0.3), h = _wallH * (0.12 + (i * 0.29) % 0.62);
        _poly(canvas, _onWall(u, h, 0.16, _wallH * 0.07), i.isEven ? _shade(s.wallLow, -0.04) : _shade(s.wall, 0.35));
      }
    } else if (s.snow) {
      for (var u = 0.06; u < wide; u += (wide - 0.12) / wide) {
        _poly(canvas, _onWall(u, 0, 0.07, _wallH), const Color(0xFF7A4A2A));
      }
    }
    if (!s.logs) _poly(canvas, _onWall(wide / 2, 0, wide - 0.04, _wallH * 0.12), s.wallLow);

    final grand = home.kind.index >= HomeKind.greatHall.index;
    final doors = home.kind == HomeKind.longhouse && wide >= 3 ? [0.78, wide - 0.78] : [_doorAt];
    final doorW = grand ? 0.56 : 0.36, doorH = _wallH * (grand ? 0.74 : 0.68);
    // Windows fill the wall between the doors and the corners.
    final windows = <double>[];
    for (final step in [for (var u = 0.36; u < wide / 2 + 0.01; u += 0.56) u]) {
      for (final u in {step, wide - step}) {
        if (doors.every((d) => (d - u).abs() > doorW / 2 + 0.2) && windows.every((w) => (w - u).abs() > 0.4)) {
          windows.add(u);
        }
      }
    }
    for (final u in windows) {
      final h = _wallH * 0.28, t = _wallH * 0.38;
      _poly(canvas, _onWall(u, h - _wallH * 0.05, 0.34, t + _wallH * 0.09), _shade(s.trim, -0.05));
      _poly(canvas, _onWall(u, h, 0.25, t), const Color(0xFFFFC44D));
      _poly(canvas, _onWall(u, h + t * 0.45, 0.25, t * 0.55), const Color(0xFFFFDE8A));
      _poly(canvas, _onWall(u, h, 0.03, t), s.trim);
      _poly(canvas, _onWall(u, h + t * 0.44, 0.25, _wallH * 0.035), s.trim);
    }
    for (final u in doors) {
      _poly(canvas, _arch(u, 0, doorW + 0.11, doorH + _wallH * 0.07), s.trim);
      _poly(canvas, _arch(u, 0, doorW, doorH), s.door);
      if (grand) {
        _poly(canvas, _onWall(u, 0, 0.025, doorH), _shade(s.door, -0.35));
        _poly(canvas, _arch(u, doorH * 0.62, doorW, doorH * 0.38), const Color(0xFFFFD36B));
      } else {
        _poly(canvas, _onWall(u, doorH * 0.5, 0.1, doorH * 0.2), const Color(0xFFFFD36B));
      }
      canvas.drawCircle(_at(u + doorW * (grand ? 0.12 : 0.32), _front, doorH * 0.38), cell * 0.03,
          Paint()..color = const Color(0xFFFFD257));
      // The doorstep, out on the grass.
      _poly(canvas, [
        _at(u - doorW * 0.75, _front, 0),
        _at(u + doorW * 0.75, _front, 0),
        _at(u + doorW * 0.75, _front + 0.14, 0),
        _at(u - doorW * 0.75, _front + 0.14, 0),
      ], s.stone);
    }
  }

  // The letters themselves, from the same sheet as every other block.
  void _tiles(Canvas canvas, int Function(int cell) colorOf) {
    final pos = <Offset>[], tex = <Offset>[];
    void quad(List<Offset> o, Rect t) {
      final c = [t.topLeft, t.topRight, t.bottomRight, t.bottomLeft];
      for (final i in const [0, 1, 2, 0, 2, 3]) {
        pos.add(o[i]);
        tex.add(c[i]);
      }
    }

    final cells = [...home.cells]..sort((a, b) => tile(a)[0].dy.compareTo(tile(b)[0].dy));
    for (final c in cells) {
      final top = tile(c);
      final row = colorOf(c);
      Rect sheet(int i, double by) =>
          Rect.fromLTWH(i * kBlockCell, row * kBlockCell, kBlockCell, kBlockCell).deflate(by);
      // Each tile is as thick as a shingle: its lower edge shows.
      final thick = _up * -0.07;
      quad([top[3], top[2], top[2] + thick, top[3] + thick], sheet(26, 2));
      final letter = (village.letters[c] ?? 'A').codeUnitAt(0) - 65;
      quad(top, sheet(letter, 1));
    }
    canvas.drawVertices(
      ui.Vertices(ui.VertexMode.triangles, pos, textureCoordinates: tex),
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(blockSheet(), TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
            filterQuality: FilterQuality.medium),
    );
  }

  // A row of round shingles under the last letters.
  void _eaves(Canvas canvas, bool detail, double grown) {
    if (grown < 0.3) return;
    final s = _style;
    final n = (wide * 4).round();
    const over = 0.07;
    final w = (wide + over * 2) / n;
    for (var i = 0; i < n; i++) {
      final u = -over + i * w;
      final color = i.isEven ? s.roof : _shade(s.roof, -0.13);
      final a = _roof(u, 0.925, 0.07), b = _roof(u + w, 0.925, 0.07), c = _roof(u + w, 1, 0.02), d = _roof(u, 1, 0.02);
      final mid = _roof(u + w / 2, 1.0, -0.12);
      canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..lineTo(c.dx, c.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, d.dx, d.dy)
            ..close(),
          Paint()..color = color);
    }
    if (detail && s.snow) {
      for (var i = 0; i < wide * 3; i++) {
        final u = 0.1 + i / 3;
        _poly(canvas, [_roof(u - 0.04, 1, 0), _roof(u + 0.04, 1, 0), _roof(u, 1, -0.16 - 0.07 * (i % 3))],
            const Color(0xFFF6FCFF));
      }
    }
  }

  void _ridge(Canvas canvas, double grown) {
    final s = _style;
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = cell * 0.15 * grown
      ..color = _shade(s.roof, -0.2);
    final a = _roof(-0.05, 0, 0.04), b = _roof(wide + 0.05, 0, 0.04);
    canvas.drawLine(a, b, line);
    canvas.drawLine(
        a.translate(0, -cell * 0.03),
        b.translate(0, -cell * 0.03),
        line
          ..strokeWidth = cell * 0.08 * grown
          ..color = _shade(s.roof, 0.22));
    // Boards down both edges hold it all together.
    for (final u in [-0.05, wide + 0.05]) {
      canvas.drawLine(
          _roof(u, 0.02, 0.02),
          _roof(u, 0.98, 0.02),
          line
            ..strokeWidth = cell * 0.075 * grown
            ..color = s.snow ? const Color(0xFFD6E6F2) : _shade(s.roof, 0.12));
    }
  }

  void _chimney(Canvas canvas, double u) {
    final s = _style;
    List<Offset> box(double w, double h0, double h1) => [
          _at(u - w / 2, _ridgeV, _ridgeH + h1),
          _at(u + w / 2, _ridgeV, _ridgeH + h1),
          _at(u + w / 2, _ridgeV, _ridgeH + h0),
          _at(u - w / 2, _ridgeV, _ridgeH + h0),
        ];
    _poly(canvas, box(0.26, -0.2, 0.46), s.stone);
    _poly(canvas, [...box(0.26, -0.2, 0.46)]..[0] = _at(u + 0.05, _ridgeV, _ridgeH + 0.46)..[3] = _at(u + 0.05, _ridgeV, _ridgeH - 0.2),
        _shade(s.stone, -0.16));
    _poly(canvas, box(0.36, 0.44, 0.57), s.snow ? Colors.white : _shade(s.trim, -0.04));
    _poly(canvas, box(0.2, 0.56, 0.61), const Color(0xFF6B5A48));
  }

  // A round tower from [h0] to [h1] with a pointed cap.
  void _tower(Canvas canvas, double u, double v, double h0, double h1, double r, double cap,
      {bool flag = false, bool glow = false, bool window = true}) {
    if (v == 0 && !_free(u)) return;
    final s = _style;
    final low = _at(u, v, h0), high = _at(u, v, h1), tip = _at(u, v, h1 + cap);
    final px = r * cell;
    Paint round(Color c) => Paint()
      ..shader = ui.Gradient.linear(high.translate(-px, 0), high.translate(px, 0),
          [_shade(c, 0.12), c, _shade(c, -0.24)], const [0, 0.45, 1]);
    final body = Path()
      ..moveTo(high.dx - px, high.dy)
      ..lineTo(low.dx - px, low.dy)
      ..arcToPoint(Offset(low.dx + px, low.dy), radius: Radius.elliptical(px, px * 0.45), clockwise: false)
      ..lineTo(high.dx + px, high.dy)
      ..close();
    if (glow) {
      final at = Offset.lerp(high, low, 0.5)!;
      canvas.drawCircle(
          at,
          px * 3,
          Paint()
            ..shader = ui.Gradient.radial(at, px * 3, const [Color(0xAAFFE08A), Color(0x00FFE08A)]));
    }
    canvas.drawPath(body, round(glow ? const Color(0xFFFFE7A0) : s.wall));
    if (window && !glow) {
      final w = Offset.lerp(high, low, 0.36)!;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: w, width: px * 0.7, height: px * 0.95), Radius.circular(px * 0.35)),
          Paint()..color = const Color(0xFFFFC44D));
    }
    final eave = px * 1.38;
    canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(high.dx + eave, high.dy)
          ..arcToPoint(Offset(high.dx - eave, high.dy), radius: Radius.elliptical(eave, eave * 0.42))
          ..close(),
        round(s.roof));
    if (flag) {
      final top = tip.translate(0, -px * 1.5);
      canvas.drawLine(tip, top, Paint()..color = const Color(0xFF8A5A30)..strokeWidth = math.max(1, px * 0.14));
      _poly(canvas, [top, top.translate(px * 1.5, px * 0.42), top.translate(0, px * 0.84)], const Color(0xFFF6C443));
    } else {
      canvas.drawCircle(tip, px * 0.2, Paint()..color = const Color(0xFFFFD257));
    }
  }

  // What stands along the ridge of the grander homes, behind the letters.
  void _crown(Canvas canvas) {
    switch (home.kind) {
      case HomeKind.cottage || HomeKind.longhouse:
        break;
      case HomeKind.manor:
        _tower(canvas, 0.5, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.62, 0.27, 0.85);
      case HomeKind.greatHall:
        _tower(canvas, wide / 2, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.62, 0.25, 0.7, glow: true);
      case HomeKind.palace:
        _tower(canvas, wide * 0.68, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.5, 0.2, 0.7);
        _tower(canvas, wide / 2, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.95, 0.3, 0.8, glow: true);
        _tower(canvas, 0.54, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.75, 0.3, 0.95, flag: true);
        _tower(canvas, wide - 0.54, _ridgeV, _ridgeH - 0.1, _ridgeH + 0.75, 0.3, 0.95, flag: true);
    }
  }

  void _frontTowers(Canvas canvas) {
    if (home.kind != HomeKind.palace) return;
    for (final u in [0.06, wide - 0.06]) {
      _tower(canvas, u, _front, 0, _wallH * 0.92, 0.2, 0.62);
    }
  }

  void _blooms(Canvas canvas) {
    final s = _style;
    final green = s.snow ? Colors.white : const Color(0xFF5DA64A);
    for (final (i, u) in [0.16, 0.32, wide - 0.32, wide - 0.16].indexed) {
      if (home.kind == HomeKind.palace && (i == 0 || i == 3)) continue;
      final at = _at(u, _front + 0.06, 0.06);
      canvas.drawCircle(at, cell * 0.085, Paint()..color = green);
      canvas.drawCircle(at.translate(0, -cell * 0.07), cell * 0.062, Paint()..color = s.blooms[i % s.blooms.length]);
      canvas.drawCircle(at.translate(0, -cell * 0.07), cell * 0.022, Paint()..color = const Color(0xFFFFF2C2));
    }
  }
}

/// A home's picture for cards: the very same house, made of [rows] of letters,
/// in [band]'s style. [silhouette]: a flat shape (not grown yet).
class HomeHousePainter extends CustomPainter {
  const HomeHousePainter({required this.rows, required this.band, this.silhouette, this.tile});

  final List<String> rows;
  final Band band;
  final Color? silhouette;

  /// The Shop colour of the tiles (null: the usual clay).
  final Color? tile;

  // How far the towers or chimneys rise over the ridge, in squares.
  static const _above = [0.62, 0.62, 1.55, 1.4, 2.05];

  @override
  void paint(Canvas canvas, Size size) {
    const row = 466, col = 250;
    final village = GlobeVillage(slot: 0, name: '', letters: {
      for (var r = 0; r < rows.length; r++)
        for (var c = 0; c < rows[r].length; c++) (row + r) * kPlanetBoard + col + c: rows[r][c],
    });
    final home = BlockHome(cell: row * kPlanetBoard + col, rows: rows.length, cols: rows.first.length);
    final at = boardToSphere(row + rows.length / 2, col + rows.first.length / 2);
    final house = HomeHouse.of(
        GlobeProjection(
            size: const Size(400, 400), centerLon: at.lon, centerLat: at.lat, zoom: kCloseUpMaxZoom, closeUp: true),
        village,
        home,
        band: band);
    if (house == null) return;
    final body = house.outline.getBounds();
    final all = Rect.fromLTRB(body.left - house.cell * 0.12, body.top - house.cell * _above[home.kind.index],
        body.right + house.cell * 0.22, body.bottom + house.cell * 0.16);
    final fit = math.min(size.width / all.width, size.height / all.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(fit);
    canvas.translate(-all.center.dx, -all.center.dy);
    final flat = silhouette;
    if (flat != null) {
      canvas.saveLayer(all.inflate(20), Paint()..colorFilter = ColorFilter.mode(flat, BlendMode.srcIn));
    }
    house.paint(canvas, colorOf: (_) => tintRowFor(tile));
    if (flat != null) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(HomeHousePainter oldDelegate) =>
      oldDelegate.rows.join('/') != rows.join('/') || oldDelegate.band != band || oldDelegate.silhouette != silhouette || oldDelegate.tile != tile;
}
