import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import '../explore/fog.dart';
import '../game/word_runs.dart' show WordRun, readingOf;
import '../village/block_homes.dart';
import '../village/magic_word.dart';
import '../ui/tokens.dart';
import 'close_up.dart';
import 'footbridge.dart';
import 'globe_art.dart';
import 'planet.dart';
import 'port.dart';
import 'port_view.dart' show paintGoldStar;

// Letterra's globe (spec-18, canvas W234 and X252). A true sphere seen in
// orthographic projection, centred on any point: spin it to see the other
// villages, pinch (or use + / -) to zoom in until the village's own tiles
// show, still on the curved surface, like zooming into a globe in a map app.
//
// The board's top-down disc IS the planet: the Lantern is the North Pole, the
// Sunny Shore (the harbors) the equator, and harbor slot s sits at longitude
// s * 45 degrees. A board cell at distance d from the Lantern in direction
// lon sits at latitude 90 * (1 - d / kHarborDistance). So fog, bands, bays and each
// village's letters all come from the same board.
//
// Art is placeholder, drawn in code.

/// One person's village as the globe draws it.
class GlobeVillage {
  const GlobeVillage({
    required this.slot,
    required this.name,
    this.buildings = const [],
    this.reach = 0,
    this.color = WColors.sun,
    this.letters = const {},
    this.buildingRuns = const [],
    this.loose = const {},
    this.footbridges = 0,
    this.roadsTo = const [],
    this.mine = false,
    this.tile,
  });

  /// Your own village: its plain words wear the Shop's tile colour.
  final bool mine;

  /// Someone else's village: the Shop tile colour they use (an item id; null
  /// is the usual clay), so the family sees their colour too.
  final String? tile;

  /// spec-19: harbors this village has a road to (no longer drawn on the
  /// planet, Ryan 2026-12-10; the joined words themselves show it), each
  /// listed at one of its ends.
  final List<int> roadsTo;

  /// Letters not settled into real words yet (spec-17), drawn unsure.
  final Set<int> loose;

  /// Word Bridges finished with a person (spec-21): little wooden
  /// footbridges over the river in front of the harbor, at most 3.
  final int footbridges;

  final int slot;
  final String name;

  /// Up to four of their building words (WELL, FARM...).
  final List<String> buildings;

  /// How far up they have climbed, as a [Band] index counted from the shore:
  /// 0 shore, 1 meadow, 2 woods, 3 river, 4 hills, 5 mountains, 6 cloud cap.
  final int reach;
  final Color color;

  /// Board cell index -> letter, for the tiles drawn when you zoom in.
  final Map<int, String> letters;

  /// The cells of each standing building, for colouring those tiles.
  final List<({String word, List<int> cells})> buildingRuns;
}

const _deg = math.pi / 180;

/// Highest zoom (1 = the whole planet fits the box).
const double kGlobeMaxZoom = 7.0 * kZoomGrow;
const double kGlobeMinZoom = 1.0;

/// Latitude / longitude (radians) of a board position (fractional allowed).
({double lat, double lon}) boardToSphere(double row, double col) {
  final dr = row - kLanternRow, dc = col - kLanternCol;
  final d = math.sqrt(dr * dr + dc * dc);
  final lon = d == 0 ? 0.0 : math.atan2(dc, dr);
  final lat = latOfDistance(d);
  return (lat: lat.clamp(-math.pi / 2, math.pi / 2).toDouble(), lon: lon);
}

/// The board position of a latitude / longitude (radians).
({double row, double col}) sphereToBoard(double lat, double lon) {
  final d = distanceOfLat(lat);
  return (row: kLanternRow + d * math.cos(lon), col: kLanternCol + d * math.sin(lon));
}

/// A perspective camera over the planet: far away it sees the whole globe from
/// above; as you zoom in it comes down and tilts, so the village sits low on
/// the screen and the horizon curves across the top, like zooming into a globe
/// in a map app.
///
/// The planet is a unit sphere at the origin (north pole up). The camera
/// looks at the point ([centerLat], [centerLon]), standing south of it and
/// above it by an altitude that shrinks as [zoom] grows.
class GlobeProjection {
  GlobeProjection({
    required this.size,
    required this.centerLon,
    this.centerLat = 0.42,
    this.zoom = 1.0,
    double rollBase = 0.0,
    bool closeUp = false,
  })  : radius = math.min(size.width, size.height) * 0.46 * zoom,
        cx = size.width / 2,
        _alt = (_e0 - 1) / zoom {
    // Close up, zooms go pi/2 further than they did before squares were made
    // square (kZoomGrow), so the camera tilts by the old zoom: same look.
    final z = closeUp ? zoom / (math.pi / 2) : zoom;
    final t = (((z - 1.2) / 4.0).clamp(0.0, 1.0)).toDouble();
    final smooth = t * t * (3 - 2 * t);
    // Down at the streets, look down more: ground rather than sky.
    final u = closeUp ? (((z - 3) / 4).clamp(0.0, 1.0)).toDouble() : 0.0;
    final down = u * u * (3 - 2 * u);
    tilt = 0.95 * smooth - 0.62 * down;
    cy = size.height * (0.5 + 0.12 * smooth - 0.08 * down);
    focal = math.min(size.width, size.height) * 0.46 * math.sqrt(_e0 * _e0 - 1);

    final sinLat = math.sin(centerLat), cosLat = math.cos(centerLat);
    final sinLon = math.sin(centerLon), cosLon = math.cos(centerLon);
    final target = _V(cosLat * sinLon, sinLat, cosLat * cosLon);
    final pole = _V(-sinLat * sinLon, cosLat, -sinLat * cosLon);
    // The board is laid round the Lantern, so at longitude L its rows and
    // columns are turned by L against north (harbors 0, 2, 4 and 6 line up,
    // the diagonal ones don't). Coming down to the streets the camera turns
    // by [rollBase], the angle of the village you came to see, so it reads
    // straight across like Words; far out the planet stays upright. The turn
    // follows the zoom only, never a drag, so moving about stays steady.
    // The turn is taken the short way round (-pi..pi): a harbor's angle comes
    // wrapped to 0..2pi, so harbor 7 (or the roll easing past 0) used to
    // swing the camera most of a full circle on the way down (Sprint 1, the
    // harbor shake).
    roll = closeUp ? lonDelta(0, rollBase) * smooth : 0.0;
    final east = _V(cosLon, 0, -sinLon);
    final north = pole * math.cos(roll) + east * math.sin(roll);
    _eye = target + (target * math.cos(tilt) - north * math.sin(tilt)) * _alt;
    final fwd = (target - _eye).unit();
    _f = fwd;
    _r = fwd.cross(north).unit();
    _u = _r.cross(fwd);
    _eyeLen = _eye.len();
  }

  static const double _e0 = 3.2;

  final Size size;

  /// The longitude and latitude (radians) the camera looks at.
  final double centerLon;
  final double centerLat;

  /// 1 shows the whole planet; higher zooms in.
  final double zoom;

  /// A size for things drawn at the planet's scale (the planet's radius in
  /// pixels when the whole of it is in view).
  final double radius;
  final double cx;
  late final double cy;
  late final double focal;
  late final double tilt;

  /// How far the camera is turned about its view (radians): see above.
  late final double roll;
  late final _V _eye;
  late final _V _f, _r, _u;
  late final double _eyeLen;
  final double _alt;

  /// Pixels on the screen per radian of ground at the point looked at.
  double get pixelsPerRadian => focal / _alt;

  /// Projects latitude [lat] and longitude [lon] (radians). [front] is true
  /// when the point is on the side the camera can see (and in front of it).
  ({Offset p, bool front, double depth}) project(double lat, double lon) {
    final cl = math.cos(lat);
    return _projectPoint(_V(cl * math.sin(lon), math.sin(lat), cl * math.cos(lon)));
  }

  ({Offset p, bool front, double depth}) _projectPoint(_V p) {
    final v = p - _eye;
    final z = v.dot(_f);
    final depth = p.dot(_eye) / _eyeLen; // cos of the angle from under the camera
    final front = p.dot(_eye) > 1.0 + 1e-9 && z > 0.02;
    if (z <= 1e-6) return (p: Offset(cx, cy), front: false, depth: depth);
    return (p: Offset(cx + focal * v.dot(_r) / z, cy - focal * v.dot(_u) / z), front: front, depth: depth);
  }

  /// Distance from the camera along its view direction, for a point.
  double _zOf(double lat, double lon) {
    final cl = math.cos(lat);
    return (_V(cl * math.sin(lon), math.sin(lat), cl * math.cos(lon)) - _eye).dot(_f);
  }

  /// How many pixels a stretch of [radians] of ground spans at ([lat], [lon]).
  double pixelsAt(double lat, double lon, double radians) {
    final z = _zOf(lat, lon);
    return z <= 1e-6 ? double.infinity : focal * radians / z;
  }

  /// The outline of the planet as a path (a closed circle when the whole
  /// planet is in view; the horizon with everything below it when you are
  /// close).
  Path silhouette() {
    final e = _eyeLen;
    final centre = _eye * (1 / (e * e));
    final rho = math.sqrt(math.max(0.0, 1 - 1 / (e * e)));
    final axis = _eye.unit();
    var a = axis.cross(_V(0, 1, 0));
    if (a.len() < 1e-6) a = _V(1, 0, 0);
    a = a.unit();
    final b = axis.cross(a).unit();
    final pts = <Offset>[];
    var all = true;
    for (var i = 0; i < 180; i++) {
      final th = i * 2 * math.pi / 180;
      final p = centre + (a * math.cos(th) + b * math.sin(th)) * rho;
      final r = _projectPoint(p);
      final z = (p - _eye).dot(_f);
      if (z <= 0.01) {
        all = false;
        continue;
      }
      pts.add(r.p);
    }
    if (all) return Path()..addPolygon(pts, true);
    if (pts.length < 2) return Path()..addRect(Offset.zero & size);
    // Only the part of the horizon in front of the camera: everything below it
    // is planet.
    pts.sort((p, q) => p.dx.compareTo(q.dx));
    final path = Path()..moveTo(pts.first.dx - 2000, size.height + 4000);
    path.lineTo(pts.first.dx - 2000, pts.first.dy);
    for (final p in pts) {
      path.lineTo(p.dx, p.dy);
    }
    path.lineTo(pts.last.dx + 2000, pts.last.dy);
    path.lineTo(pts.last.dx + 2000, size.height + 4000);
    path.close();
    return path;
  }

