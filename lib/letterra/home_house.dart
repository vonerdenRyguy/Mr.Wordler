import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../village/block_homes.dart';
import 'close_up.dart';
import 'globe_art.dart';
import 'globe_painter.dart';
import 'planet.dart';
import 'town_sheet.dart';

// The town on the planet. Everything in it is made of its own letters: a
// building word is one building with its letters on the front wall, and a
// block of letters is a timber cottage with a letter in every square of the
// frame. Each letter stands exactly where its square is, so words that cross
// still read straight on into the house. The pictures are ready-made 3D ones
// (tool/globe_art/town_part.js); cottages are put together here from parts.

/// How high the foot of a building is, under its letters (squares).
const double _kFoot = 0.5;

/// The same for a cottage: its ground floor, with the door.
const double _kGroundFloor = 0.62;

/// Where the cottage's roof starts, over its top row.
const double _kEaves = 0.22;

/// Pieces of one picture, each laid on a slanted box of the screen. Drawn as
/// plain pictures, not as triangles (`drawVertices`): many small triangle
/// batches in a row crash Flutter's drawing on the A53's graphics chip.
class _Batch {
  final _quads = <(List<Offset>, Rect)>[];

  /// [o]: where the corners of [t] go, top left first, then clockwise. Its
  /// opposite sides must be parallel.
  void quad(List<Offset> o, Rect t) => _quads.add((o, t));

  void draw(Canvas canvas, ui.Image image) {
    // No soft edges: they would show as hairlines where pieces meet.
    final paint = Paint()
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.medium;
    for (final (o, t) in _quads) {
      final x = (o[1] - o[0]) / t.width, y = (o[3] - o[0]) / t.height;
      canvas.save();
      canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o[0].dx, o[0].dy, 0, 1]));
      canvas.drawImageRect(image, t, Offset.zero & t.size, paint);
      canvas.restore();
    }
    _quads.clear();
  }
}

/// Something standing on its own letters, upright on the screen.
abstract class TownThing {
  TownThing(this.proj, this.village, {required this.row, required this.col, required this.rows, required this.cols, this.rise = 1})
      : turn = harborTurn(village.slot) % 4;

  final GlobeProjection proj;
  final GlobeVillage village;

  /// Its block of squares on the board.
  final int row, col, rows, cols;

  /// 0: only the letters; 1: finished. In between it grows round them.
  final double rise;
  final int turn;

  int get wide => turn.isOdd ? rows : cols;
  int get deep => turn.isOdd ? cols : rows;

  /// How high its foot is.
  double get foot;

  /// How high its roof reaches over its letters.
  double get crown;

  /// Pixels a square is at its door.
  late final double cell;

  /// How far off its front row is, for taking turns with the blocks.
  late final double z;

  /// For taking turns with other houses: a cottage goes after (over) a word
  /// that runs into it.
  double get front => z - (this is HomeHouse ? 0.1 : 0);

  // The middle of its front row's lower edge, one square right, one square up.
  late final Offset _base, _right, _up;

  // How much the roof is pressed down for letters standing right behind it.
  late final double _low;

  bool measure() {
    const h = 0.34;
    final left = _ground(0, deep + 0.0, h), right = _ground(wide + 0.0, deep + 0.0, h);
    final back = _ground(wide / 2, 0, h), front = _ground(wide / 2, deep + 0.0, h);
    if (!left.front || !right.front || !back.front || !front.front) return false;
    _right = (right.p - left.p) / wide.toDouble();
    _base = (left.p + right.p) / 2;
    _up = (back.p - front.p) / deep.toDouble();
    cell = _right.distance;
    if (!(Offset.zero & proj.size).inflate(cell * (wide + deep + 3)).contains(_base)) return false;
    z = _ground(wide / 2, deep - 0.4).z;
    bool letters(int back) => [for (var u = -1; u <= wide; u++) u].any((u) => village.letters.containsKey(_cell(u, -back)));
    // In Build every letter must be easy to read.
    _low = letters(1) ? (proj is FlatProjection ? 0.16 : 0.24) : (letters(2) ? 0.72 : 1);
    return true;
  }

  // The board square [u] from the left and [v] from the back, as you see it.
  int _cell(int u, int v) {
    final (r, c) = switch (turn) {
      0 => (row + v, col + u),
      1 => (row + rows - 1 - u, col + v),
      2 => (row + rows - 1 - v, col + cols - 1 - u),
      _ => (row + u, col + cols - 1 - v),
    };
    return r * kPlanetBoard + c;
  }

