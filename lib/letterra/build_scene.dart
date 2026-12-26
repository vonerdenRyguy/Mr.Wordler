import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../explore/fog.dart';
import '../game/board_grid.dart';
import '../game/board_scene.dart';
import '../game/board_turn.dart';
import '../ui/tokens.dart';
import '../village/block_homes.dart';
import 'close_up.dart';
import 'globe_art.dart';
import 'globe_painter.dart';
import 'ground_look.dart';
import 'planet.dart';
import 'town_layer.dart';

const _n = kPlanetBoard;

/// A building word as Build shows it.
typedef BuildWord = ({String word, List<int> cells, Color color, IconData icon});

/// The Build view: the planet's own land from straight above, and the letters.
/// A building word lies on a mat in its colour and a villager home on a wooden
/// floor, each with a small badge; the houses themselves stand on the planet.
class BuildScene extends BoardScene {
  BuildScene({
    required this.art,
    required this.slot,
    required this.land,
    required this.runs,
    required this.homes,
    this.fog,
    this.waiting = const [],
    this.drop,
  });

  final GlobeArt art;

  /// Whose harbor it is, and the harbors that are land and not open sea.
  final int slot;
  final Set<int> land;

  /// Building words standing, and the villager homes.
  final List<BuildWord> runs;
  final List<BlockHome> homes;

  /// One pixel a square (see [fogPicture]); null until it is ready.
  final ui.Image? fog;

  /// Those whose moment hasn't come yet: still only letters.
  final List<List<int>> waiting;

  /// The one popping up now.
  final ({List<int> cells, double t})? drop;

  static const homeColor = Color(0xFFC98A52);

  late final _mats = <({List<int> cells, String? word, Color color, IconData icon})>[
    for (final h in homes) (cells: h.cells, word: null, color: homeColor, icon: Icons.home_rounded),
    for (final r in runs) (cells: r.cells, word: r.word, color: r.color, icon: r.icon),
  ];

  /// Every mat there is to see, and how big it has popped up (1: all there).
  /// Between a letter leaving and the words being read again, one with a hole
  /// in it is left out.
  Iterable<({Rect squares, Color color, IconData icon, double size, String? word})> standing(
      List<String?> letters, int turn) sync* {
    bool same(List<int> a, List<int> b) => a.length == b.length && a.toSet().containsAll(b);
    for (final m in _mats) {
      if (waiting.any((w) => same(w, m.cells))) continue;
      var whole = true;
      var left = 1 << 20, top = 1 << 20, right = -1, bottom = -1;
      for (final (i, c) in m.cells.indexed) {
        final l = letters[c];
        if (l == null || (m.word != null && l != m.word![i])) whole = false;
        final s = screenOfBoard(c ~/ _n, c % _n, turn, _n);
        left = math.min(left, s.col);
        top = math.min(top, s.row);
        right = math.max(right, s.col + 1);
        bottom = math.max(bottom, s.row + 1);
      }
      if (!whole) continue;
      final falling = drop != null && same(drop!.cells, m.cells);
      yield (
        squares: Rect.fromLTRB(left + 0.0, top + 0.0, right + 0.0, bottom + 0.0),
        color: m.color,
        icon: m.icon,
        size: falling ? drop!.t.clamp(0.0, 1.2).toDouble() : 1,
        word: m.word,
      );
    }
  }

  @override
  CustomPainter ground(BoardWindow window) => _GroundPainter(window, art, land, fog);

  @override
  CustomPainter mats(BoardWindow window, List<String?> letters) => _MatPainter(this, window, letters, badges: false);

  @override
  CustomPainter badges(BoardWindow window, List<String?> letters) => _MatPainter(this, window, letters, badges: true);
}