  /// Where harbor [slot] sits on screen (null when it faces away).
  Offset? harborAt(int slot) {
    final r = project(0, slotAngle(slot));
    return r.front ? r.p : null;
  }

  /// Where the Great Lantern sits.
  Offset get lantern => project(math.pi / 2, 0).p;

  /// Screen size (pixels) of one board cell at the point looked at.
  double get cellPixels => pixelsPerRadian * (math.pi / 2) / kHarborDistance;

  /// The tap area of a village: at least 48 logical pixels each way.
  Rect? villageHit(int slot) {
    final p = harborAt(slot);
    if (p == null) return null;
    final s = math.min(math.max(48.0, cellPixels * 11), size.width * 0.5);
    return Rect.fromCenter(center: p.translate(0, -s * 0.15), width: s * 1.6, height: s);
  }
}

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V operator *(double k) => _V(x * k, y * k, z * k);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double len() => math.sqrt(x * x + y * y + z * z);
  _V unit() {
    final l = len();
    return l == 0 ? this : _V(x / l, y / l, z / l);
  }
}

// ── Colours ────────────────────────────────────────────────────────────────

const _sea = Color(0xFF2C6FA6);
const _seaDeep = Color(0xFF1F5686);
const _bandColors = <Band, Color>{
  Band.sunnyShore: Color(0xFFEBD9A0),
  Band.meadow: Color(0xFF8ACD52),
  Band.whisperWoods: Color(0xFF3F8A3A),
  Band.ribbonRiver: Color(0xFF5BB0E0),
  Band.ruinHills: Color(0xFFB3A56B),
  Band.echoMountains: Color(0xFF9A9A9A),
  Band.cloudCap: Color(0xFFE9EEF2),
  Band.northPeak: Color(0xFFFFE9A0),
};
const _tile = Color(0xFFE9D9B5);

final _letterPainters = <String, TextPainter>{};

/// How finely the land is drawn: coarser while the globe is moving.
enum GlobeDetail { fine, coarse }

// What each board cell is, cached once per set of taken harbors: the band
// index (0-7), or -1 for sea (the Deep or an open bay), or -2 not yet known.
final _kindCache = <int, Int8List>{};

Int8List _kindsFor(Set<int> taken) {
  var key = 0;
  for (final s in taken) {
    key |= 1 << s;
  }
  return _kindCache.putIfAbsent(key, () => Int8List(kPlanetBoard * kPlanetBoard)..fillRange(0, kPlanetBoard * kPlanetBoard, -2));
}

int _kindAtCompute(Set<int> taken, int row, int col) {
  final band = bandAt(row, col);
  if (band == Band.deep || isBay(row, col, taken)) return -1;
  return band.index;
}

final _bandColorValues = <int>[
  for (final b in Band.values) (_bandColors[b] ?? _sea).value,
];

// The Hush laid over a colour (same as drawing 0xDD6F7378 on top of it).
int _hushOver(int base) {
  const a = 0xDD / 255;
  int mix(int shift, int over) => ((((base >> shift) & 0xFF) * (1 - a)) + over * a).round();
  return (0xFF << 24) | (mix(16, 0x6F) << 16) | (mix(8, 0x73) << 8) | mix(0, 0x78);
}

/// The mist over an empty harbor: (latitude, longitude from the harbor, both
/// in degrees; width as a share of the harbor's picture size). Low and wide,
/// round the dock and over the shore, thinning inland.
const _mistPuffs = [
  (-2.0, -7.0, 0.95),
  (-1.0, 0.5, 0.8),
  (-2.5, 7.0, 0.9),
  (1.2, -3.5, 0.75),
  (1.5, 4.0, 0.7),
  (3.6, -0.5, 0.6),
  (4.0, 8.0, 0.5),
];

const _puffTints = [Color(0xFFFFFFFF), Color(0xFFEFF1FF), Color(0xFFF7F4FF), Color(0xFFE3E9FB)];

// Worked out again only when the villages change, not every frame.
List<GlobeVillage>? _nearFor;
Set<int> _near = const {};

Set<int> _cellsNearLetters(List<GlobeVillage> villages) {
  if (identical(_nearFor, villages)) return _near;
  _nearFor = villages;
  return _near = {
    for (final v in villages)
      for (final i in v.letters.keys)
        for (var dr = -3; dr <= 8; dr++)
          for (var dc = -5; dc <= 5; dc++) i + dr * kPlanetBoard + dc,
    // Footbridges (spec-21): no tree on them or just in front.
    for (final v in villages)
      for (var b = 0; b < math.min(v.footbridges, kMaxFootbridges); b++)
        for (var d = footbridgeSpot(v.slot, b).from - 1; d <= footbridgeSpot(v.slot, b).to + 7; d += 0.5)
          for (var side = -4.0; side <= 4; side += 0.5) footbridgeCell(d, footbridgeSpot(v.slot, b).angle + side / d),
  };
}

/// How far down its square a house's foot is.
const double kHouseRow = 0.3;

/// How far from the planet's middle the top of a letter block is.
const double kBlockLift = 1 + kShoreCellRad * 0.34;

final _quays = Expando<double>();
final _homes = Expando<Map<int, ({int cell, double scale})>>();

/// Something not found yet, outlined on the ground close up.
class GroundMark {
  const GroundMark(this.cell, this.color, {this.seen = false});
  final int cell;
  final Color color;

  /// Whether the land around it is cleared (a stronger outline).
  final bool seen;
}

/// A picture standing on the planet, ready to draw.
class _Stand {
  const _Stand(this.z, this.sprite, this.at, this.width, this.lean, [this.tint = 0, this.fade = 1]) : home = null;
  const _Stand.home(this.z, Rect this.home, this.at, this.width, this.lean)
      : sprite = GlobeSprite.houseRed,
        tint = 0,
        fade = 1;

  /// Its picture on homes.png, when this is a villager home.
  final Rect? home;

  /// How solid it is (mist lifting from a harbor fades out).
  final double fade;

  /// Which puff shade; fixed per puff, so it never flickers while moving.
  final int tint;
  final double z;
  final GlobeSprite sprite;
  final Offset at;
  final double width;
  final double lean;
}

/// Paints the planet.
class GlobePainter extends CustomPainter {
  GlobePainter({
    required this.centerLon,
    this.rollBase = 0.0,
    required this.centerLat,
    required this.zoom,
    required this.villages,
    required this.takenSlots,
    required this.isHushed,
    this.showTags = true,
    this.detail = GlobeDetail.fine,
    this.art,
    this.closeUp = false,
    this.marks = const [],
    this.highlight = const {},
    this.starCell,
    this.starQuiet = false,
    this.drop,
    this.emptyHarbors = const {},
    this.liftingMist = const {},
  });

  /// spec-22 D: the mist over a harbor someone just joined, fading away
  /// (slot -> how much is left, 1 to 0).
  final Map<int, double> liftingMist;

  /// Harbors nobody lives at yet: drawn as waiting shores (land, a dock and a
  /// blank flag). Only the picture: [isBay] still refuses tiles there.
  final Set<int> emptyHarbors;

  /// Close up: outlines of things not found yet, through any Hush.
  final List<GroundMark> marks;

  /// Close up: letters lit up while their card is open.
  final Set<int> highlight;

  /// Close up: the gold star's square (quiet once covered).
  final int? starCell;
  final bool starQuiet;

  /// A building dropping into place: its word's squares, 0 (up in the air) to 1.
  final ({List<int> cells, double t})? drop;

  /// Zooming on past the old limit, down to the streets (spec-22 C's test).
  final bool closeUp;

  /// The painted look; null (not loaded, tests) draws the plain one.
  final GlobeArt? art;

  final GlobeDetail detail;
  final double centerLon;

  /// See [GlobeProjection]'s roll.
  final double rollBase;
  final double centerLat;
  final double zoom;
  final List<GlobeVillage> villages;
  final Set<int> takenSlots;

  /// Whether the Hush (fog) still covers the land at this board cell. For
  /// your own slice this is your fog; for others it comes from `reach`.
  final bool Function(int row, int col, double lon) isHushed;
  final bool showTags;

  @override
  void paint(Canvas canvas, Size size) {
    final proj = GlobeProjection(size: size, centerLon: centerLon, centerLat: centerLat, zoom: zoom, rollBase: rollBase, closeUp: closeUp);
    final outline = proj.silhouette();
    final disc = outline.getBounds();
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Sky behind the planet, then the sea filling it; the Deep is darker
    // towards the rim.
    final look = art;
    if (look != null) {
      _paintArt(canvas, size, proj, outline, disc, look);
      canvas.restore();
      return;
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFE6F5));
    canvas.drawPath(
      outline,
      Paint()..shader = RadialGradient(colors: const [_sea, _seaDeep]).createShader(disc),
    );

    canvas.save();
    canvas.clipPath(outline);
    _paintLand(canvas, size, proj);
    _paintSeaFriends(canvas, proj);
    _paintLantern(canvas, proj);
    canvas.restore();
    _paintShading(canvas, proj, outline, disc);

