import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:flutter/material.dart';

import '../village/decorations.dart';
import '../explore/fog.dart';
import '../game/word_runs.dart' show WordRun, readingOf;
import '../village/block_homes.dart';
import '../village/magic_word.dart';
import '../ui/tokens.dart';
import 'close_up.dart';
import 'footbridge.dart';
import 'globe_art.dart';
import 'ground_look.dart';
import 'find_scene.dart';
import 'planet.dart';
import 'soft_mesh.dart';
import 'road_stones.dart';
import 'yards.dart';
import 'tiny_town.dart';
import 'town_layer.dart' show paintTowns;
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
typedef ShrineSpot = ({String pic, int cell});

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
    this.shrines = const [],
    this.decor = const [],
  });

  /// What its player put on the grass (decorations.dart).
  final List<Placed> decor;

  /// The shrines found: which picture, and the square each was found on.
  final List<ShrineSpot> shrines;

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

/// Where the camera looks to see the carnival at the South Pole. Not straight
/// down on the pole: from there the land was a bare thread along the planet's
/// edge, from here it is a real coast with its meadow and trees.
const kCarnivalLat = -0.7;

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
    // Down in the town, look up a little: the hills and the sky behind it.
    final u = closeUp ? (((z - 3) / 4).clamp(0.0, 1.0)).toDouble() : 0.0;
    final down = u * u * (3 - 2 * u);
    // Coming down, land fills the screen, not sky.
    tilt = closeUp ? 0.5 * smooth + 0.06 * down : 0.95 * smooth;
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

  /// The board spot (column, row) drawn at [p]; null for the sky.
  Offset? boardUnder(Offset p) {
    final ray = (_f + _r * ((p.dx - cx) / focal) + _u * ((cy - p.dy) / focal)).unit();
    final b = _eye.dot(ray), c = _eyeLen * _eyeLen - 1, d = b * b - c;
    if (d < 0) return null;
    final hit = _eye + ray * (-b - math.sqrt(d));
    final at = sphereToBoard(math.asin(hit.y.clamp(-1.0, 1.0).toDouble()), math.atan2(hit.x, hit.z));
    return Offset(at.col, at.row);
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
    final (:pts, :closed) = horizon();
    if (closed) return Path()..addPolygon(pts, true);
    if (pts.length < 2) return Path()..addRect(Offset.zero & size);
    // Only the part of the horizon in front of the camera: everything below it
    // is planet.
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

  /// The planet's edge on the screen: all the way round ([closed]), or the
  /// part of it in front of the camera, from left to right.
  ({List<Offset> pts, bool closed}) horizon() {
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
    if (!all) pts.sort((p, q) => p.dx.compareTo(q.dx));
    return (pts: pts, closed: all);
  }

  /// Where harbor [slot] sits on screen (null when it faces away).
  Offset? harborAt(int slot) {
    final r = project(0, slotAngle(slot));
    return r.front ? r.p : null;
  }

  /// Where the carnival floats: the South Pole, and how wide it looks from
  /// here. It belongs to the planet, so it grows and shrinks with it, starts
  /// small as it comes round the edge, and is whole seen from [kCarnivalLat].
  /// Null round the back.
  ({Offset at, double wide})? get southPole {
    final r = project(-math.pi / 2, 0);
    if (!r.front) return null;
    double turned(double down) => down * _eyeLen - 1;
    final grow = (turned(r.depth) / turned(math.sin(-kCarnivalLat))).clamp(0.0, 1.0).toDouble();
    final planet = focal / math.sqrt(_eyeLen * _eyeLen - 1);
    return grow <= 0.08 ? null : (at: r.p, wide: planet * 1.12 * grow);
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

/// Build's view: straight down on the board, every square [cell] wide, the
/// board turned by [turn] quarter turns as Build draws it. ([row], [col]) is
/// the screen square in the top left corner.
class FlatProjection extends GlobeProjection {
  FlatProjection({required super.size, required this.cell, this.row = 0, this.col = 0, this.turn = 0}) : super(centerLon: 0);

  final double row, col, cell;
  final int turn;

  /// Where the corner point ([r], [c]) of the board is drawn.
  Offset at(double r, double c) {
    for (var k = turn % 4; k > 0; k--) {
      (r, c) = (c, kPlanetBoard - r);
    }
    return Offset((c - col) * cell, (r - row) * cell);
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

int _mapFrame = 0;
final _spots = <int, _MapSpot>{};

/// What one drawing of the map is gathered in, kept from drawing to drawing so
/// sliding makes nothing anew.
class _MapBuffers {
  Float32List pos = Float32List(4096), tex = Float32List(4096);
  Int32List colors = Int32List(2048);
  Uint16List order = Uint16List(12288);

  void roomForCorner(int n) {
    if (n < colors.length) return;
    pos = Float32List(pos.length * 2)..setAll(0, pos);
    tex = Float32List(tex.length * 2)..setAll(0, tex);
    colors = Int32List(colors.length * 2)..setAll(0, colors);
  }

  void roomForPoints(int n) {
    if (n > order.length) order = Uint16List(order.length * 2)..setAll(0, order);
  }
}

final _mapBuffers = _MapBuffers();

/// Small pictures standing on the ground (grass, flowers), all drawn in one go
/// and gathered in the same two lists every time.
class _BitList {
  Float32List _at = Float32List(4096), _pics = Float32List(4096);
  int _n = 0;

  void clear() => _n = 0;

  /// Picture [kind] with its foot at ([x], [y]).
  void add(double x, double y, double scale, int kind) {
    final i = _n * 4;
    if (i + 4 > _at.length) {
      _at = Float32List(_at.length * 2)..setAll(0, _at);
      _pics = Float32List(_pics.length * 2)..setAll(0, _pics);
    }
    // (As RSTransform keeps them: scale, no turn, and the top left corner.)
    _at[i] = scale;
    _at[i + 1] = 0;
    _at[i + 2] = x - scale * bitCell / 2;
    _at[i + 3] = y - scale * bitCell * 0.9;
    _pics[i] = kind * bitCell;
    _pics[i + 1] = 0;
    _pics[i + 2] = (kind + 1) * bitCell;
    _pics[i + 3] = bitCell;
    _n++;
  }

  void paint(Canvas canvas) {
    if (_n == 0) return;
    canvas.drawRawAtlas(groundBits(), Float32List.sublistView(_at, 0, _n * 4), Float32List.sublistView(_pics, 0, _n * 4), null, null,
        null, Paint()..filterQuality = FilterQuality.medium);
  }
}

/// A corner of the grid the ground is drawn on: [la] and [lo] steps from 36
/// degrees south, round the planet.
class _MapSpot {
  _MapSpot(int la, int lo) {
    lat = la * step - 36 * _deg;
    lon = lo * step;
    final cl = math.cos(lat);
    x = cl * math.sin(lon);
    y = math.sin(lat);
    z = cl * math.cos(lon);
    final b = sphereToBoard(lat, lon);
    row = b.row;
    col = b.col;
  }

  /// Steps in one of the biggest tiles (18 degrees).
  static const int root = 256;
  static const double step = 18 * _deg / root;

  late final double lat, lon, x, y, z, row, col;

  /// What the ground is here, on land and where a harbor is an open bay.
  late final land = groundColors(groundAt(row, col, sea: false)), bay = groundColors(groundAt(row, col, sea: true));

  // As seen in drawing number [frame]: where it lands on the screen, how far
  // off it is, and whether it is on this side of the planet (over 1).
  int frame = 0, at = -1;
  double px = 0, py = 0, away = 0, facing = 0;
}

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

const _puffTints = [Color(0xFFFFFFFF), Color(0xFFF8FAFF), Color(0xFFFFFBF4), Color(0xFFF2F6FF)];

// Worked out again only when the villages change, not every frame.
List<GlobeVillage>? _nearFor;
Set<int> _near = const {};

Set<int> _cellsNearLetters(List<GlobeVillage> villages) {
  if (identical(_nearFor, villages)) return _near;
  _nearFor = villages;
  return _near = {
    for (final v in villages) ...TinyTown.of(v).keepClear,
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

/// How far from the planet's middle the top of a letter block is.
const double kBlockLift = 1 + kShoreCellRad * 0.34;

final _quays = Expando<double>();

/// Something not found yet, outlined on the ground close up.
class GroundMark {
  const GroundMark(this.cell, this.color, {this.seen = false, this.find});
  final int cell;
  final Color color;

  /// Whether the land around it is cleared (a stronger outline).
  final bool seen;

  /// What stands there instead of an outline, once the pictures are loaded
  /// (drawn with the towns, see TownLayer).
  final FindScene? find;
}

/// A picture standing on the planet, ready to draw.
class _Stand {
  const _Stand(this.z, this.sprite, this.at, this.width, this.lean, [this.tint = 0, this.fade = 1]);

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
    this.liveTowns = false,
    this.tagsAvoid,
  });

  /// Where the zoom buttons are: names slide aside, never under them.
  final Rect? tagsAvoid;

  Size _canvasSize = Size.zero;

  Offset _clearOf(Offset center, double w, double h) {
    var x = center.dx;
    final width = _canvasSize.width;
    if (width > w + 8) x = x.clamp(4 + w / 2, width - 4 - w / 2).toDouble();
    final off = tagsAvoid;
    if (off != null && Rect.fromCenter(center: Offset(x, center.dy), width: w, height: h).overlaps(off.inflate(4))) {
      x = off.left - 6 - w / 2;
    }
    return Offset(x, center.dy);
  }

  /// The towns' houses and people are a layer of their own over this one
  /// (TownLayer), so only their paths are drawn here.
  final bool liveTowns;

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
    _canvasSize = size;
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
    final eve = eveningAt(proj);
    final horizon = disc.top.clamp(0.0, size.height * 0.5).toDouble();
    if (eve > 0) {
      canvas.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (final c in const [Color(0xFF8E8FD6), Color(0xFFD9A9C9), Color(0xFFFFCB94)]) c.withOpacity(eve)],
          ).createShader(Rect.fromLTRB(0, 0, size.width, horizon + 30)),
      );
    }
    // Clouds in the sky, and a soft glow round the planet.
    final sky = <_Stand>[
      for (final (x, y, w) in const [(0.08, 0.17, 0.30), (0.86, 0.10, 0.34), (0.90, 0.93, 0.28), (0.14, 0.90, 0.24)])
        _Stand(0, GlobeSprite.cloud, Offset(size.width * x, size.height * y), size.width * w, 0),
    ];
    _drawStands(canvas, look, sky);
    final zoomedIn = proj.cellPixels >= 5;
    // (A few rings of colour, not a blur: a blur this wide took most of a frame
    // on the phone, every frame the planet turned.)
    if (!zoomedIn) _paintRim(canvas, proj, const [(-2, 0x00), (0, 0x66), (6, 0x4A), (14, 0x2B), (26, 0x10), (44, 0)], const Color(0xFFFFFFFF));
    canvas.save();
    if (zoomedIn) {
      // Near the ground nothing on the planet lands outside its edge, so it
      // needs no clip (a slow thing): only the sea is drawn to shape.
      final all = [box.topLeft, box.topRight, box.bottomLeft, box.bottomRight].every(outline.contains);
      final sea = Paint()..color = const Color(0xFF2383CF);
      all ? canvas.drawRect(box, sea) : canvas.drawPath(outline, sea);
      _paintMap(canvas, size, proj, look);
      if (!all) _paintHorizon(canvas, proj, Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFE3B8), eve)!);
    } else {
      // (Nothing here either: the ground's corners all lie on the ball.)
      canvas.drawPath(outline, Paint()..color = const Color(0xFF2383CF));
      _paintMap(canvas, size, proj, look);
    }
    _paintFootbridges(canvas, proj);
    if (zoomedIn) _paintGroundBits(canvas, size, proj);
    _paintTownGround(canvas, proj);
    // The light on a ball; close in there is no round edge left to shade.
    final round = (1 - (zoom - 1.5) / 1.5).clamp(0.0, 1.0).toDouble();
    if (round > 0) {
      canvas.drawPath(
        outline,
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
    }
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
    final nearLetters = _cellsNearLetters(villages);
    // Trees are huge next to a word from space; walking down to the streets
    // they come to a street's size.
    final shrink = closeUp ? 1 - 0.72 * ((zoom - 3) / 9).clamp(0.0, 1.0) : 1.0;
    for (final d in globeDecorFor(takenSlots)) {
      final p = _V(d.x, d.y, d.z);
      if (p.dot(proj._eye) < 0.97) continue;
      final px = pxAt(p) * d.cells * shrink;
      if (px <= 2) continue;
      // (Off the screen first: close in that is nearly all of them.)
      final st = _standAt(proj, size, p, d.sprite, px, tint: d.row * 7 + d.col * 3);
      if (st == null) continue;
      final peak = d.sprite == GlobeSprite.peakA || d.sprite == GlobeSprite.peakB || d.sprite == GlobeSprite.peakC;
      if (d.hush) {
        if (!isHushed(d.row, d.col, 0)) continue;
      } else if (!peak && hushThickness(bandAt(d.row, d.col)) > 0.9 && isHushed(d.row, d.col, 0)) {
        continue; // out of sight under solid Hush
      }
      if (nearLetters.contains(d.row * kPlanetBoard + d.col)) continue;
      stands.add(st);
    }
    stand(math.pi / 2, 0, GlobeSprite.lantern, math.min(proj.radius * 0.62, size.width * 0.55));
    stand(-21 * _deg, -20 * _deg, GlobeSprite.whale, proj.radius * 0.34);
    stand(-23 * _deg, 21 * _deg, GlobeSprite.octopus, proj.radius * 0.30);
    stand(-15 * _deg, 112 * _deg, GlobeSprite.whale, proj.radius * 0.28);
    stand(-18 * _deg, 205 * _deg, GlobeSprite.octopus, proj.radius * 0.26);
    // Sea friends on the way down to the carnival, coming in as you go.
    final south = (-centerLat / 0.3).clamp(0.0, 1.0).toDouble();
    if (south > 0) {
      // Swimmers keep above the carnival, boats sail past its sides.
      for (final (lat, lon, s, big) in const [
        (-27, 65, GlobeSprite.whale, 0.26),
        (-27, 160, GlobeSprite.octopus, 0.24),
        (-27, 255, GlobeSprite.whale, 0.26),
        (-27, 310, GlobeSprite.octopus, 0.24),
        (-44, 45, GlobeSprite.boatGold, 0.16),
        (-44, 135, GlobeSprite.boatCoral, 0.16),
        (-44, 225, GlobeSprite.boatGold, 0.16),
        (-44, 315, GlobeSprite.boatCoral, 0.16),
      ]) {
        stand(lat * _deg, lon * _deg, s, proj.radius * big, fade: south);
      }
    }

    final wide = math.min(proj.radius * 0.19, size.shortestSide * 0.17);
    for (final v in villages) {
      if (liveTowns) continue; // the town layer draws it, over its waves
      final lon = slotAngle(v.slot);
      // The port keeps its true size close in, and never grows huge on the way.
      final unit = math.max(wide * 0.62, zoomedIn ? proj.cellPixels * 3.4 : 0.0);
      final k = v.slot % 3;
      // Close in, the port faces the middle of the letters.
      final quay = v.letters.isNotEmpty ? _quays[v] ??= portAngle(v.slot, v.letters.keys) : lon;
      // Squares of [unit] on the ground here, in radians.
      final per = proj.pixelsAt(0, quay, 1);
      if (!per.isFinite || per <= 0) continue;
      final step = unit / per;
      stand(-3.0 * _deg + step * (zoomedIn ? 0.6 : -0.1), quay, GlobeSprite.port, unit * 1.1);
      stand(-3.0 * _deg - step * 0.75, quay + step * 0.95,
          [GlobeSprite.boatGold, GlobeSprite.boatCoral, GlobeSprite.boatGreen][k], unit * 0.95);
      stand(-2.0 * _deg, quay + step * 0.9,
          [GlobeSprite.flagGold, GlobeSprite.flagCoral, GlobeSprite.flagGreen][k], unit * 0.95);
      final tiny = TinyTown.of(v);
      for (var i = 0; i < math.min(tiny.boats, 3); i++) {
        stand(-(4.4 + (i % 2) * 1.4) * _deg, quay + step * (2.2 + i * 1.1),
            const [GlobeSprite.boatCoral, GlobeSprite.boatGreen, GlobeSprite.boatGold][(k + i) % 3], unit * 0.85);
      }
    }
    // Waiting shores (spec-22 C): a small dock and a blank flag on each harbor
    // nobody lives at yet, under a soft mist (spec-22 D) that drifts a little
    // as the planet turns and lifts when someone moves in.
    void mist(int slot, double fade) {
      final lon = slotAngle(slot);
      final unit = math.max(wide, zoomedIn ? proj.cellPixels * 3.4 : 0.0);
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
      final unit = math.max(wide, zoomedIn ? proj.cellPixels * 3.4 : 0.0);
      stand((zoomedIn ? -3.4 : -3.0) * _deg, lon, GlobeSprite.port, unit * 0.7);
      stand((zoomedIn ? -1.6 : 0.6) * _deg, lon + (zoomedIn ? -2.0 : -6) * _deg, GlobeSprite.flagBlank, unit * 0.85);
    }
    double depth(_Stand s) => s.sprite == GlobeSprite.lantern ? s.z - 0.12 : s.z;
    stands.sort((a, b) => depth(b).compareTo(depth(a)));
    final lamp = proj.project(math.pi / 2, 0);
    if (lamp.front) {
      final r = math.min(proj.radius * 0.55, 150.0);
      final c = lamp.p.translate(0, -math.min(proj.radius * 0.36, size.width * 0.32));
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xCCFFE08A), Color(0x44FFD36B), Color(0x00FFD36B)], stops: [0, 0.45, 1])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    _drawStands(canvas, look, stands, light: Color.lerp(const Color(0xFFFFFFFF), _eveLight, eve)!);
    if (eve > 0) {
      // Warm haze over what is far off, and the low sun behind it.
      final haze = Rect.fromLTRB(0, horizon - 40, size.width, horizon + size.height * 0.42);
      canvas.drawRect(
        haze,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (final a in const [0.0, 0.55, 0.2, 0.0]) const Color(0xFFFFD9A8).withOpacity(a * eve)],
            stops: const [0, 0.12, 0.45, 1],
          ).createShader(haze),
      );
      final sun = Offset(size.width * 0.04, horizon), far = size.width * 1.05;
      canvas.drawCircle(
        sun,
        far,
        Paint()
          ..shader = RadialGradient(colors: [for (final a in const [0.55, 0.16, 0.0]) const Color(0xFFFFE6A8).withOpacity(a * eve)], stops: const [0, 0.4, 1])
              .createShader(Rect.fromCircle(center: sun, radius: far)),
      );
    }
    if (!liveTowns) paintTowns(canvas, size, proj, look.life, villages, highlight: highlight, drop: drop);
    if (closeUp && zoomedIn) _paintMarks(canvas, proj);
    // In the town itself the name would only float over the beach.
    if (showTags && proj.cellPixels < 14) {
      for (final v in villages) {
        final at = proj.harborAt(v.slot);
        if (at == null) continue;
        // Seen low over the sea the shore is thin, so the name keeps closer.
        final below = at.translate(0, wide * (1.05 - 0.35 * south));
        _tag(canvas, v.name, below, v.color);
      }
    }
  }

  /// A soft light along the hill tops, smoothing their edge.
  void _paintHorizon(Canvas canvas, GlobeProjection proj, Color color) =>
      _paintRim(canvas, proj, const [(-2, 0), (0, 0x80), (18, 0)], color);

  /// Light in [color] along the planet's edge: how strong (0 to 255) it is so
  /// many pixels outside it, for each of [rings] from the inside out.
  void _paintRim(Canvas canvas, GlobeProjection proj, List<(double, int)> rings, Color color) {
    final (:pts, :closed) = proj.horizon();
    if (pts.length < 3) return;
    var mid = Offset.zero;
    for (final p in pts) {
      mid += p;
    }
    mid = mid / pts.length.toDouble();
    final n = pts.length, m = rings.length;
    final pos = Float32List(n * m * 2), colors = Int32List(n * m), order = <int>[];
    for (var i = 0; i < n; i++) {
      final d = pts[closed ? (i + 1) % n : math.min(i + 1, n - 1)] - pts[closed ? (i - 1 + n) % n : math.max(i - 1, 0)];
      var out = d.distance == 0 ? const Offset(0, -1) : Offset(d.dy, -d.dx) / d.distance;
      if (closed && out.dx * (pts[i].dx - mid.dx) + out.dy * (pts[i].dy - mid.dy) < 0) out = -out;
      for (final (j, (far, strong)) in rings.indexed) {
        pos[(i * m + j) * 2] = pts[i].dx + out.dx * far;
        pos[(i * m + j) * 2 + 1] = pts[i].dy + out.dy * far;
        colors[i * m + j] = color.withAlpha(strong).value;
      }
      if (i == n - 1 && !closed) break;
      final a = i * m, b = (i + 1) % n * m;
      for (var j = 0; j < m - 1; j++) {
        order.addAll([a + j, a + j + 1, b + j, a + j + 1, b + j, b + j + 1]);
      }
    }
    canvas.drawVertices(ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: colors, indices: Uint16List.fromList(order)),
        BlendMode.dst, Paint());
  }

  static const _cellRad = kShoreCellRad;

  // What the low sun does to colours painted for the day.
  static const _eveLight = Color(0xFFFFE9CC);

  /// How much it is evening: not at all from space, wholly in the streets.
  double eveningAt(GlobeProjection proj) =>
      closeUp ? ((proj.cellPixels - 7) / 9).clamp(0.0, 1.0).toDouble() : 0;

  static _V _point(double row, double col) {
    final s = boardToSphere(row, col);
    final cl = math.cos(s.lat);
    return _V(cl * math.sin(s.lon), math.sin(s.lat), cl * math.cos(s.lon));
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
      if (s == null || !empty(m.cell) || (m.find != null && art != null)) continue;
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
  }

  /// One soft clearing under a town's buildings, seen from space.
  void _paintClearing(Canvas canvas, GlobeProjection proj, TinyTown town, double k, double f) {
    Offset? on(Offset p) {
      final at = town.place(p, k), b = boardPoint(proj, at.dy, at.dx, 0);
      return b.front ? b.p : null;
    }

    final mid = on(town.farMiddle);
    if (mid == null) return;
    final spots = [
      for (final q in town.farSpots)
        if (on(q) case final p?) p,
    ];
    final r = proj.cellPixels * k * 7, blob = SoftMesh();
    // (Soft edges in one drawing: real blurs here cost Home a third of every
    // frame while a village was in view.)
    for (final (wide, color, soft) in const [
      (1.12, Color(0xFF86BE45), 0.13),
      (1.0, Color(0xFFBFDD78), 0.08),
      (0.72, Color(0xFFD3E796), 0.16),
    ]) {
      final half = r * wide / 2, edge = math.min(math.max(r * soft, 0.4), half);
      if (spots.isEmpty) blob.disc(mid, half, color, soft: edge);
      for (final p in spots) {
        blob.line([mid, p], [half, half], color, soft: edge);
      }
    }
    canvas.save();
    canvas.clipPath(_inland(proj), doAntiAlias: false);
    // While it fades, as one whole, so its pieces don't show through each other.
    if (f < 1) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, f));
    blob.paint(canvas);
    if (f < 1) canvas.restore();
    canvas.restore();
  }

  /// The land behind the beach, as the screen shows it: a clearing stops here
  /// (it used to spill over the sand and into the sea).
  Path _inland(GlobeProjection proj) {
    final shore = <Offset>[
      for (var d = -90; d <= 90; d += 3)
        if (proj.project(1 * _deg, proj.centerLon + d * _deg) case (:final p, front: true, depth: _)) p,
    ];
    if (shore.length < 2) return Path()..addRect(Offset.zero & proj.size);
    final north = Offset(-math.sin(proj.roll), -math.cos(proj.roll)) * (proj.size.longestSide * 4);
    return Path()..addPolygon([...shore, shore.last + north, shore.first + north], true);
  }

  /// The worn paths of every town, from door to door and down to the pier.
  void _paintTownGround(Canvas canvas, GlobeProjection proj) {
    for (final v in villages) {
      final town = TinyTown.of(v), k = town.spread(proj);
      // A quarter of a square where it is, and never too thin to see. A square
      // looks bigger near you and smaller toward the horizon, and the ground's
      // squares are bigger further up the planet; the houses go by both too, so
      // roads keep their size beside them wherever you look.
      double wideAt(Offset at) => math.max(proj.cellPixels * squareLookAt(proj, town.place(at, k)) * k * 0.25, 0.9);
      final f = town.far(proj);
      if (f > 0 && town.cells.isNotEmpty) _paintClearing(canvas, proj, town, k, f);
      if (f >= 1) continue;
      if (f > 0) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - f));
      final view = (Offset.zero & proj.size).inflate(proj.cellPixels * k * 6 + 40);
      // Every bit of road is as wide as the ground there, and made of what its
      // region is made of (a long one used to be one width all along).
      final pieces = <(List<Offset>, List<double>, Band)>[];
      for (final way in town.ways) {
        (List<Offset>, List<double>, Band)? piece;
        Offset? last;
        var lastWide = 0.0;
        for (final c in way) {
          final at = TinyTown.spot(c), spot = town.place(at, k), p = boardPoint(proj, spot.dy, spot.dx, 0);
          if (!p.front || !view.contains(p.p)) {
            piece = last = null;
            continue;
          }
          final wide = wideAt(at), here = bandAt(at.dy.floor(), at.dx.floor());
          if (piece == null || here != piece.$3) {
            piece = ([if (last != null) last], [if (last != null) lastWide], here);
            pieces.add(piece);
          }
          piece.$1.add(p.p);
          piece.$2.add(wide);
          last = p.p;
          lastWide = wide;
        }
      }
      final flat = SoftMesh();
      paintWorn(flat, proj, town, k, view);
      // One clean edge, then the road, just wider than its tiles.
      for (final (at, wide, band) in pieces) {
        flat.line(at, [for (final w in wide) w * 1.475], roadColors(band).edge);
      }
      for (final (at, wide, band) in pieces) {
        flat.line(at, [for (final w in wide) w * 1.3], roadColors(band).road);
      }
      final cell = proj.cellPixels * k * groundScale(town.middle);
      paintYards(flat, proj, town, k, cell, view);
      flat.paint(canvas);
      _paintStones(canvas, proj, v, town, k, view);
      if (f > 0) canvas.restore();
    }
  }

  /// The stones of a town's roads, each with the letter that made it once it is
  /// big enough to read. Never by a house or a building (Ryan, 2026-12-25: that
  /// was too much): a house has its yard, and a building a plain path to stand
  /// on (blank tiles sticking out beside it looked like a mistake).
  void _paintStones(Canvas canvas, GlobeProjection proj, GlobeVillage v, TinyTown town, double k, Rect view) {
    final stones = <Offset>[], from = <Offset>[], letters = <Offset>[], letterFrom = <Offset>[];
    void quad(List<Offset> to, List<Offset> tex, List<Offset> at, Rect r) {
      to.addAll([at[0], at[1], at[2], at[0], at[2], at[3]]);
      tex.addAll([r.topLeft, r.topRight, r.bottomRight, r.topLeft, r.bottomRight, r.bottomLeft]);
    }

    void lay(Offset mid, int c, {String? letter, double half = 0.5}) {
      // The right way up for whoever lives here.
      final x = town.right * half, y = town.front * half;
      final at = <Offset>[];
      for (final d in [-x - y, x - y, x + y, y - x]) {
        final spot = town.place(mid + d, k), p = boardPoint(proj, spot.dy, spot.dx, 0);
        if (!p.front) break;
        at.add(p.p);
      }
      if (at.length < 4 || !view.contains(at[0])) return;
      final band = bandAt(c ~/ kPlanetBoard, c % kPlanetBoard);
      quad(stones, from, at, stoneRect(band));
      if (letter != null) quad(letters, letterFrom, at, stoneRect(band, letter: letter));
    }

    for (final c in town.cells) {
      if (town.spelled.contains(c)) lay(TinyTown.spot(c), c, letter: v.letters[c]);
    }
    for (final t in town.things) {
      if (t.block == null) continue;
      // The path to the front door.
      for (final d in const [-0.05, 0.3]) {
        lay(t.door + town.front * d, t.block!.cell, half: 0.18);
      }
    }
    if (stones.isEmpty) return;
    final shader = ImageShader(roadSheet(), TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
        filterQuality: FilterQuality.medium);
    final size = proj.cellPixels * k * groundScale(town.middle);
    void draw(List<Offset> to, List<Offset> tex, double seen) {
      if (to.isEmpty || seen <= 0) return;
      canvas.drawVertices(
        ui.Vertices(ui.VertexMode.triangles, to, textureCoordinates: tex),
        BlendMode.srcOver,
        Paint()
          ..shader = shader
          ..color = Color.fromRGBO(0, 0, 0, seen),
      );
    }

    draw(stones, from, ((size - 6) / 6).clamp(0.0, 1.0).toDouble());
    draw(letters, letterFrom, ((size - 13) / 6).clamp(0.0, 1.0).toDouble());
  }

  // Which tuft or flower grows on a square (-1: none), and where on the ball.
  // None of it ever changes but for a bay turning to land, so it is kept.
  static final _bits = <int, (int, _V)>{};
  static Set<int> _bitsFor = const {};

  static final _tufts = <int, List<_V>>{};

  // Small tufts of grass on a square, from the back to the front.
  List<_V> _tuftsAt(int row, int col) {
    final band = bandAt(row, col);
    // (Not on the sand.)
    final sand = math.sqrt(math.pow(row - kLanternRow, 2) + math.pow(col - kLanternCol, 2)) > kShoreEdge - 10;
    if (band == Band.deep || sand || band == Band.ribbonRiver || band == Band.echoMountains || band == Band.cloudCap || isBay(row, col, takenSlots)) return const [];
    final r = math.Random(row * 7919 + col * 104729);
    return [for (var i = 0; i < 2; i++) _point(row + r.nextDouble(), col + r.nextDouble())];
  }

  (int, _V) _bitAt(int row, int col, int hash) {
    final band = bandAt(row, col);
    final bare = band == Band.deep || isBay(row, col, takenSlots);
    return (
      bare ? -1 : groundBitFor(band, (hash >> 7) % 100),
      _point(row + 0.2 + (hash % 7) / 10, col + 0.2 + (hash % 5) / 8),
    );
  }

  // Grass tufts and flowers round you once you are near the ground, all in one
  // draw.
  void _paintGroundBits(Canvas canvas, Size size, GlobeProjection proj) {
    final grow = ((proj.cellPixels - 11) / 6).clamp(0.0, 1.0).toDouble();
    if (grow <= 0) return;
    final trodden = [for (final v in villages) TinyTown.of(v).cells];
    if (_bits.length > 60000 || !setEquals(_bitsFor, takenSlots)) _bits.clear();
    _bitsFor = takenSlots;
    final here = sphereToBoard(proj.centerLat, proj.centerLon);
    final row0 = here.row.round(), col0 = here.col.round();
    final eye = proj._eye, f = proj._f, r = proj._r, u = proj._u, px = proj.focal * _cellRad;

    // One picture [kind] standing at [at], [width] squares wide; nothing when
    // it is out of sight or too small to see.
    void bit(_BitList to, _V at, int kind, double width, double least) {
      final x = at.x - eye.x, y = at.y - eye.y, z = at.z - eye.z;
      final away = x * f.x + y * f.y + z * f.z;
      if (away <= 0.01 || at.x * eye.x + at.y * eye.y + at.z * eye.z <= 1) return;
      final wide = px / away * width;
      if (wide < least) return;
      final sx = proj.cx + proj.focal * (x * r.x + y * r.y + z * r.z) / away;
      if (sx < -40 || sx > size.width + 40) return;
      final sy = proj.cy - proj.focal * (x * u.x + y * u.y + z * u.z) / away;
      if (sy < -40 || sy > size.height + 40) return;
      to.add(sx, sy, wide / bitCell, kind);
    }

    bool grown(int cell) {
      for (final t in trodden) {
        if (t.contains(cell)) return false;
      }
      return true;
    }

    // Right down in it, the grass is thick. (First, so it is under the flowers
    // and never grows over a face.)
    _bitList.clear();
    final thick = ((proj.cellPixels - 26) / 20).clamp(0.0, 1.0).toDouble();
    if (thick > 0) {
      if (_tufts.length > 20000) _tufts.clear();
      final across = (size.width / proj.cellPixels * 0.7).ceil() + 2, deep = (size.height / proj.cellPixels * 0.9).ceil() + 2;
      final wide = math.max(across, deep);
      for (var row = math.max(1, row0 - wide); row <= math.min(kPlanetBoard - 2, row0 + wide); row++) {
        for (var col = math.max(1, col0 - wide); col <= math.min(kPlanetBoard - 2, col0 + wide); col++) {
          final cell = row * kPlanetBoard + col;
          final tufts = _tufts[cell] ??= _tuftsAt(row, col);
          if (tufts.isEmpty || !grown(cell)) continue;
          for (var i = 0; i < tufts.length && i < tufts.length * thick; i++) {
            bit(_bitList, tufts[i], 0, 0.34 + 0.12 * (cell % 3), 0);
          }
        }
      }
    }
    final reach = (640 / proj.cellPixels).round().clamp(30, 90);
    for (var row = math.max(1, row0 - reach); row <= math.min(kPlanetBoard - 2, row0 + reach); row++) {
      for (var col = math.max(1, col0 - reach); col <= math.min(kPlanetBoard - 2, col0 + reach); col++) {
        final hash = (row * 73856093 ^ col * 19349663) & 0x7fffffff;
        if ((hash >> 7) % 100 >= 26) continue;
        final cell = row * kPlanetBoard + col;
        final (kind, at) = _bits[cell] ??= _bitAt(row, col, hash);
        if (kind < 0 || !grown(cell)) continue;
        bit(_bitList, at, kind, 0.8 * grow, 6);
      }
    }
    _bitList.paint(canvas);
  }

  static final _bitList = _BitList();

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
    final over = ((p.dot(proj._eye) - 1) / (0.13 * (proj._eyeLen - 1))).clamp(0.0, 1.0).toDouble();
    if (over <= 0.05) return null;
    width *= over;
    final v = p - proj._eye;
    final z = v.dot(proj._f);
    if (z <= 0.004) return null;
    final at = Offset(proj.cx + proj.focal * v.dot(proj._r) / z, proj.cy - proj.focal * v.dot(proj._u) / z);
    if (at.dx < -width || at.dy < -width || at.dx > size.width + width || at.dy > size.height + width) return null;
    // Pictures lean outward with the ground, but mostly stay upright.
    final lean = math.atan2(p.dot(proj._r), p.dot(proj._u) + 1.1);
    return _Stand(z, s, at, width, lean, tint, fade);
  }

  void _drawStands(Canvas canvas, GlobeArt look, List<_Stand> stands, {Color light = const Color(0xFFFFFFFF)}) {
    const c = GlobeSprite.cell;
    canvas.drawAtlas(
      look.sprites,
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
      [for (final s in stands) s.sprite.rect],
      [
        // Puffs get a touch of lilac and blue so a bank of Hush has depth.
        for (final s in stands)
          (s.sprite == GlobeSprite.puff || s.sprite == GlobeSprite.puffWide
                  ? _puffTints[s.tint % _puffTints.length]
                  : light)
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
    // So near, the ground is all but flat: bigger pieces while it moves.
    final split = detail != GlobeDetail.coarse ? 18.0 + 12 * ((proj.cellPixels - 8) / 6).clamp(0.0, 1.0) : proj.cellPixels >= 11 ? 44.0 : 26.0;
    final b = _mapBuffers;
    var corners = 0, points = 0;
    final kinds = _kindsFor(takenSlots);
    var misty = false;
    final eye = proj._eye, f = proj._f, r = proj._r, u = proj._u;
    final frame = ++_mapFrame;
    // Near the ground, real grass, sand, rock and water over the painted map.
    final eve = eveningAt(proj), blades = ((proj.cellPixels - 7) / 8).clamp(0.0, 1.0).toDouble();
    final ground = GroundMesh();
    if (_spots.length > 60000) _spots.clear();

    // The corner of the ground's grid at ([la], [lo]), seen from here. Where it
    // is on the ball never changes, so that is worked out once, ever.
    _MapSpot spot(int la, int lo) {
      final s = _spots[la * 8192 + lo] ??= _MapSpot(la, lo);
      if (s.frame != frame) {
        s.frame = frame;
        s.at = -1;
        final x = s.x - eye.x, y = s.y - eye.y, z = s.z - eye.z;
        s.away = x * f.x + y * f.y + z * f.z;
        s.facing = s.x * eye.x + s.y * eye.y + s.z * eye.z;
        if (s.away > 1e-6) {
          s.px = proj.cx + proj.focal * (x * r.x + y * r.y + z * r.z) / s.away;
          s.py = proj.cy - proj.focal * (x * u.x + y * u.y + z * u.z) / s.away;
        }
      }
      return s;
    }

    // Its place among this frame's corners.
    int corner(_MapSpot s) {
      if (s.at >= 0) return s.at;
      final n = s.at = corners++;
      b.roomForCorner(n);
      b.pos[n * 2] = s.px;
      b.pos[n * 2 + 1] = s.py;
      b.tex[n * 2] = (s.col + 0.5 - kMapFrom) * k;
      b.tex[n * 2 + 1] = (s.row + 0.5 - kMapFrom) * k;
      var color = 0x00E4EBFA;
      final row = s.row.round(), col = s.col.round();
      if (row >= 0 && col >= 0 && row < kPlanetBoard && col < kPlanetBoard) {
        final i = row * kPlanetBoard + col;
        if (kinds[i] == -2) kinds[i] = _kindAtCompute(takenSlots, row, col);
        if (kinds[i] >= 0 && isHushed(row, col, s.lon)) {
          final t = hushThickness(Band.values[kinds[i]]);
          color = ((0xE6 * t).round() << 24) | 0xE4EBFA;
          misty = misty || t > 0;
        }
      }
      b.colors[n] = color;
      if (blades > 0) {
        final i = row * kPlanetBoard + col;
        final onBoard = row >= 0 && col >= 0 && row < kPlanetBoard && col < kPlanetBoard;
        ground.corner(s.lon * kShoreEdge, -s.lat / _cellRad, onBoard && kinds[i] == -1 ? s.bay : s.land, blades);
      }
      return s.at;
    }

    void tile(int la, int lo, int n) {
      final c = spot(la + n ~/ 2, lo + n ~/ 2);
      final reach = n * _MapSpot.step;
      if (c.facing - 1 < -reach * 1.5 * proj._eyeLen) return;
      if (c.away < -reach) return; // wholly behind the camera
      final px = c.away <= 0.006 ? double.infinity : proj.focal * reach / c.away;
      final room = px * 1.5 + 8;
      if (c.away > 0.006 &&
          (c.px < -room || c.py < -room || c.px > size.width + room || c.py > size.height + room)) return;
      if (px > split && n > 2) {
        final h = n ~/ 2;
        tile(la, lo, h);
        tile(la, lo + h, h);
        tile(la + h, lo, h);
        tile(la + h, lo + h, h);
        return;
      }
      final p0 = spot(la, lo), p1 = spot(la, lo + n), p2 = spot(la + n, lo + n), p3 = spot(la + n, lo);
      // A corner just over the horizon still projects to a good point; one
      // behind the camera does not.
      if (p0.away < 0.006 || p1.away < 0.006 || p2.away < 0.006 || p3.away < 0.006) return;
      if (p0.facing <= 1 && p1.facing <= 1 && p2.facing <= 1 && p3.facing <= 1) return;
      final a = corner(p0), b1 = corner(p1), c2 = corner(p2), d = corner(p3);
      b.roomForPoints(points + 6);
      final order = b.order;
      order[points] = a;
      order[points + 1] = b1;
      order[points + 2] = c2;
      order[points + 3] = a;
      order[points + 4] = c2;
      order[points + 5] = d;
      points += 6;
      if (blades > 0) {
        ground
          ..triangle(a, b1, c2)
          ..triangle(a, c2, d);
      }
    }

    for (var la = 0; la < 7 * _MapSpot.root; la += _MapSpot.root) {
      for (var lo = 0; lo < 20 * _MapSpot.root; lo += _MapSpot.root) {
        tile(la, lo, _MapSpot.root);
      }
    }
    if (corners == 0) return;
    final positions = Float32List.sublistView(b.pos, 0, corners * 2), indices = Uint16List.sublistView(b.order, 0, points);
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, positions,
          textureCoordinates: Float32List.sublistView(b.tex, 0, corners * 2), indices: indices),
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(map, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
            filterQuality: FilterQuality.medium)
        ..colorFilter = eve > 0 ? ColorFilter.mode(Color.lerp(const Color(0xFFFFFFFF), _eveLight, eve)!, BlendMode.modulate) : null,
    );
    if (blades > 0) ground.paint(canvas, look, positions);
    if (misty) {
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, positions, colors: Int32List.sublistView(b.colors, 0, corners), indices: indices),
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

  void _tag(Canvas canvas, String text, Offset at, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'Atkinson',
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: WColors.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: 120);
    final center = _clearOf(at, tp.width + 16, tp.height + 6);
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
      oldDelegate.tagsAvoid != tagsAvoid ||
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
      oldDelegate.liveTowns != liveTowns ||
      oldDelegate.detail != detail;
}