/// The Hush over the land, one pixel a square, softened when it is stretched
/// over the board. [closed]: squares under Cloud Cap's closed clouds. [sea]:
/// never covered.
Future<ui.Image> fogPicture(FogMap fog, {required bool Function(int) closed, required Uint8List sea}) {
  final alpha = Uint8List(_n * _n);
  for (var i = 0; i < alpha.length; i++) {
    // A little uneven, like the puffs on the planet.
    if (sea[i] == 0) alpha[i] = 222 + (((i % _n ~/ 2) * 73856093 ^ (i ~/ _n ~/ 2) * 19349663) >> 4) % 28;
  }
  final clear = fog.clearedCells.toList();
  for (final i in clear) {
    final c = i % _n;
    for (final d in const [-_n - 1, -_n, -_n + 1, -1, 1, _n - 1, _n, _n + 1]) {
      final j = i + d;
      if (j < 0 || j >= alpha.length || (j % _n - c).abs() > 1) continue;
      if (sea[j] == 0) alpha[j] = 92; // the edge, where letters may go
    }
  }
  for (final i in clear) {
    alpha[i] = 0;
  }
  for (var i = 0; i < alpha.length; i++) {
    if (sea[i] == 0 && closed(i)) alpha[i] = 246;
  }
  // Softened across and down, so it ends in a drift and not in stairs.
  for (final step in const [1, _n]) {
    final from = Uint8List.fromList(alpha);
    for (var i = 2 * step; i < alpha.length - 2 * step; i++) {
      alpha[i] = (from[i - 2 * step] + 2 * from[i - step] + 2 * from[i] + 2 * from[i + step] + from[i + 2 * step]) ~/ 8;
    }
  }
  final px = Uint8List(_n * _n * 4);
  for (var i = 0; i < alpha.length; i++) {
    final a = alpha[i];
    if (a == 0) continue;
    px[i * 4] = 0xE4 * a ~/ 255;
    px[i * 4 + 1] = 0xEB * a ~/ 255;
    px[i * 4 + 2] = 0xF7 * a ~/ 255;
    px[i * 4 + 3] = a;
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, _n, _n, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.window, this.art, this.land, this.fog) : map = art.mapFor(land);

  final BoardWindow window;
  final GlobeArt art;
  final Set<int> land;
  final ui.Image map;
  final ui.Image? fog;

  @override
  void paint(Canvas canvas, Size size) {
    final w = window, cell = w.cell;
    final proj = FlatProjection(size: size, cell: cell, turn: w.turn);
    canvas.save();
    canvas.clipRect(w.rect);
    canvas.drawRect(w.rect, Paint()..color = const Color(0xFF2383CF));
    // From here on in board squares, turned as the board is.
    final o = proj.at(0, 0), x = proj.at(0, 1) - o, y = proj.at(1, 0) - o;
    canvas.save();
    canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
    canvas.drawImageRect(map, Offset.zero & Size(map.width.toDouble(), map.height.toDouble()),
        const Rect.fromLTWH(kMapFrom, kMapFrom, kMapSpan, kMapSpan), Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.mode(Color(0xFFFFF0DC), BlendMode.modulate));
    canvas.restore();
    _land(canvas);
    // Soft lighter and darker patches, so close up the grass isn't one flat
    // colour (spec-44 a).
    canvas.save();
    canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
    canvas.drawImageRect(_patches(), const Rect.fromLTWH(0, 0, _pn + 0.0, _pn + 0.0),
        const Rect.fromLTWH(0, 0, _n + 0.0, _n + 0.0), Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
    if (!w.far) _bits(canvas, proj);
    if (fog case final fog?) {
      canvas.save();
      canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
      canvas.drawImageRect(fog, const Rect.fromLTWH(0, 0, _n + 0.0, _n + 0.0),
          const Rect.fromLTWH(0, 0, _n + 0.0, _n + 0.0), Paint()..filterQuality = FilterQuality.medium);
      canvas.restore();
    }
    if (!w.far) _grid(canvas);
    canvas.restore();
  }

  // The same grass, sand, rock, snow and water as on the planet, a little
  // fainter, so the letters stay the first thing you see.
  void _land(Canvas canvas) {
    final w = window;
    final much = ((w.cell - 8) / 14).clamp(0.0, 1.0) * 0.82;
    if (much <= 0) return;
    final rows = w.lastRow - w.firstRow, cols = w.lastCol - w.firstCol;
    final step = math.max(1, (math.max(rows, cols) / 60).ceil());
    final down = (rows / step).ceil() + 1, across = (cols / step).ceil() + 1;
    final mesh = GroundMesh(), at = Float32List(down * across * 2);
    var n = 0;
    for (var i = 0; i < down; i++) {
      for (var j = 0; j < across; j++) {
        final r = w.firstRow + i * step, c = w.firstCol + j * step;
        final b = boardOfScreen(r, c, w.turn, _n);
        mesh.corner(c.toDouble(), r.toDouble(), groundColors(groundAt(b.row.toDouble(), b.col.toDouble(), sea: isBay(b.row, b.col, land))), much);
        at[n * 2] = c * w.cell;
        at[n * 2 + 1] = r * w.cell;
        if (i > 0 && j > 0) {
          mesh
            ..triangle(n, n - 1, n - across - 1)
            ..triangle(n, n - across - 1, n - across);
        }
        n++;
      }
    }
    mesh.paint(canvas, art, at);
  }

  // Grass, flowers, pebbles and shells, on the same squares as the planet's.
  void _bits(Canvas canvas, FlatProjection proj) {
    final w = window;
    final transforms = <RSTransform>[], rects = <Rect>[];
    for (var r = w.firstRow; r < w.lastRow; r++) {
      for (var c = w.firstCol; c < w.lastCol; c++) {
        final b = boardOfScreen(r, c, w.turn, _n);
        final hash = (b.row * 73856093 ^ b.col * 19349663) & 0x7fffffff;
        final n = (hash >> 7) % 100;
        if (n >= 40) continue;
        final band = bandAt(b.row, b.col);
        if (band == Band.deep) continue;
        final kind = groundBitFor(band, n);
        if (kind < 0) continue;
        transforms.add(RSTransform.fromComponents(
          rotation: 0,
          scale: w.cell * (0.4 + (hash >> 3) % 4 * 0.06) / bitCell,
          anchorX: bitCell / 2,
          anchorY: bitCell * 0.9,
          translateX: (c + 0.3 + (hash % 5) / 10) * w.cell,
          translateY: (r + 0.5 + (hash % 4) / 10) * w.cell,
        ));
        rects.add(Rect.fromLTWH(kind * bitCell, 0, bitCell, bitCell));
      }
    }
    if (transforms.isEmpty) return;
    canvas.drawAtlas(groundBits(), transforms, rects, null, null, null, Paint()..filterQuality = FilterQuality.medium);
  }

  void _grid(Canvas canvas) {
    final w = window, cell = w.cell, a = w.rect;
    final bold = w.grid == BoardGridStyle.bold;
    switch (w.grid) {
      case BoardGridStyle.off:
        return;
      case BoardGridStyle.dots:
        final points = [
          for (var r = w.firstRow; r <= w.lastRow; r++)
            for (var c = w.firstCol; c <= w.lastCol; c++) Offset(c * cell, r * cell),
        ];
        canvas.drawPoints(
            ui.PointMode.points,
            points,
            Paint()
              ..color = const Color(0x8C3B4A22)
              ..strokeCap = StrokeCap.round
              ..strokeWidth = (cell * 0.1).clamp(2.6, 5.2));
      case BoardGridStyle.soft:
      case BoardGridStyle.bold:
        // A dark line beside a light one shows on grass, sand, sea and fog.
        final points = [
          for (var c = w.firstCol; c <= w.lastCol; c++) ...[Offset(c * cell, a.top), Offset(c * cell, a.bottom)],
          for (var r = w.firstRow; r <= w.lastRow; r++) ...[Offset(a.left, r * cell), Offset(a.right, r * cell)],
        ];
        canvas.drawPoints(
            ui.PointMode.lines,
            points,
            Paint()
              ..color = bold ? const Color(0x703B4A22) : const Color(0x293B4A22)
              ..strokeWidth = bold ? 1.8 : 1.1);
        canvas.drawPoints(
            ui.PointMode.lines,
            [for (final p in points) p.translate(1, 1)],
            Paint()
              ..color = bold ? const Color(0x73FFFFFF) : const Color(0x4DFFFFFF)
              ..strokeWidth = 1.0);
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.window != window || old.map != map || old.fog != fog;
}

class _MatPainter extends CustomPainter {
  _MatPainter(this.scene, this.window, this.letters, {required this.badges});

  final BuildScene scene;
  final BoardWindow window;
  final List<String?> letters;
  final bool badges;

  static final _icons = <IconData, TextPainter>{};
  static TextPainter _icon(IconData i) => _icons[i] ??= TextPainter(
        text: TextSpan(
            text: String.fromCharCode(i.codePoint),
            style: TextStyle(
                fontFamily: i.fontFamily, package: i.fontPackage, fontSize: 40, height: 1, color: WColors.ink)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final cell = window.cell;
    for (final m in scene.standing(letters, window.turn)) {
      final all =
          Rect.fromLTRB(m.squares.left * cell, m.squares.top * cell, m.squares.right * cell, m.squares.bottom * cell);
      if (m.size <= 0 || !all.inflate(cell).overlaps(window.rect)) continue;
      canvas.save();
      canvas.translate(all.center.dx, all.center.dy);
      canvas.scale(m.size);
      canvas.translate(-all.center.dx, -all.center.dy);
      if (badges) {
        // A home's badge sits on its first corner. A building word's shows the
        // building itself (spec-44 a), tucked into the top-left corner of its
        // own first tile, where the letter leaves room, so it never covers a
        // neighbour's letter.
        final building = m.word != null && GlobeArt.loaded?.life != null;
        final r = cell * (building ? 0.19 : 0.2);
        final at = building
            ? all.topLeft.translate(cell * 0.2, cell * 0.2)
            : all.topLeft.translate(-cell * 0.01, -cell * 0.01);
        canvas.drawCircle(at.translate(0, cell * 0.03), r, Paint()..color = const Color(0x40203010));
        canvas.drawCircle(at, r, Paint()..color = building ? WColors.skyTint : WColors.card);
        if (building) {
          canvas.save();
          canvas.clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: r)));
          final box = r * 1.7;
          canvas.translate(at.dx - box / 2, at.dy - box / 2);
          paintBuildingPicture(canvas, Size(box, box), GlobeArt.loaded!.life, m.word!);
          canvas.restore();
        }
        canvas.drawCircle(
            at,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.04
              ..color = _deep(m.color));
        if (!building) {
          final icon = _icon(m.icon), k = r * 1.35 / 40;
          canvas.translate(at.dx, at.dy);
          canvas.scale(k);
          icon.paint(canvas, Offset(-icon.width / 2, -icon.height / 2));
        }
      } else {
        final mat = RRect.fromRectAndRadius(all.inflate(cell * 0.09), Radius.circular(cell * 0.24));
        canvas.drawRRect(mat.shift(Offset(0, cell * 0.08)), Paint()..color = _deep(m.color));
        canvas.drawRRect(mat, Paint()..color = m.color);
      }
      canvas.restore();
    }
  }

  static Color _deep(Color c) => Color.lerp(c, const Color(0xFF3B2A1E), 0.45)!;

  @override
  bool shouldRepaint(_MatPainter old) => old.scene != scene || old.window != window || !identical(old.letters, letters);
}

/// Patches: one pixel every 4 squares (stretched and softened when drawn).
const _pn = _n ~/ 4;
ui.Image? _patchImage;
bool _patchStarted = false;

/// The patch picture, or a clear one until it is made (the first frame).
ui.Image _patches() {
  if (_patchImage case final i?) return i;
  if (!_patchStarted) {
    _patchStarted = true;
    final px = Uint8List(_pn * _pn * 4);
    double v(int x, int y, int s) {
      // Smooth value noise at scale [s].
      double h(int a, int b) => (((a * 73856093) ^ (b * 19349663) ^ (s * 83492791)) & 0xffff) / 0xffff;
      final fx = x / s, fy = y / s, ix = fx.floor(), iy = fy.floor();
      final tx = fx - ix, ty = fy - iy;
      final sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
      final a = h(ix, iy), b = h(ix + 1, iy), c = h(ix, iy + 1), d = h(ix + 1, iy + 1);
      return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy;
    }

    for (var y = 0; y < _pn; y++) {
      for (var x = 0; x < _pn; x++) {
        final n = v(x, y, 7) * 0.65 + v(x, y, 3) * 0.35 - 0.5;
        final i = (y * _pn + x) * 4;
        if (bandAt(y * 4 + 2, x * 4 + 2) == Band.deep) continue; // the sea stays clear
        final a = (n.abs() * 70).clamp(0, 34).toInt();
        // Light: warm sun; dark: deep green. Premultiplied.
        final (r, g, b) = n > 0 ? (255, 250, 210) : (30, 70, 20);
        px[i] = r * a ~/ 255;
        px[i + 1] = g * a ~/ 255;
        px[i + 2] = b * a ~/ 255;
        px[i + 3] = a;
      }
    }
    ui.decodeImageFromPixels(px, _pn, _pn, ui.PixelFormat.rgba8888, (img) => _patchImage = img);
  }
  return _clear ??= _blank();
}

ui.Image? _clear;
ui.Image _blank() {
  final rec = ui.PictureRecorder();
  Canvas(rec);
  return rec.endRecording().toImageSync(1, 1);
}