    // Villages, back to front.
    final order = [...villages]..sort((a, b) {
        final da = proj.project(0, slotAngle(a.slot)).depth;
        final db = proj.project(0, slotAngle(b.slot)).depth;
        return da.compareTo(db);
      });
    for (final v in order) {
      final at = proj.harborAt(v.slot);
      if (at == null) continue;
      _paintVillage(canvas, size, proj, v, at);
    }
    canvas.restore();
  }

  // Land, drawn as lat/lon tiles that split finer the closer they are to the
  // camera (so the shore stays smooth when you zoom right in), skipping what
  // is round the back or off screen. Every tile goes into ONE batched draw
  // (coloured triangles), and what each board cell is comes from a cache, so
  // zooming and spinning stay smooth.
  void _paintLand(Canvas canvas, Size size, GlobeProjection proj) {
    final screen = Offset.zero & size;
    const root = 12 * _deg;
    const minSize = 0.2 * _deg;
    final splitPx = detail == GlobeDetail.coarse ? 13.0 : 6.0;
    final kinds = _kindsFor(takenSlots);
    int kindOf(int row, int col) {
      if (row < 0 || col < 0 || row >= kPlanetBoard || col >= kPlanetBoard) return -1;
      final i = row * kPlanetBoard + col;
      var k = kinds[i];
      if (k == -2) {
        k = _kindAtCompute(takenSlots, row, col);
        kinds[i] = k;
      }
      return k;
    }
    final positions = <double>[];
    final colors = <int>[];

    void push(Offset a, Offset b, Offset c, int color) {
      positions
        ..add(a.dx)
        ..add(a.dy)
        ..add(b.dx)
        ..add(b.dy)
        ..add(c.dx)
        ..add(c.dy);
      colors
        ..add(color)
        ..add(color)
        ..add(color);
    }

    void tile(double lat, double lon, double sz) {
      final mLat = lat + sz / 2, mLon = lon + sz / 2;
      final z = proj._zOf(mLat, mLon);
      if (z <= 0.02) return;
      final c = proj.project(mLat, mLon);
      // Round the back (allowing for the tile's own size).
      if (c.depth * proj._eyeLen - 1 < -sz * 1.5 * proj._eyeLen) return;
      final px = proj.focal * sz / z;
      if (!screen.inflate(px * 1.5 + 8).contains(c.p)) return;
      if (px > splitPx && sz > minSize) {
        final h = sz / 2;
        tile(lat, lon, h);
        tile(lat, lon + h, h);
        tile(lat + h, lon, h);
        tile(lat + h, lon + h, h);
        return;
      }
      final b = sphereToBoard(mLat, mLon);
      final row = b.row.round(), col = b.col.round();
      final kind = kindOf(row, col);
      if (kind < 0) return; // sea
      final p0 = proj.project(lat, lon);
      final p1 = proj.project(lat, lon + sz);
      final p2 = proj.project(lat + sz, lon + sz);
      final p3 = proj.project(lat + sz, lon);
      if (!p0.front || !p1.front || !p2.front || !p3.front) return;
      var color = _bandColorValues[kind];
      if (isHushed(row, col, mLon)) color = _hushOver(color);
      push(p0.p, p1.p, p2.p, color);
      push(p0.p, p2.p, p3.p, color);
    }

    for (var lat = -6 * _deg; lat < math.pi / 2 - 1e-9; lat += root) {
      for (var lon = 0.0; lon < 2 * math.pi - 1e-9; lon += root) {
        tile(lat, lon, root);
      }
    }
    if (positions.isEmpty) return;
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.fromList(positions),
      colors: Int32List.fromList(colors),
    );
    canvas.drawVertices(vertices, BlendMode.dst, Paint());
  }

  // ── The painted look (spec-18b) ───────────────────────────────────────────

  void _paintArt(Canvas canvas, Size size, GlobeProjection proj, Path outline, Rect disc, GlobeArt look) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF45ACEA), Color(0xFF9FDDF8), Color(0xFFFDEED2), Color(0xFFFFDDB8)],
          stops: [0, 0.45, 0.82, 1],
        ).createShader(box),
    );
    // Clouds in the sky, and a soft glow round the planet.
    final sky = <_Stand>[
      for (final (x, y, w) in const [(0.08, 0.17, 0.30), (0.86, 0.10, 0.34), (0.90, 0.93, 0.28), (0.14, 0.90, 0.24)])
        _Stand(0, GlobeSprite.cloud, Offset(size.width * x, size.height * y), size.width * w, 0),
    ];
    _drawStands(canvas, look, sky);
    canvas.drawPath(
      outline,
      Paint()
        ..color = const Color(0xB3FFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 22),
    );
    canvas.save();
    canvas.clipPath(outline);
    _paintMap(canvas, size, proj, look);
    _paintFootbridges(canvas, proj);
    // The light on a ball; close in there is no round edge left to shade.
    final round = (1 - (zoom - 1.5) / 1.5).clamp(0.0, 1.0).toDouble();
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.78,
          colors: [
            const Color(0x2EFFF6D8).withOpacity(0.18 * round),
            const Color(0x00000000),
            const Color(0x59062A5C).withOpacity(0.35 * round),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(disc),
    );
    canvas.restore();

    final stands = <_Stand>[];
    void stand(double lat, double lon, GlobeSprite s, double widthPx, {double rise = 0, int tint = 0, double fade = 1}) {
      final cl = math.cos(lat);
      final p = _V(cl * math.sin(lon), math.sin(lat), cl * math.cos(lon));
      final st = _standAt(proj, size, p, s, widthPx, tint: tint, fade: fade);
      if (st != null) stands.add(st);
    }

    const cellRad = kShoreCellRad;
    double pxAt(_V p) {
      final z = (p - proj._eye).dot(proj._f);
      return z <= 0.02 ? 0 : proj.focal * cellRad / z;
    }

    // What must stay clear: every letter, and a village's little houses.
    final zoomedIn = proj.cellPixels >= 5;
    final near = _cellsNearLetters(villages);
    // Trees are huge next to a word from space; walking down to the streets
    // they come to a street's size.
    final shrink = closeUp ? 1 - 0.62 * ((zoom - 3) / 9).clamp(0.0, 1.0) : 1.0;
    for (final d in globeDecorFor(takenSlots)) {
      final p = _V(d.x, d.y, d.z);
      if (p.dot(proj._eye) < 0.97) continue;
      final px = pxAt(p) * d.cells * shrink;
      if (px <= 2) continue;
      final peak = d.sprite == GlobeSprite.peakA || d.sprite == GlobeSprite.peakB || d.sprite == GlobeSprite.peakC;
      if (d.hush) {
        if (!isHushed(d.row, d.col, 0)) continue;
      } else if (!peak && hushThickness(bandAt(d.row, d.col)) > 0.9 && isHushed(d.row, d.col, 0)) {
        continue; // out of sight under solid Hush
      }
      if (near.contains(d.row * kPlanetBoard + d.col)) continue;
      if (!zoomedIn && _byHarbor(d)) continue;
      final st = _standAt(proj, size, p, d.sprite, px, tint: d.row * 7 + d.col * 3);
      if (st != null) stands.add(st);
    }
    stand(math.pi / 2, 0, GlobeSprite.lantern, math.min(proj.radius * 0.62, size.width * 0.55));
    stand(-21 * _deg, -20 * _deg, GlobeSprite.whale, proj.radius * 0.34);
    stand(-23 * _deg, 21 * _deg, GlobeSprite.octopus, proj.radius * 0.30);
    stand(-15 * _deg, 112 * _deg, GlobeSprite.whale, proj.radius * 0.28);
    stand(-18 * _deg, 205 * _deg, GlobeSprite.octopus, proj.radius * 0.26);

    for (final v in villages) {
      final lon = slotAngle(v.slot);
      // Closer in, the real letters take over and the port keeps its true size.
      final unit = zoomedIn ? proj.cellPixels * 5.2 : proj.radius * 0.30;
      final k = v.slot % 3;
      // Close in, the port faces the middle of the letters.
      final quay = zoomedIn ? _quays[v] ??= portAngle(v.slot, v.letters.keys) : lon;
      stand((zoomedIn ? -3.4 : -3.0) * _deg, quay, GlobeSprite.port, unit);
      stand((zoomedIn ? -5.2 : -8) * _deg, quay + (zoomedIn ? 2.2 : 8) * _deg,
          [GlobeSprite.boatGold, GlobeSprite.boatCoral, GlobeSprite.boatGreen][k], unit * 0.95);
      stand((zoomedIn ? -1.6 : 0.6) * _deg, quay + (zoomedIn ? -2.0 : -8) * _deg,
          [GlobeSprite.flagGold, GlobeSprite.flagCoral, GlobeSprite.flagGreen][k], unit * 0.95);
      if (!zoomedIn) {
        if (v.letters.isEmpty && v.buildings.isEmpty) {
          stand(1.5 * _deg, lon, GlobeSprite.star, unit);
        } else {
          const spots = [(4.5, -5.5), (9.5, -1.5), (4.0, 5.0), (10.5, 7.0)];
          final pics = [
            for (final w in v.buildings.take(4)) spriteForWord(w),
          ];
          if (pics.isEmpty) pics.add(GlobeSprite.houseGold);
          for (var i = 0; i < pics.length; i++) {
            stand(spots[i].$1 * _deg, lon + spots[i].$2 * _deg, pics[i], unit);
          }
        }
      }
    }
    // Waiting shores (spec-22 C): a small dock and a blank flag on each harbor
    // nobody lives at yet, under a soft mist (spec-22 D) that drifts a little
    // as the planet turns and lifts when someone moves in.
    void mist(int slot, double fade) {
      final lon = slotAngle(slot);
      final unit = zoomedIn ? proj.cellPixels * 5.2 : proj.radius * 0.30;
      for (var i = 0; i < _mistPuffs.length; i++) {
        final (lat, dLon, w) = _mistPuffs[i];
        final drift = 1.4 * math.sin(centerLon * 3 + i * 1.7 + slot);
        stand(lat * _deg, lon + (dLon + drift) * _deg, i.isEven ? GlobeSprite.puffWide : GlobeSprite.puff, unit * w,
            tint: slot + i, fade: fade * 0.8);
      }
    }

    liftingMist.forEach(mist);
    for (final slot in emptyHarbors) {
      mist(slot, 1);
      final lon = slotAngle(slot);
      final unit = zoomedIn ? proj.cellPixels * 5.2 : proj.radius * 0.30;
      stand((zoomedIn ? -3.4 : -3.0) * _deg, lon, GlobeSprite.port, unit * 0.7);
      stand((zoomedIn ? -1.6 : 0.6) * _deg, lon + (zoomedIn ? -2.0 : -6) * _deg, GlobeSprite.flagBlank, unit * 0.85);
    }
    var houseZ = double.infinity;
    final homes = <_Stand>[];
    if (zoomedIn) {
      if (closeUp) _paintGround(canvas, size, proj);
      for (final v in villages) {
        if (!closeUp) _paintTiles(canvas, proj, v, proj.cellPixels);
        for (final run in v.buildingRuns) {
          final down = run.cells.length > 1 && run.cells[1] - run.cells[0] == kPlanetBoard;
          final mid = down ? run.cells.first : run.cells[run.cells.length ~/ 2];
          // Behind the word, so no letter is hidden.
          var row = mid ~/ kPlanetBoard - 0.9, col = mid % kPlanetBoard + 0.5, size = 1.0;
          if (closeUp) {
            final home = homeOf(v, run.cells);
            if (home == null) continue;
            row = home.cell ~/ kPlanetBoard + kHouseRow;
            col = home.cell % kPlanetBoard + 0.5;
            size = home.scale;
          }
          final s = boardToSphere(row, col);
          final cl = math.cos(s.lat);
          final at = _V(cl * math.sin(s.lon), math.sin(s.lat), cl * math.cos(s.lon));
          final before = stands.length;
          stand(s.lat, s.lon, spriteForWord(run.word), closeUp ? pxAt(at) * kHouseCells * size : proj.cellPixels * 3.6);
          final falling = drop;
          if (falling != null && stands.length > before && run.cells.join() == falling.cells.join()) {
            final st = stands.removeLast();
            final up = (1 - falling.t) * proj.size.height * 0.5;
            if (falling.t > 0) {
              stands.add(_Stand(st.z, st.sprite, st.at.translate(0, -up), st.width, st.lean, st.tint));
            }
          }
          if (closeUp && stands.length > before) houseZ = math.min(houseZ, stands.last.z);
        }
        if (closeUp) {
          for (final home in blockHomesOf(v)) {
            final st = _homeStand(proj, v, home);
            if (st == null) continue;
            final falling = drop;
            if (falling != null && falling.cells.join() == home.cells.join()) {
              if (falling.t <= 0) continue;
              final up = (1 - falling.t) * proj.size.height * 0.5;
              homes.add(_Stand.home(st.z, st.home!, st.at.translate(0, -up), st.width, st.lean));
            } else {
              homes.add(st);
            }
          }
        }
      }
    }
    double depth(_Stand s) => s.sprite == GlobeSprite.lantern ? s.z - 0.12 : s.z;
    stands.sort((a, b) => depth(b).compareTo(depth(a)));
    final lamp = proj.project(math.pi / 2, 0);
    if (lamp.front) {
      final r = math.min(proj.radius * 0.55, 150.0);
      final c = lamp.p.translate(0, -math.min(proj.radius * 0.2, size.width * 0.18));
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xCCFFE08A), Color(0x44FFD36B), Color(0x00FFD36B)], stops: [0, 0.45, 1])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    if (closeUp && zoomedIn) {
      // Buildings (and what is further off) first, so no letter is ever hidden.
      final near = stands.indexWhere((s) => depth(s) < houseZ);
      final split = near < 0 ? stands.length : near;
      _drawStands(canvas, look, stands.sublist(0, split));
      // The rest (trees, ports, flags, mist) take turns with the blocks by
      // how far off they are, so a pier lamp behind a word never stands on it.
      // Villager homes stand on their own letters, so they take turns too.
      final between = homes.isEmpty
          ? stands.sublist(split)
          : ([...stands.sublist(split), ...homes]..sort((a, b) => depth(b).compareTo(depth(a))));
      _paintStreet(canvas, size, proj, villages, look, between, depth);
      _paintMarks(canvas, proj);
    } else {
      _drawStands(canvas, look, stands);
    }
    if (showTags) {
      for (final v in villages) {
        final at = proj.harborAt(v.slot);
        if (at == null) continue;
        final spot = zoomedIn && v.letters.isNotEmpty ? _tagSpot(proj, v, at) : at.translate(0, proj.radius * 0.20);
        _tag(canvas, v.name, spot, v.color);
      }
    }
  }

  static const _cellRad = kShoreCellRad;

  static _V _point(double row, double col) {
    final s = boardToSphere(row, col);
    final cl = math.cos(s.lat);
    return _V(cl * math.sin(s.lon), math.sin(s.lat), cl * math.cos(s.lon));
  }

  // Close up: grass and flowers on the ground, then (_paintStreet) every
  // letter as a raised block. One draw call each, so a big village stays
  // smooth.
  void _paintGround(Canvas canvas, Size size, GlobeProjection proj) {
    const point = _point;
    const cellRad = _cellRad;
    final screen = (Offset.zero & size).inflate(40);
    final bits = ((zoom - 5) / 4).clamp(0.0, 1.0).toDouble();
    if (bits > 0) {
      final here = sphereToBoard(proj.centerLat, proj.centerLon);
      final transforms = <RSTransform>[], rects = <Rect>[];
      final north = (900 / zoom).clamp(45, 80).round();
      for (var row = here.row.round() - north; row <= here.row.round() + 22; row++) {
        for (var col = here.col.round() - 40; col <= here.col.round() + 40; col++) {
          if (row < 1 || col < 1 || row >= kPlanetBoard - 1 || col >= kPlanetBoard - 1) continue;
          final hash = (row * 73856093 ^ col * 19349663) & 0x7fffffff;
          final n = (hash >> 7) % 100;
          if (n >= 26) continue;
          final cell = row * kPlanetBoard + col;
          if (villages.any((v) => v.letters.containsKey(cell))) continue;
          final band = bandAt(row, col);
          if (band == Band.deep || isBay(row, col, takenSlots)) continue;
          final kind = groundBitFor(band, n);
          if (kind < 0) continue;
          final p = point(row + 0.2 + (hash % 7) / 10, col + 0.2 + (hash % 5) / 8);
          final r = proj._projectPoint(p);
          if (!r.front || !screen.contains(r.p)) continue;
          final z = (p - proj._eye).dot(proj._f);
          final width = proj.focal * cellRad / z * 1.05 * bits;
          if (width < 4) continue;
          transforms.add(RSTransform.fromComponents(
            rotation: 0,
            scale: width / kBitCell,
            anchorX: kBitCell / 2,
            anchorY: kBitCell * 0.9,
            translateX: r.p.dx,
            translateY: r.p.dy,
          ));
          rects.add(Rect.fromLTWH(kind * kBitCell, 0, kBitCell, kBitCell));
        }
      }
      if (transforms.isNotEmpty) {
        canvas.drawAtlas(groundBits(), transforms, rects, null, null, null, Paint()..filterQuality = FilterQuality.medium);
      }
    }
  }

  void _paintMarks(Canvas canvas, GlobeProjection proj) {
    bool empty(int cell) => !villages.any((v) => v.letters.containsKey(cell));
    Path ring(int cell, double r) => Path()
      ..addPolygon([
        for (var i = 0; i < 24; i++)
          proj
              ._projectPoint(_point(cell ~/ kPlanetBoard + 0.5 + r * math.sin(i * math.pi / 12),
                  cell % kPlanetBoard + 0.5 + r * math.cos(i * math.pi / 12)))
              .p,
      ], true);
    ({Offset at, double cell})? spot(int cell) {
      final s = blockSpot(proj, cell ~/ kPlanetBoard + 0.0, cell % kPlanetBoard + 0.0);
      return s == null || s.cell < 8 || !(Offset.zero & proj.size).inflate(s.cell).contains(s.at) ? null : s;
    }

    for (final m in marks) {
      final s = spot(m.cell);
      if (s == null || !empty(m.cell)) continue;
      canvas.drawPath(ring(m.cell, 0.3), Paint()..color = m.color.withOpacity(m.seen ? 0.35 : 0.18));
      canvas.drawPath(
        ring(m.cell, 0.42),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = m.color.withOpacity(m.seen ? 0.95 : 0.5),
      );
    }
    final star = starCell;
    if (star != null && empty(star)) {
      if (spot(star) case final s?) paintGoldStar(canvas, s.at, s.cell * 0.8, quiet: starQuiet);
    }
    for (final cell in highlight) {
      final top = blockTop(proj, cell);
      if (top == null) continue;
      canvas.drawPath(
        Path()..addPolygon(top, true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round
          ..color = WColors.sun,
      );
    }
  }

  // Every village's blocks go into one list sorted far to near, so a block in
  // front always covers the one behind it, also where two people's letters
  // stand side by side.
  void _paintStreet(Canvas canvas, Size size, GlobeProjection proj, List<GlobeVillage> villages, GlobeArt look,
      List<_Stand> between, double Function(_Stand) depth) {
    const point = _point;
    const cellRad = _cellRad;
    final screen = (Offset.zero & size).inflate(40);
    const lift = kBlockLift;
    final blocks = <({double z, int cell, GlobeVillage v, Map<int, int> walls})>[];
    for (final v in villages) {
      final walls = <int, int>{};
      for (final run in v.buildingRuns) {
        for (final c in run.cells) {
          walls[c] = 1 + run.word.codeUnits.fold<int>(0, (a, b) => a + b) % (kBlockColors.length - 1);
        }
      }
      for (final cell in v.letters.keys) {
        final p = point(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
        final r = proj._projectPoint(p);
        if (!r.front) continue;
        final z = (p - proj._eye).dot(proj._f);
        if (!screen.inflate(proj.focal * cellRad / z).contains(r.p)) continue;
        blocks.add((z: z, cell: cell, v: v, walls: walls));
      }
    }
    blocks.sort((a, b) => b.z.compareTo(a.z));
    final pos = <double>[], tex = <double>[];
    // [turn] (spec-41): the harbor's quarter turns. Its board is shown turned,
    // so the letter's picture is turned the other way to stand upright.
    void quad(List<Offset> o, Rect t, [int turn = 0]) {
      for (final i in const [0, 1, 2, 0, 2, 3]) {
        pos
          ..add(o[i].dx)
          ..add(o[i].dy);
        final c = (i + turn) % 4; // texture corner: 0 TL, 1 TR, 2 BR, 3 BL
        tex
          ..add(c == 0 || c == 3 ? t.left : t.right)
          ..add(c < 2 ? t.top : t.bottom);
      }
    }

    double area(List<Offset> q) {
      var a = 0.0;
      for (var i = 0; i < q.length; i++) {
        final m = q[i], n = q[(i + 1) % q.length];
        a += m.dx * n.dy - n.dx * m.dy;
      }
      return a;
    }

    final paint = Paint()
      ..shader = ui.ImageShader(blockSheet(), TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium);
    void flush() {
      if (pos.isEmpty) return;
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList(pos), textureCoordinates: Float32List.fromList(tex)),
        BlendMode.srcOver,
        paint,
      );
      pos.clear();
      tex.clear();
    }

    var next = 0;
    for (final b in blocks) {
      // Whatever stands further off than this block goes down first.
      var upTo = next;
      while (upTo < between.length && depth(between[upTo]) > b.z) {
        upTo++;
      }
      if (upTo > next) {
        flush();
        _drawStands(canvas, look, between.sublist(next, upTo));
        next = upTo;
      }
      final v = b.v;
      final row = b.cell ~/ kPlanetBoard, col = b.cell % kPlanetBoard;
      final loose = v.loose.contains(b.cell);
      final color = loose ? kLooseRow : b.walls[b.cell] ?? (v.mine ? tintRowFor(myTileTint) : tintRowForTile(v.tile));
      const g = 0.03;
      // A letter that isn't settled stands a little crooked, as in Words.
      final k = loose ? 0.07 : 0.0;
      final base = [
        point(row + g + k, col + g),
        point(row + g, col + 1 - g - k),
        point(row + 1 - g - k, col + 1 - g),
        point(row + 1 - g, col + g + k),
      ];
      final low = [for (final p in base) proj._projectPoint(p).p];
      final top = [for (final p in base) proj._projectPoint(p * lift).p];
      final side = Rect.fromLTWH(26 * kBlockCell, color * kBlockCell, kBlockCell, kBlockCell).deflate(2);
      final dark = Rect.fromLTWH(27 * kBlockCell, color * kBlockCell, kBlockCell, kBlockCell).deflate(2);
      for (var i = 0; i < 4; i++) {
        final j = (i + 1) % 4;
        // Seen from outside: next top, this top, this ground, next ground.
        // Only the sides that face you.
        final face = [top[j], top[i], low[i], low[j]];
        if (area(face) > 0) quad(face, i.isEven ? side : dark);
      }
      final letter = v.letters[b.cell]!.codeUnitAt(0) - 65;
      quad(top, Rect.fromLTWH(letter * kBlockCell, color * kBlockCell, kBlockCell, kBlockCell).deflate(1),
          harborTurn(v.slot));
    }
    flush();
    _drawStands(canvas, look, between.sublist(next));
  }

  bool _byHarbor(GlobeDecor d) {
    for (final v in villages) {
      final h = harborCell(v.slot);
      final dr = d.row - h ~/ kPlanetBoard, dc = d.col - h % kPlanetBoard;
      if (dr * dr + dc * dc < 22 * 22) return true;
    }
    return false;
  }

  static GlobeSprite spriteForWord(String word) => switch (word) {
        'BARN' => GlobeSprite.barn,
        'FARM' => GlobeSprite.farm,
        'TOWER' => GlobeSprite.tower,
        'BRIDGE' => GlobeSprite.bridge,
        'GARDEN' => GlobeSprite.garden,
        'HOUSE' => GlobeSprite.houseRed,
        'MILL' => GlobeSprite.mill,
        'WELL' => GlobeSprite.well,
        'HUT' => GlobeSprite.hut,
        'DOCK' => GlobeSprite.dock,
        'BOAT' => GlobeSprite.boat,
        'SHELL' => GlobeSprite.shell,
        'DEN' => GlobeSprite.den,
        'CABIN' => GlobeSprite.cabin,
        'SWING' => GlobeSprite.swing,
        'LODGE' => GlobeSprite.lodge,
        'DAM' => GlobeSprite.dam,
        'CANOE' => GlobeSprite.canoe,
        'FORT' => GlobeSprite.fort,
        'CASTLE' => GlobeSprite.castle,
        'STATUE' => GlobeSprite.statue,
        'CAVE' => GlobeSprite.cave,
        'MINE' => GlobeSprite.mine,
        'IGLOO' => GlobeSprite.igloo,
        'TUNNEL' => GlobeSprite.tunnel,
        // The Cloud Cap's borrow pictures until the art pass (spec-19).
        'BELL' => GlobeSprite.tower,
        'KITE' => GlobeSprite.flagGold,
        'BALLOON' => GlobeSprite.garden,
        'WINDMILL' => GlobeSprite.mill,
        _ => const [
            GlobeSprite.houseRed,
            GlobeSprite.houseBlue,
            GlobeSprite.houseGold,
            GlobeSprite.houseGreen,
            GlobeSprite.housePurple,
          ][word.codeUnits.fold<int>(0, (a, b) => a + b) % 5],
      };

  /// Footbridges over the Ribbon River (spec-21): wooden planks with a rail
  /// each side, drawn flat on the ground, like the river itself.
  void _paintFootbridges(Canvas canvas, GlobeProjection proj) {
    for (final v in villages) {
      for (var i = 0; i < math.min(v.footbridges, kMaxFootbridges); i++) {
        final spot = footbridgeSpot(v.slot, i);
        ({Offset p, bool front, double depth}) at(double d, double side) {
          // [side] in squares across the bridge, along the river.
          final lon = spot.angle + side / d;
          return proj.project(latOfDistance(d), lon);
        }

        final a = at(spot.from, 0), b = at(spot.to, 0);
        if (!a.front || !b.front) continue;
        final along = b.p - a.p;
        final length = along.distance;
        if (length < 5) continue; // too small to see from up here
        // Its width on screen, from one square across the river.
        final across = at((spot.from + spot.to) / 2, 0.8).p - at((spot.from + spot.to) / 2, -0.8).p;
        final w = math.max(across.distance, length * 0.22);
        final u = along / length;
        final n = Offset(-u.dy, u.dx);
        Path strip(double half) => Path()
          ..moveTo(a.p.dx + n.dx * half, a.p.dy + n.dy * half)
          ..lineTo(b.p.dx + n.dx * half, b.p.dy + n.dy * half)
          ..lineTo(b.p.dx - n.dx * half, b.p.dy - n.dy * half)
          ..lineTo(a.p.dx - n.dx * half, a.p.dy - n.dy * half)
          ..close();
        canvas.drawPath(strip(w / 2 + 1), Paint()..color = const Color(0x66000000));
        canvas.drawPath(strip(w / 2), Paint()..color = const Color(0xFFC8894D));
        final line = Paint()
          ..color = const Color(0xFF7A4A22)
          ..strokeWidth = math.max(1, w * 0.08);
        // Planks across, then the rails along each side.
        final planks = math.max(3, (length / math.max(3, w * 0.35)).round());
        for (var k = 1; k < planks; k++) {
          final c = a.p + along * (k / planks);
          canvas.drawLine(c + n * (w / 2), c - n * (w / 2), line);
        }
        final rail = Paint()
          ..color = const Color(0xFF5C3517)
          ..strokeWidth = math.max(1.2, w * 0.14)
          ..strokeCap = StrokeCap.round;
        for (final side in [1.0, -1.0]) {
          canvas.drawLine(a.p + n * (side * w / 2), b.p + n * (side * w / 2), rail);
        }
      }
    }
  }

  _Stand? _standAt(GlobeProjection proj, Size size, _V p, GlobeSprite s, double width, {int tint = 0, double fade = 1}) {
    // Things grow in over the horizon instead of popping.
    final over = ((p.dot(proj._eye) - 0.97) / 0.08).clamp(0.0, 1.0).toDouble();
    if (over <= 0.05) return null;
    width *= over;
    final v = p - proj._eye;
    final z = v.dot(proj._f);
    if (z <= 0.05) return null;
    final at = Offset(proj.cx + proj.focal * v.dot(proj._r) / z, proj.cy - proj.focal * v.dot(proj._u) / z);
    if (at.dx < -width || at.dy < -width || at.dx > size.width + width || at.dy > size.height + width) return null;
    // Pictures lean outward with the ground, but mostly stay upright.
    final lean = math.atan2(p.dot(proj._r), p.dot(proj._u) + 1.1);
    return _Stand(z, s, at, width, lean, tint, fade);
  }

  void _drawStands(Canvas canvas, GlobeArt look, List<_Stand> stands) {
    // Homes have a sheet of their own, so each run of one sheet is one call.
    for (var from = 0; from < stands.length;) {
      final homes = stands[from].home != null;
      var to = from + 1;
      while (to < stands.length && (stands[to].home != null) == homes) {
        to++;
      }
      _drawSheet(canvas, homes ? look.homes : look.sprites, stands.sublist(from, to));
      from = to;
    }
  }

  void _drawSheet(Canvas canvas, ui.Image sheet, List<_Stand> stands) {
    const c = GlobeSprite.cell;
    canvas.drawAtlas(
      sheet,
      [
        for (final s in stands)
          RSTransform.fromComponents(
            rotation: s.lean,
            scale: s.width / c,
            anchorX: c / 2,
            anchorY: c * 0.82,
            translateX: s.at.dx,
            translateY: s.at.dy,
          ),
      ],
      [for (final s in stands) s.home ?? s.sprite.rect],
      [
        // Puffs get a touch of lilac and blue so a bank of Hush has depth.
        for (final s in stands)
          (s.sprite == GlobeSprite.puff || s.sprite == GlobeSprite.puffWide
                  ? _puffTints[s.tint % _puffTints.length]
                  : const Color(0xFFFFFFFF))
              .withOpacity(s.fade),
      ],
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  // The painted map wrapped round the sphere, then a pale mist over the land
  // the Hush still covers (the puffs stand on it).
  void _paintMap(Canvas canvas, Size size, GlobeProjection proj, GlobeArt look) {
    final map = look.mapFor(takenSlots);
    final k = map.width / kMapSpan;
    final screen = Offset.zero & size;
    final split = detail == GlobeDetail.coarse ? 26.0 : 18.0;
    final pos = <double>[], tex = <double>[], colors = <int>[];
    final kinds = _kindsFor(takenSlots);
    var misty = false;

    void corner(double lat, double lon, Offset p) {
      final b = sphereToBoard(lat, lon);
      pos
        ..add(p.dx)
        ..add(p.dy);
      tex
        ..add((b.col + 0.5 - kMapFrom) * k)
        ..add((b.row + 0.5 - kMapFrom) * k);
      var color = 0x00E4EBFA;
      final row = b.row.round(), col = b.col.round();
      if (row >= 0 && col >= 0 && row < kPlanetBoard && col < kPlanetBoard) {
        final i = row * kPlanetBoard + col;
        if (kinds[i] == -2) kinds[i] = _kindAtCompute(takenSlots, row, col);
        if (kinds[i] >= 0 && isHushed(row, col, lon)) {
          final t = hushThickness(Band.values[kinds[i]]);
          color = ((0xE6 * t).round() << 24) | 0xE4EBFA;
          misty = misty || t > 0;
        }
      }
      colors.add(color);
    }

    void tile(double lat, double lon, double h, double w) {
      final mLat = lat + h / 2, mLon = lon + w / 2;
      final c = proj.project(mLat, mLon);
      final reach = math.max(h, w * math.cos(mLat));
      if (c.depth * proj._eyeLen - 1 < -reach * 1.5 * proj._eyeLen) return;
      final z = proj._zOf(mLat, mLon);
      if (z < -reach) return; // wholly behind the camera
      final px = z <= 0.02 ? double.infinity : proj.focal * reach / z;
      if (z > 0.02 && !screen.inflate(px * 1.5 + 8).contains(c.p)) return;
      if (px > split && h > 0.2 * _deg) {
        tile(lat, lon, h / 2, w / 2);
        tile(lat, lon + w / 2, h / 2, w / 2);
        tile(lat + h / 2, lon, h / 2, w / 2);
        tile(lat + h / 2, lon + w / 2, h / 2, w / 2);
        return;
      }
      final p0 = proj.project(lat, lon), p1 = proj.project(lat, lon + w);
      final p2 = proj.project(lat + h, lon + w), p3 = proj.project(lat + h, lon);
      if (!p0.front && !p1.front && !p2.front && !p3.front) return;
      // A corner just over the horizon still projects to a good point; one
      // behind the camera does not.
      if (proj._zOf(lat, lon) < 0.02 || proj._zOf(lat, lon + w) < 0.02) return;
      if (proj._zOf(lat + h, lon + w) < 0.02 || proj._zOf(lat + h, lon) < 0.02) return;
      corner(lat, lon, p0.p);
      corner(lat, lon + w, p1.p);
      corner(lat + h, lon + w, p2.p);
      corner(lat, lon, p0.p);
      corner(lat + h, lon + w, p2.p);
      corner(lat + h, lon, p3.p);
    }

    canvas.drawColor(const Color(0xFF2383CF), BlendMode.srcOver);
    const root = 18 * _deg;
    for (var lat = -36 * _deg; lat < math.pi / 2 - 1e-9; lat += root) {
      for (var lon = 0.0; lon < 2 * math.pi - 1e-9; lon += root) {
        tile(lat, lon, root, root);
      }
    }
    if (pos.isEmpty) return;
    final positions = Float32List.fromList(pos);
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, positions, textureCoordinates: Float32List.fromList(tex)),
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(map, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
            filterQuality: FilterQuality.medium),
    );
    if (misty) {
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, positions, colors: Int32List.fromList(colors)),
        BlendMode.dst,
        Paint(),
      );
    }
  }

  // A soft shade towards the rim (the curve) and a thin atmosphere line along
  // the horizon.
  void _paintShading(Canvas canvas, GlobeProjection proj, Path outline, Rect disc) {
    canvas.save();
    canvas.clipPath(outline);
    canvas.drawRect(
      disc.inflate(10),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 1.05,
          colors: [Colors.white.withOpacity(0.10), Colors.transparent, Colors.black.withOpacity(0.38)],
          stops: const [0, 0.55, 1],
        ).createShader(disc),
    );
    canvas.restore();
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF9BD3F0).withOpacity(0.8),
    );
  }

  void _paintLantern(Canvas canvas, GlobeProjection proj) {
    final top = proj.project(math.pi / 2, 0);
    if (!top.front) return;
    final c = top.p;
    final r = math.min(proj.radius * 0.12, 90.0);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          WColors.sun.withOpacity(0.75),
          WColors.sun.withOpacity(0),
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(c, r * 0.16, Paint()..color = WColors.sun);
  }

  // Static drawings in the Deep (Inky, Gulp, Nessa): spec-18 only draws them.
  void _paintSeaFriends(Canvas canvas, GlobeProjection proj) {
    void friend(double latD, double lonD, void Function(Offset p, double s) draw) {
      final r = proj.project(latD * _deg, lonD * _deg);
      if (!r.front || r.depth < 0.12) return;
      draw(r.p, math.min(proj.radius * 0.035, 60.0) * (0.6 + r.depth));
    }

    friend(-24, 20, (p, s) {
      // Inky: a round head and eight little arms.
      canvas.drawCircle(p, s, Paint()..color = const Color(0xFFB07AD6));
      for (var i = 0; i < 8; i++) {
        final a = math.pi * (0.15 + 0.1 * i);
        canvas.drawLine(p.translate(math.cos(a) * s * 0.7, s * 0.6),
            p.translate(math.cos(a) * s * 1.6, s * 1.5 + math.sin(a) * s * 0.3),
            Paint()
              ..color = const Color(0xFFB07AD6)
              ..strokeWidth = math.max(1.5, s * 0.22)
              ..strokeCap = StrokeCap.round);
      }
      canvas.drawCircle(p.translate(-s * 0.3, -s * 0.1), s * 0.14, Paint()..color = WColors.white);
      canvas.drawCircle(p.translate(s * 0.3, -s * 0.1), s * 0.14, Paint()..color = WColors.white);
    });
    friend(-18, -35, (p, s) {
      // Gulp: a whale, round and cheerful.
      final body = Rect.fromCenter(center: p, width: s * 3, height: s * 1.5);
      canvas.drawOval(body, Paint()..color = const Color(0xFF6C8FC7));
      canvas.drawCircle(p.translate(s * 1.5, -s * 0.2), s * 0.5, Paint()..color = const Color(0xFF6C8FC7));
      canvas.drawCircle(p.translate(-s * 0.9, -s * 0.2), s * 0.12, Paint()..color = WColors.ink);
    });
    friend(-28, -80, (p, s) {
      // Nessa: a ribbon serpent.
      final path = Path()..moveTo(p.dx - s * 2, p.dy);
      for (var i = 1; i <= 4; i++) {
        path.quadraticBezierTo(
            p.dx - s * 2 + s * i, p.dy + (i.isOdd ? -s : s), p.dx - s * 2 + s * i + s * 0.5, p.dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, s * 0.5)
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF52B788));
    });
  }

  void _paintVillage(Canvas canvas, Size size, GlobeProjection proj, GlobeVillage v, Offset at) {
    final cell = proj.cellPixels;
    if (cell >= 5 && v.letters.isNotEmpty) {
      _paintTiles(canvas, proj, v, cell);
      if (showTags) _tag(canvas, v.name, _tagSpot(proj, v, at), v.color);
      return;
    }
    final s = math.min(proj.radius * 0.075, 70.0);
    final depth = proj.project(0, slotAngle(v.slot)).depth;
    final squash = (0.35 + 0.4 * depth).clamp(0.3, 0.8);
    // The plate the village stands on.
    final plate = Rect.fromCenter(center: at, width: s * 5.2, height: s * 5.2 * squash);
    canvas.drawOval(plate, Paint()..color = const Color(0xFFD9C28A));
    canvas.drawOval(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = WColors.ink.withOpacity(0.6),
    );
    // Up to four little buildings.
    final words = v.buildings.take(4).toList();
    for (var i = 0; i < words.length; i++) {
      final x = at.dx + (i - (words.length - 1) / 2) * s * 1.15;
      final y = at.dy - s * 0.2 + (i.isOdd ? s * 0.25 : 0);
      _house(canvas, Offset(x, y), s * 0.95, _wallFor(words[i]));
    }
    if (words.isEmpty) {
      _house(canvas, at.translate(0, -s * 0.2), s * 0.95, v.color);
    }
    if (showTags) _tag(canvas, v.name, at.translate(0, s * 0.9 * (squash + 0.5)), v.color);
  }

  Offset _tagSpot(GlobeProjection proj, GlobeVillage v, Offset at) {
    // Just above the highest tile that is on screen, else beside the harbor.
    var top = at.dy;
    for (final i in v.letters.keys) {
      final p = _centerOf(proj, i ~/ kPlanetBoard, i % kPlanetBoard);
      if (p != null && p.dy < top) top = p.dy;
    }
    return Offset(at.dx, top - proj.cellPixels * 1.2 - 14);
  }

  Offset? _centerOf(GlobeProjection proj, int row, int col) {
    final s = boardToSphere(row + 0.5, col + 0.5);
    final r = proj.project(s.lat, s.lon);
    return r.front ? r.p : null;
  }

  // The village's own tiles on the curved surface: each board cell is a
  // quad whose corners follow the sphere, so tiles shrink and slant towards
  // the rim.
  void _paintTiles(Canvas canvas, GlobeProjection proj, GlobeVillage v, double cell) {
    final colors = <int, Color>{};
    final roofs = <Offset>[];
    for (final run in v.buildingRuns) {
      final wall = _wallFor(run.word);
      for (final c in run.cells) {
        colors[c] = wall;
      }
      final mid = run.cells[run.cells.length ~/ 2];
      final p = _centerOf(proj, mid ~/ kPlanetBoard, mid % kPlanetBoard);
      if (p != null) roofs.add(p);
    }
    final fill = Paint();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell >= 12 ? 1.6 : 1
      ..color = WColors.ink.withOpacity(0.85);
    final entries = v.letters.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    for (final e in entries) {
      final row = e.key ~/ kPlanetBoard, col = e.key % kPlanetBoard;
      final pts = <Offset>[];
      var ok = true;
      for (final corner in const [(0, 0), (0, 1), (1, 1), (1, 0)]) {
        final s = boardToSphere(row + corner.$1.toDouble(), col + corner.$2.toDouble());
        final r = proj.project(s.lat, s.lon);
        if (!r.front) {
          ok = false;
          break;
        }
        pts.add(r.p);
      }
      if (!ok) continue;
      final quad = Path()..addPolygon(pts, true);
      if (art != null) {
        // A thick wooden block: the side facing you, below the letter.
        canvas.drawPath(quad.shift(Offset(0, cell * 0.22)), Paint()..color = const Color(0xFF8A6A45));
        canvas.drawPath(quad.shift(Offset(0, cell * 0.22)), edge);
      }
      fill.color = colors[e.key] ?? _tile;
      canvas.drawPath(quad, fill);
      canvas.drawPath(quad, edge);
      if (cell >= (art == null ? 13 : 8)) {
        final c = Offset(
          (pts[0].dx + pts[1].dx + pts[2].dx + pts[3].dx) / 4,
          (pts[0].dy + pts[1].dy + pts[2].dy + pts[3].dy) / 4,
        );
        final size = (cell * 0.62).round();
        final tp = _letterPainters.putIfAbsent(
          '${e.value}$size',
          () => TextPainter(
            text: TextSpan(
              text: e.value,
              style: TextStyle(fontFamily: 'LilitaOne', fontSize: size.toDouble(), color: WColors.ink),
            ),
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.noScaling,
          )..layout(),
        );
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      }
    }
    if (cell >= 7 && art == null) {
      for (final p in roofs) {
        _house(canvas, p.translate(0, -cell * 0.35), cell * 1.1, Colors.transparent, bodyless: true);
      }
    }
  }

  Color _wallFor(String word) {
    const palette = [
      Color(0xFFE8A87C),
      Color(0xFFF2D16B),
      Color(0xFF9FD3C7),
      Color(0xFFE5989B),
      Color(0xFFB5C99A),
    ];
    return palette[word.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length];
  }

  void _house(Canvas canvas, Offset base, double s, Color wall, {bool bodyless = false}) {
    final body = Rect.fromLTWH(base.dx - s * 0.5, base.dy - s * 0.8, s, s * 0.8);
    if (!bodyless) canvas.drawRect(body, Paint()..color = wall);
    canvas.drawPath(
      Path()
        ..moveTo(base.dx - s * 0.65, base.dy - s * 0.8)
        ..lineTo(base.dx, base.dy - s * 1.45)
        ..lineTo(base.dx + s * 0.65, base.dy - s * 0.8)
        ..close(),
      Paint()..color = WColors.brick,
    );
    if (!bodyless) {
      canvas.drawRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = WColors.ink,
      );
    }
  }

  void _tag(Canvas canvas, String text, Offset center, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'AtkinsonHyperlegible',
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: WColors.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: 120);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: tp.width + 16, height: tp.height + 6),
      const Radius.circular(10),
    );
    canvas.drawRRect(rect, Paint()..color = WColors.card);
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = WColors.ink,
    );
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(GlobePainter oldDelegate) =>
      oldDelegate.centerLon != centerLon ||
      oldDelegate.centerLat != centerLat ||
      oldDelegate.rollBase != rollBase ||
      oldDelegate.zoom != zoom ||
      oldDelegate.villages != villages ||
      oldDelegate.takenSlots != takenSlots ||
      oldDelegate.emptyHarbors.length != emptyHarbors.length ||
      !mapEquals(oldDelegate.liftingMist, liftingMist) ||
      !oldDelegate.emptyHarbors.containsAll(emptyHarbors) ||
      oldDelegate.showTags != showTags ||
      oldDelegate.art != art ||
      oldDelegate.closeUp != closeUp ||
      !identical(oldDelegate.marks, marks) ||
      oldDelegate.highlight != highlight ||
      oldDelegate.starCell != starCell ||
      oldDelegate.starQuiet != starQuiet ||
      oldDelegate.drop != drop ||
      oldDelegate.detail != detail;
}