  ({Offset p, bool front, double z}) _ground(double u, double v, [double h = 0]) {
    final (r, c) = switch (turn) {
      0 => (row + v, col + u),
      1 => (row + rows - u, col + v),
      2 => (row + rows - v, col + cols - u),
      _ => (row + u, col + cols - v),
    };
    return boardPoint(proj, r, c, h);
  }

  /// The spot [x] squares right of its middle and [y] over the grass.
  Offset at(double x, double y) {
    final top = foot + deep, grown = math.max(0.0, rise);
    var h = y - foot;
    if (y < foot) h *= grown;
    if (y > top) h = deep + (y - top) * grown * _low;
    return _base + _right * x + _up * h;
  }

  /// The corners of the letter on [c], its back left first.
  List<Offset> tile(int c) {
    final r = c ~/ kPlanetBoard - row, q = c % kPlanetBoard - col;
    final (u, v) = switch (turn) {
      0 => (q, r),
      1 => (rows - 1 - r, q),
      2 => (cols - 1 - q, rows - 1 - r),
      _ => (r, cols - 1 - q),
    };
    final x = u - wide / 2, y = foot + deep - v;
    return [at(x, y), at(x + 1, y), at(x + 1, y - 1), at(x, y - 1)];
  }

  bool contains(int c) {
    final r = c ~/ kPlanetBoard - row, q = c % kPlanetBoard - col;
    return r >= 0 && r < rows && q >= 0 && q < cols;
  }

  /// The whole of it on the screen, towers and chimneys aside.
  late final Path outline = Path()
    ..addPolygon([
      at(-wide / 2 - 0.1, foot + deep + crown),
      at(wide / 2 + 0.1, foot + deep + crown),
      at(wide / 2 + 0.1, 0),
      at(-wide / 2 - 0.1, 0),
    ], true);

  /// Everywhere on the screen but here.
  Path get notHere => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect((Offset.zero & proj.size).inflate(200))
    ..addPath(outline, Offset.zero);

  void paint(Canvas canvas, {required int Function(int cell) colorOf});

  /// Lays the part of picture [name] between heights [y0] and [y1] and from
  /// [x0] to [x1] (all on the picture) down moved by ([dx], [dy]).
  void _piece(_Batch batch, String name,
      {double x0 = -99, double x1 = 99, double y0 = -99, double y1 = 99, double dx = 0, double dy = 0}) {
    final s = kTownSheet[name]!;
    final l = math.max(x0, s.$5), r = math.min(x1, s.$5 + s.$3 / kTownPx);
    final t = math.min(y1, s.$6), b = math.max(y0, s.$6 - s.$4 / kTownPx);
    if (r <= l || t <= b) return;
    // Bent where the wall meets its foot and its roof, which grow and shrink.
    final cuts = [t, for (final c in [foot + deep, foot]) if (c - dy < t && c - dy > b) c - dy, b];
    for (var i = 0; i + 1 < cuts.length; i++) {
      batch.quad([
        at(l + dx, cuts[i] + dy),
        at(r + dx, cuts[i] + dy),
        at(r + dx, cuts[i + 1] + dy),
        at(l + dx, cuts[i + 1] + dy),
      ], Rect.fromLTRB(s.$1 + (l - s.$5) * kTownPx, s.$2 + (s.$6 - cuts[i]) * kTownPx, s.$1 + (r - s.$5) * kTownPx,
          s.$2 + (s.$6 - cuts[i + 1]) * kTownPx));
    }
  }
}

/// A building word standing as its building: WELL is a well, its four letters
/// round the wall.
class WordHouse extends TownThing {
  WordHouse._(super.proj, super.village, this.word, this.cells,
      {required super.row, required super.col, required super.rows, required super.cols, super.rise, this.fall});

  /// How far up it drops in from (pixels); null: half the screen.
  final double? fall;

  final String word;
  final List<int> cells;

  @override
  double get foot => _kFoot;
  @override
  double get crown => 1.1;

  /// Null when it can't be seen (or there is no picture of it).
  static WordHouse? of(GlobeProjection proj, GlobeVillage village, ({String word, List<int> cells}) run,
      {double rise = 1, double? fall}) {
    if (run.cells.isEmpty || !kTownSheet.containsKey('${run.word}_a')) return null;
    final a = math.min(run.cells.first, run.cells.last), b = math.max(run.cells.first, run.cells.last);
    final row = a ~/ kPlanetBoard, col = a % kPlanetBoard;
    final h = WordHouse._(proj, village, run.word, run.cells,
        row: row, col: col, rows: b ~/ kPlanetBoard - row + 1, cols: b % kPlanetBoard - col + 1, rise: rise, fall: fall);
    return h.measure() ? h : null;
  }