/// The villager homes standing on [v]'s settled letters.
List<BlockHome> blockHomesOf(GlobeVillage v) => _blockHomes[v] ??= blockHomesOn({
      for (final c in v.letters.keys)
        if (!v.loose.contains(c)) c,
    });

final _blockHomes = Expando<List<BlockHome>>();

/// Where something standing at [at] (column, row) is on the screen: its foot,
/// how big a square is there, how far it leans out with the curve of the planet
/// and how far off it is. Null out of sight; just over the horizon it is small,
/// so things grow in instead of popping up.
({Offset at, double cell, double lean, double z})? standSpot(GlobeProjection proj, Size size, Offset at) {
  final p = GlobePainter._point(at.dy, at.dx);
  final over = ((p.dot(proj._eye) - 1) / (0.13 * (proj._eyeLen - 1))).clamp(0.0, 1.0).toDouble();
  if (over <= 0.05) return null;
  final v = p - proj._eye, z = v.dot(proj._f);
  if (z <= 0.004) return null;
  final spot = Offset(proj.cx + proj.focal * v.dot(proj._r) / z, proj.cy - proj.focal * v.dot(proj._u) / z);
  final cell = proj.focal * kShoreCellRad * groundScale(at) / z * over, room = cell * 16;
  if (spot.dx < -room || spot.dy < -room || spot.dx > size.width + room || spot.dy > size.height + room) return null;
  return (at: spot, cell: cell, lean: math.atan2(p.dot(proj._r), p.dot(proj._u) + 1.1), z: z);
}