// Where each building stands: the nearest open ground to its word, so no
// house hides a letter. Keyed by the run's first cell and direction. With no
// room nearby the house is smaller.
Map<int, ({int cell, double scale})> _homesFor(GlobeVillage v) {
  final used = <int>{};
  final out = <int, ({int cell, double scale})>{};
  bool open(int row, int col, int up, int wide) {
    for (var r = row - up; r <= row; r++) {
      for (var c = col - wide; c <= col + wide; c++) {
        final i = r * kPlanetBoard + c;
        if (v.letters.containsKey(i) || used.contains(i)) return false;
      }
    }
    return true;
  }

  for (final run in v.buildingRuns) {
    if (run.cells.isEmpty) continue;
    var best = -1, bestUp = 0, bestWide = 0;
    var bestScale = 0.5, bestD = double.infinity;
    for (final (scale, up, wide, reach) in const [(1.0, 3, 2, 7), (0.75, 2, 2, 7), (0.5, 2, 1, 9)]) {
      for (var r = run.cells.first ~/ kPlanetBoard - reach; r <= run.cells.last ~/ kPlanetBoard + reach; r++) {
        for (var c = run.cells.first % kPlanetBoard - reach; c <= run.cells.last % kPlanetBoard + reach; c++) {
          if (!open(r, c, up, wide)) continue;
          for (final i in run.cells) {
            final dr = r - up / 3 - i ~/ kPlanetBoard, dc = c - i % kPlanetBoard;
            final d = (dr * dr + dc * dc).toDouble();
            if (d < bestD) {
              bestD = d;
              best = r * kPlanetBoard + c;
              bestScale = scale;
              bestUp = up;
              bestWide = wide;
            }
          }
        }
      }
      // Near enough to read as this word's house.
      if (best >= 0) break;
    }
    if (best < 0) best = run.cells.first - kPlanetBoard;
    final r0 = best ~/ kPlanetBoard, c0 = best % kPlanetBoard;
    for (var r = r0 - bestUp; r <= r0; r++) {
      for (var c = c0 - bestWide; c <= c0 + bestWide; c++) {
        used.add(r * kPlanetBoard + c);
      }
    }
    out[_homeKey(run.cells)] = (cell: best, scale: bestScale);
  }
  return out;
}