  @override
  void paint(Canvas canvas, {required int Function(int cell) colorOf}) {
    final art = GlobeArt.loaded;
    if (art == null) return;
    // It drops in from above, then settles.
    final up = (1 - rise) * (fall ?? proj.size.height * 0.5);
    canvas.save();
    canvas.translate(0, -up);
    final batch = _Batch();
    _piece(batch, '$word${deep == 1 ? '_a' : '_d'}');
    batch.draw(canvas, art.town);
    canvas.restore();
  }

  // Its shape never bends while it drops.
  @override
  Offset at(double x, double y) {
    final top = foot + deep;
    final h = y > top ? deep + (y - top) * _low : y - foot;
    return _base + _right * x + _up * h;
  }
}

/// A villager home: a timber cottage with a letter in every square.
class HomeHouse extends TownThing {
  HomeHouse._(super.proj, super.village, this.home, this.band, {super.rise})
      : super(row: home.row, col: home.col, rows: home.rows, cols: home.cols);

  final BlockHome home;

  /// Whose style of house it is.
  final Band band;

  @override
  double get foot => _kGroundFloor;
  @override
  double get crown => 1.25;

  /// Null when the home can't be seen.
  static HomeHouse? of(GlobeProjection proj, GlobeVillage village, BlockHome home, {double rise = 1, Band? band}) {
    final h = HomeHouse._(proj, village, home, band ?? home.band, rise: rise.clamp(0.0, 1.15).toDouble());
    return h.measure() ? h : null;
  }

  String get _style => switch (band) {
        Band.sunnyShore || Band.deep => 'shore',
        Band.meadow => 'meadow',
        Band.whisperWoods => 'woods',
        Band.ribbonRiver => 'river',
        Band.ruinHills => 'hills',
        Band.echoMountains => 'mountains',
        Band.cloudCap || Band.northPeak => 'clouds',
      };

  double get _roofY => foot + deep + _kEaves;
  // On the right, unless a letter stands behind it there; then wherever none
  // does (null: no room for one).
  late final double? _chimneyX = [
    wide == 2 ? 0.62 : wide / 2 - (home.kind == HomeKind.palace ? 1.1 : 0.6),
    for (var u = wide - 1; u >= 0; u--) u + 0.5 - wide / 2 + (wide == 2 ? (u == 0 ? -0.12 : 0.12) : 0),
  ].where((x) => !village.letters.containsKey(_cell((x + wide / 2).floor(), -1))).firstOrNull;

  /// Where smoke comes out.
  Offset get chimney => at(_chimneyX ?? 0, _roofY + (wide == 2 ? 1.75 : 2.0));

  // The column the door is in: the middle, or the nearest with no letter
  // standing before it.
  int get _door {
    final open = [for (var u = 0; u < wide; u++) if (!village.letters.containsKey(_cell(u, deep))) u];
    final mid = (wide - 1) / 2;
    open.sort((a, b) => (a - mid).abs().compareTo((b - mid).abs()));
    return open.firstOrNull ?? (wide - 1) ~/ 2;
  }