/// How much bigger a square of ground is at [at] (column, row) than one at the
/// harbors: twice as big at the Lantern (see [latOfDistance]). What stands on it
/// grows with it; roads and houses used to stay shore-sized, so a town further
/// up looked thin and strewn about (Ryan, 2026-12-25).
double groundScale(Offset at) {
  final far = (at - const Offset(kLanternCol + 0.5, kLanternRow + 0.5)).distance / kHarborDistance;
  return 2 / (1 + far * far);
}

/// How big a square at [at] looks beside a harbor's where the camera looks (1): more
/// near you, less further off, and 0 over the edge of the planet. Unlike
/// [standSpot] it never gives up off the screen, so a road whose middle is out
/// of sight doesn't change width.
double squareLookAt(GlobeProjection proj, Offset at) {
  final p = GlobePainter._point(at.dy, at.dx);
  final over = ((p.dot(proj._eye) - 1) / (0.13 * (proj._eyeLen - 1))).clamp(0.0, 1.0).toDouble();
  final z = (p - proj._eye).dot(proj._f);
  return over * groundScale(at) * (proj._alt / math.max(z, proj._alt * 0.3));
}

/// A spot on the screen, [height] squares above the ground at ([row], [col]),
/// and how far off it is.
({Offset p, bool front, double z}) boardPoint(GlobeProjection proj, double row, double col, double height) {
  if (proj is FlatProjection) {
    final p = proj.at(row, col);
    return (p: p, front: true, z: -p.dy / proj.cell);
  }
  final p = GlobePainter._point(row, col) * (1 + kShoreCellRad * height);
  final r = proj._projectPoint(p);
  return (p: r.p, front: r.front, z: (p - proj._eye).dot(proj._f));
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
    {List<WordRun> kept = const [], int turn = 0, Set<int> loose = const {}}) {
  final out = <({String word, List<int> cells})>[];
  // A house comes first (Ryan, 2026-12-21).
  final houses = homeCellsOf(blockHomesOn({...letters.keys}..removeAll(loose)));
  bool builds(String word, List<int> cells, bool across) =>
      !cells.any(houses.contains) &&
      (kept.contains(WordRun(word, cells, across)) || buildingAt(word, cells) != null);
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