int _homeKey(List<int> cells) =>
    cells.first * 2 + (cells.length > 1 && cells[1] - cells[0] == kPlanetBoard ? 1 : 0);

/// The squares the buildings stand on (and how big), by [homeOf]'s key.
Map<int, ({int cell, double scale})> homesOf(GlobeVillage v) => _homes[v] ??= _homesFor(v);

/// Where the building of the word on [cells] stands.
({int cell, double scale})? homeOf(GlobeVillage v, List<int> cells) =>
    cells.isEmpty ? null : homesOf(v)[_homeKey(cells)];

/// The building's picture on the screen (what isn't see-through), or null when
/// it is out of sight.
Rect? houseRect(GlobeProjection proj, GlobeVillage v, List<int> cells) {
  final home = homeOf(v, cells);
  if (home == null) return null;
  final p = GlobePainter._point(home.cell ~/ kPlanetBoard + kHouseRow, home.cell % kPlanetBoard + 0.5);
  final r = proj._projectPoint(p);
  if (!r.front) return null;
  final w = proj.focal * GlobePainter._cellRad / (p - proj._eye).dot(proj._f) * kHouseCells * home.scale;
  return Rect.fromLTRB(r.p.dx - w * 0.26, r.p.dy - w * 0.5, r.p.dx + w * 0.26, r.p.dy + w * 0.1);
}