  @override
  void paint(Canvas canvas, {required int Function(int cell) colorOf}) {
    final art = GlobeArt.loaded;
    final s = _style;
    final batch = _Batch();
    if (art != null && rise > 0.02) {
      final top = home.kind;
      // Behind the roof: what rises over its ridge.
      if (_chimneyX case final x?) _piece(batch, '${s}_chimney', dx: x, dy: _roofY + (wide == 2 ? 0.75 : 1.0));
      if (top == HomeKind.palace) {
        for (final side in const [-1, 1]) {
          _piece(batch, '${s}_turret', dx: side * (wide / 2 - 0.35), dy: _roofY + 0.2);
        }
        _piece(batch, '${s}_turret', dy: _roofY + 0.75);
      }
      // The house: end columns from the picture's ends, the middle one
      // repeated; the same for its floors.
      final body = wide == 2 ? '${s}_gable' : '${s}_wide';
      final columns = wide == 2
          ? const [(-99.0, 99.0, 0.0)]
          : [
              (-99.0, -0.5, 1.5 - wide / 2),
              for (var u = 1; u < wide - 1; u++) (-0.5, 0.5, u + 0.5 - wide / 2),
              (0.5, 99.0, wide / 2 - 1.5),
            ];
      const f = _kGroundFloor;
      for (final (x0, x1, dx) in columns) {
        _piece(batch, body, x0: x0, x1: x1, y0: f + 1, dx: dx, dy: deep - 2);
        for (var v = deep - 2; v >= 0; v--) {
          _piece(batch, body, x0: x0, x1: x1, y0: v == 0 ? -99 : f, y1: f + 1, dx: dx, dy: v.toDouble());
        }
      }
      final door = _door + 0.5 - wide / 2;
      final from = wide == 2 ? door : 0.0; // which of the picture's doors
      _piece(batch, '${body}Door', x0: from - 0.36, x1: from + 0.36, dx: door - from);
      if (wide > 2) {
        if (top != HomeKind.longhouse) _piece(batch, '${s}_hall', dy: _roofY - 0.1);
        final dormers = switch (top) {
          HomeKind.longhouse => [for (var u = 0; u < wide; u++) u + 0.5 - wide / 2],
          HomeKind.manor || HomeKind.cottage => const <double>[],
          _ => wide > 3 ? [-wide / 2 + 0.55, wide / 2 - 0.55] : const <double>[],
        };
        for (final x in dormers) {
          _piece(batch, '${s}_dormer', dx: x, dy: _roofY + 0.22);
        }
      }
      batch.draw(canvas, art.town);
    }
    for (final c in home.cells) {
      final t = tile(c);
      final mid = (t[0] + t[1] + t[2] + t[3]) / 4;
      final letter = (village.letters[c] ?? 'A').codeUnitAt(0) - 65;
      batch.quad([for (final p in t) Offset.lerp(mid, p, 0.8)!],
          Rect.fromLTWH(letter * kBlockCell, colorOf(c) * kBlockCell, kBlockCell, kBlockCell));
    }
    batch.draw(canvas, plasterSheet());
  }
}

/// A home's picture for cards: the very same house, made of [rows] of letters,
/// in [band]'s style. [silhouette]: a flat shape (not grown yet).
class HomeHousePainter extends CustomPainter {
  const HomeHousePainter({required this.rows, required this.band, this.silhouette, this.tile});

  final List<String> rows;
  final Band band;
  final Color? silhouette;

  /// The Shop colour of the letters (null: plain plaster).
  final Color? tile;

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
    final high = switch (home.kind) { HomeKind.palace => 3.9, HomeKind.cottage => 2.1, _ => 2.3 };
    final top = house.foot + house.deep;
    final all = Rect.fromPoints(house.at(-house.wide / 2 - 0.35, top + high), house.at(house.wide / 2 + 0.35, -0.25));
    final fit = math.min(size.width / all.width, size.height / all.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(fit);
    canvas.translate(-all.center.dx, -all.center.dy);
    final flat = silhouette;
    if (flat != null) {
      canvas.saveLayer(all.inflate(40), Paint()..colorFilter = ColorFilter.mode(flat, BlendMode.srcIn));
    }
    house.paint(canvas, colorOf: (_) => tintRowFor(tile));
    if (flat != null) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(HomeHousePainter oldDelegate) =>
      oldDelegate.rows.join('/') != rows.join('/') ||
      oldDelegate.band != band ||
      oldDelegate.silhouette != silhouette ||
      oldDelegate.tile != tile;
}

/// A building's picture for cards and the Journal: the word itself, built.
/// [silhouette]: a flat shape (not built yet). Shows [fallback] until the art
/// is loaded (and in tests).
class BuildingPicture extends StatelessWidget {
  const BuildingPicture(this.word, {super.key, this.silhouette, required this.fallback});

  final String word;
  final Color? silhouette;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final art = GlobeArt.loaded;
    final spot = kTownSheet['${word}_a'];
    if (art == null || spot == null) return fallback;
    return CustomPaint(painter: _BuildingPainter(art.town, spot, silhouette), size: Size.infinite);
  }
}

class _BuildingPainter extends CustomPainter {
  _BuildingPainter(this.image, this.spot, this.silhouette);

  final ui.Image image;
  final (double, double, double, double, double, double) spot;
  final Color? silhouette;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(spot.$1, spot.$2, spot.$3, spot.$4);
    final fit = applyBoxFit(BoxFit.contain, src.size, size);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (silhouette != null) paint.colorFilter = ColorFilter.mode(silhouette!, BlendMode.srcIn);
    canvas.drawImageRect(image, src, Alignment.center.inscribe(fit.destination, Offset.zero & size), paint);
  }

  @override
  bool shouldRepaint(_BuildingPainter old) => old.image != image || old.spot != spot || old.silhouette != silhouette;
}