/// The villager homes standing on [v]'s settled letters.
List<BlockHome> blockHomesOf(GlobeVillage v) => _blockHomes[v] ??= blockHomesOn({
      for (final c in v.letters.keys)
        if (!v.loose.contains(c)) c,
    });

final _blockHomes = Expando<List<BlockHome>>();

/// How many squares wide each home's picture is (the house itself is about
/// half of it), by [HomeKind.index].
const _homePictureCells = [3.45, 3.85, 4.2, 5.2, 5.2];

/// The house itself within its picture, as parts of the picture's width from
/// the middle of its doorstep (left, top, right, bottom).
const _homeBody = [
  Rect.fromLTRB(-0.25, -0.60, 0.24, 0.0),
  Rect.fromLTRB(-0.35, -0.51, 0.37, 0.0),
  Rect.fromLTRB(-0.30, -0.65, 0.32, 0.0),
  Rect.fromLTRB(-0.33, -0.66, 0.33, 0.0),
  Rect.fromLTRB(-0.34, -0.71, 0.35, 0.0),
];

/// Where each home's smoke comes out, as parts of the picture's width.
const _homeChimney = [Offset(0.13, -0.52), Offset(0.24, -0.49), Offset(0.21, -0.62), Offset(0.21, -0.55), Offset(0.14, -0.58)];

double _homeWidthCells(BlockHome home, int turn) {
  // A longer block gets a bigger house; one seen end on, a slightly smaller.
  final grow = (home.wide(turn) / home.kind.across).clamp(0.82, 1.5).toDouble();
  return _homePictureCells[home.kind.index] * grow;
}

_Stand? _homeStand(GlobeProjection proj, GlobeVillage v, BlockHome home) {
  final turn = harborTurn(v.slot);
  final step = home.doorstep(turn);
  final ground = GlobePainter._point(step.row, step.col);
  final p = ground * kBlockLift;
  final r = proj._projectPoint(p);
  if (!r.front) return null;
  // Squares stretch sideways towards the Lantern, so the block is measured as
  // it shows on the screen.
  final half = home.wide(turn) / 2;
  final dr = turn.isOdd ? half : 0.0, dc = turn.isOdd ? 0.0 : half;
  final a = proj._projectPoint(GlobePainter._point(step.row - dr, step.col - dc) * kBlockLift).p;
  final b = proj._projectPoint(GlobePainter._point(step.row + dr, step.col + dc) * kBlockLift).p;
  final w = (a - b).distance / home.wide(turn) * _homeWidthCells(home, turn);
  if (!(Offset.zero & proj.size).inflate(w).contains(r.p)) return null;
  final lean = math.atan2(p.dot(proj._r), p.dot(proj._u) + 1.1);
  return _Stand.home((ground - proj._eye).dot(proj._f), homeArtRect(home.kind.index, home.band), r.p, w, lean);
}

/// The home's house on the screen and where its smoke rises, or null when it
/// is out of sight.
({Rect house, Offset chimney, double cell})? homeSpot(GlobeProjection proj, GlobeVillage v, BlockHome home) {
  final st = _homeStand(proj, v, home);
  if (st == null) return null;
  final b = _homeBody[home.kind.index], c = _homeChimney[home.kind.index];
  final w = st.width;
  return (
    house: Rect.fromLTRB(st.at.dx + b.left * w, st.at.dy + b.top * w, st.at.dx + b.right * w, st.at.dy + b.bottom * w),
    chimney: st.at + c * w,
    cell: w / _homeWidthCells(home, harborTurn(v.slot)),
  );
}

/// The four corners of a letter's block top on the screen (back left first),
/// or null when it is out of sight.
List<Offset>? blockTop(GlobeProjection proj, int cell) {
  final row = cell ~/ kPlanetBoard, col = cell % kPlanetBoard;
  final out = <Offset>[];
  for (final (r, c) in const [(0, 0), (0, 1), (1, 1), (1, 0)]) {
    final at = proj._projectPoint(GlobePainter._point(row + r.toDouble(), col + c.toDouble()) * kBlockLift);
    if (!at.front) return null;
    out.add(at.p);
  }
  return out;
}

/// The middle of a block's top at ([row], [col]) on the screen (fractions: part
/// of the way to the next square), and how many pixels a square is there.
({Offset at, double cell})? blockSpot(GlobeProjection proj, double row, double col) {
  final p = GlobePainter._point(row + 0.5, col + 0.5) * kBlockLift;
  final r = proj._projectPoint(p);
  if (!r.front) return null;
  return (at: r.p, cell: proj.focal * GlobePainter._cellRad / (p - proj._eye).dot(proj._f));
}

/// The magic-word runs on a board, for colouring a village's building tiles
/// on the globe. Only exact runs (a whole across or down line) count, and
/// only in their own region (spec-22 E) unless [kept] from before.
List<({String word, List<int> cells})> magicRunsOn(Map<int, String> letters,
    {List<WordRun> kept = const [], int turn = 0}) {
  final out = <({String word, List<int> cells})>[];
  bool builds(String word, List<int> cells, bool across) =>
      kept.contains(WordRun(word, cells, across)) || buildingAt(word, cells) != null;
  void scan(bool across) {
    // [across] here is a row of the grid; the reading (spec-41) may differ.
    final keys = letters.keys.toList()..sort();
    final seen = <int>{};
    for (final k in keys) {
      if (seen.contains(k)) continue;
      final step = across ? 1 : kPlanetBoard;
      final before = k - step;
      final startsRun = !letters.containsKey(before) ||
          (across && k % kPlanetBoard == 0) ||
          (!across && before < 0);
      if (!startsRun) continue;
      final cells = <int>[];
      var i = k;
      while (letters.containsKey(i)) {
        cells.add(i);
        seen.add(i);
        if (across && (i + 1) % kPlanetBoard == 0) break;
        i += step;
      }
      final reading = readingOf(across, turn);
      final ordered = reading.reversed ? cells.reversed.toList() : cells;
      final word = ordered.map((c) => letters[c]!).join();
      if (cells.length > 1 && builds(word, ordered, reading.across)) out.add((word: word, cells: ordered));
    }
  }

  scan(true);
  scan(false);
  return out;
}

/// Hush by climb: land above the band index [reach] still has the Hush.
/// [reach] counts from the shore (0 shore, 1 meadow, 2 woods ...).
bool hushedByReach(int row, int col, int reach) {
  final band = bandAt(row, col);
  final index = switch (band) {
    Band.sunnyShore => 0,
    Band.meadow => 1,
    Band.whisperWoods => 2,
    Band.ribbonRiver => 3,
    Band.ruinHills => 4,
    Band.echoMountains => 5,
    Band.cloudCap => 6,
    Band.northPeak => 7,
    Band.deep => -1,
  };
  return index > reach;
}

/// The reach number for the furthest band a village has cleared fog in.
int reachOfBand(Band band) => switch (band) {
      Band.sunnyShore => 0,
      Band.meadow => 1,
      Band.whisperWoods => 2,
      Band.ribbonRiver => 3,
      Band.ruinHills => 4,
      Band.echoMountains => 5,
      Band.cloudCap => 6,
      Band.northPeak => 7,
      Band.deep => 0,
    };

/// The band name for a reach number ("the Woods").
String reachName(int reach) {
  const names = [
    'the Shore',
    'the Meadow',
    'the Woods',
    'the River',
    'the Hills',
    'the Mountains',
    'the Cloud Cap',
    'the Peak',
  ];
  return names[reach.clamp(0, names.length - 1)];
}

/// A [GlobeView] (see globe_view.dart) turns the planet with a short ease.
/// Which way a quarter turn of a harbor's board rolls the camera (spec-41).
const double kRollSign = 1;

/// The close-up camera's turn when looking at longitude [lon]: the nearest
/// harbor's angle (the board's rows run straight across), less that harbor's
/// own quarter turns, so its Peak is up and its turned words read straight.
/// Harbors 0, 1 and 7 have no quarter turns: the angle alone, as before.
double harborRollNear(double lon) {
  const step = 2 * math.pi / kHarborSlots;
  final n = (wrapLon(lon) / step).round();
  return wrapLon(n * step - harborTurn(n % kHarborSlots) * math.pi / 2 * kRollSign);
}

double wrapLon(double lon) {
  var l = lon % (2 * math.pi);
  if (l < 0) l += 2 * math.pi;
  return l;
}

/// Shortest signed way round from [from] to [to], in radians.
double lonDelta(double from, double to) {
  var d = (to - from) % (2 * math.pi);
  if (d > math.pi) d -= 2 * math.pi;
  if (d < -math.pi) d += 2 * math.pi;
  return d;
}

/// How far up the planet a village has climbed, worked out from its fog: the
/// furthest band with a cleared cell along the straight way from the harbor
/// to the Great Lantern.
int reachFromFog(FogMap fog, int slot) {
  final h = harborCell(slot);
  final hr = h ~/ kPlanetBoard, hc = h % kPlanetBoard;
  var reach = 0;
  const steps = 120;
  for (var i = 0; i <= steps; i++) {
    final r = (hr + (kLanternRow - hr) * i / steps).round();
    final c = (hc + (kLanternCol - hc) * i / steps).round();
    if (fog.isCleared(r * kPlanetBoard + c)) {
      final v = reachOfBand(bandAt(r, c));
      if (v > reach) reach = v;
    }
  }
  return reach;
}
