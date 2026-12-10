import 'dart:math' as math;

/// Working name of the planet (spec-18, decision 11). Rename here only.
const String kPlanetName = 'Letterra';

/// Board size and the Great Lantern's cell (the planet's centre).
const int kPlanetBoard = 500;
const int kLanternRow = 250;
const int kLanternCol = 250;
const int kLanternCell = kLanternRow * kPlanetBoard + kLanternCol;

/// Distance from the Lantern to every harbor (spec-22 D: 120 before).
const int kHarborDistance = 213;

/// The Sunny Shore's outer edge: the last land before the Deep.
const int kShoreEdge = 220;

/// How much bigger the planet is than spec-18's (shore 124, harbors 120).
/// Zooms that show single squares are multiplied by it, so a letter up close
/// is as big on screen as before.
const double kPlanetGrow = kHarborDistance / 120;

/// The latitude (radians) of a square [d] squares from the Lantern. The board
/// is laid on the planet so that a square stays square everywhere (a
/// stereographic map from the North Peak): the harbors sit on the equator, and
/// a square near the Peak is at most twice as big as one at the shore. Before
/// 2026-12-10 latitude fell evenly with distance, which made squares 1.57
/// times taller than wide at the shore, so villages on the turned harbors
/// looked skewed.
double latOfDistance(double d) => math.pi / 2 - 2 * math.atan(d / kHarborDistance);

/// The distance from the Lantern (squares) of a latitude: [latOfDistance]
/// undone.
double distanceOfLat(double lat) => kHarborDistance * math.tan(math.pi / 4 - lat / 2);

/// The size (radians) of a square at the shore.
const double kShoreCellRad = 1 / kHarborDistance;

/// How much further in the close-up zooms go than they did before squares
/// were made square, so letters up close keep their size.
const double kZoomGrow = kPlanetGrow * math.pi / 2;

/// How many harbor spots sit around the Sunny Shore.
const int kHarborSlots = 8;

/// Every harbor: the planet draws them all as land (spec-22 C waiting shores).
const Set<int> kAllHarbors = {0, 1, 2, 3, 4, 5, 6, 7};

/// Order family members take harbor spots: neighbours first (spec-19), so they
/// meet sooner.
const List<int> kSlotOrder = [0, 1, 7, 2, 6, 3, 5, 4];

/// Half-width of an open bay, in degrees either side of its spot.
const double kBayHalfAngleDegrees = 16;

/// Half-width of the strip kept free inland of an empty harbor (Woods to
/// Mountains), in degrees either side of its spot. Narrower than the bay, so
/// a lone player keeps most of the planet and a newcomer always has a path
/// up from their own harbor.
const double kReserveHalfAngleDegrees = 9;

/// The bands of Letterra, from the Lantern outward (spec-18, X254).
enum Band {
  northPeak,
  cloudCap,
  echoMountains,
  ruinHills,
  ribbonRiver,
  whisperWoods,
  meadow,
  sunnyShore,
  deep;

  String get displayName => switch (this) {
        Band.northPeak => 'North Peak',
        Band.cloudCap => 'Cloud Cap',
        Band.echoMountains => 'Echo Mountains',
        Band.ruinHills => 'Ruin Hills',
        Band.ribbonRiver => 'Ribbon River',
        Band.whisperWoods => 'Whisper Woods',
        Band.meadow => 'Meadow',
        Band.sunnyShore => 'Sunny Shore',
        Band.deep => 'The Deep',
      };

  /// Outer edge of the band, as a distance from the Lantern (inclusive).
  int get outerEdge => switch (this) {
        Band.northPeak => 11,
        Band.cloudCap => 36,
        Band.echoMountains => 79,
        Band.ruinHills => 115,
        Band.ribbonRiver => 119,
        Band.whisperWoods => 166,
        Band.meadow => 206,
        Band.sunnyShore => kShoreEdge,
        Band.deep => 1 << 20,
      };
}

/// The band of the board cell ([row], [col]); off the board is the Deep.
/// Round (Euclidean) distance from the Lantern, worked out in integers.
Band bandAt(int row, int col) {
  if (row < 0 || col < 0 || row >= kPlanetBoard || col >= kPlanetBoard) {
    return Band.deep;
  }
  final dr = row - kLanternRow, dc = col - kLanternCol;
  final d2 = dr * dr + dc * dc;
  final flat = flatBeachLand(row, col);
  if (flat == false) return Band.deep;
  for (final b in Band.values) {
    if (b == Band.deep) break;
    final e = b.outerEdge;
    if (d2 <= e * e) return b;
  }
  return flat == true ? Band.sunnyShore : Band.deep;
}

/// Half the length of the level beach at a diagonal harbor, and how far either
/// side of the harbor the coast takes to curve back into the circle (squares).
const double kFlatBeachHalf = 10, kFlatBeachBlend = 42;

/// The coast is a circle, so at the diagonal harbors (1, 3, 5, 7) it runs at
/// 45 degrees to the letters' grid. There it eases into a short level stretch
/// instead: straight along a grid row through the harbor's own bit of coast,
/// curving smoothly back into the circle either side. Close up, with the
/// camera turned to the village, the beach then runs straight across the
/// screen like the letters. Near those harbors this says whether a square is
/// land (true) or sea (false); null elsewhere, where the circle decides.
bool? flatBeachLand(int row, int col) {
  final r = row - kLanternRow, c = col - kLanternCol;
  if (r == 0 || c == 0) return null;
  // Fold onto the harbor at row +, col + (slot 1): x along the columns, y down
  // the rows, both seaward.
  final x = c.abs().toDouble(), y = r.abs().toDouble();
  const e = kShoreEdge + 0.5;
  const hx = kHarborDistance * math.sqrt1_2;
  final off = (x - hx).abs();
  if (off >= kFlatBeachBlend || y < 100) return null;
  final circle = math.sqrt(e * e - x * x);
  final level = math.sqrt(e * e - hx * hx);
  final t = ((off - kFlatBeachHalf) / (kFlatBeachBlend - kFlatBeachHalf)).clamp(0.0, 1.0);
  final w = t * t * (3 - 2 * t);
  return y <= level + (circle - level) * w;
}

/// Whether ([row], [col]) is up in the clouds (the Cloud Cap and the North
/// Peak above it): closed to an online family until everyone is joined
/// (spec-19).
bool isUnderClouds(int row, int col) {
  final band = bandAt(row, col);
  return band == Band.cloudCap || band == Band.northPeak;
}

/// Angle of harbor [slot] in radians. Slot 0 points down (south) in the
/// top-down view: its direction is (row +cos, col +sin).
double slotAngle(int slot) => (slot % kHarborSlots) * math.pi / 4;

/// The board cell index of harbor [slot]: the Lantern plus [kHarborDistance] cells toward
/// the slot's angle.
int harborCell(int slot) {
  final a = slotAngle(slot);
  final r = (kLanternRow + kHarborDistance * math.cos(a)).round();
  final c = (kLanternCol + kHarborDistance * math.sin(a)).round();
  return r * kPlanetBoard + c;
}

/// Whose land ([row], [col]) is, when it is not yours: the harbor among
/// [others] it is nearest to, if that is nearer than [mySlot]'s. Each person
/// builds only on their own side, so two neighbours' villages meet on the line
/// halfway between them (where a road can join them). The clouds and the Peak
/// belong to everyone. Null when the square is yours (or everyone's).
int? landOwner(int row, int col, int mySlot, Iterable<int> others) {
  final band = bandAt(row, col);
  if (band == Band.cloudCap || band == Band.northPeak) return null;
  int dist2(int slot) {
    final h = harborCell(slot);
    final dr = row - h ~/ kPlanetBoard, dc = col - h % kPlanetBoard;
    return dr * dr + dc * dc;
  }

  var best = dist2(mySlot);
  int? owner;
  for (final s in others) {
    if (s == mySlot) continue;
    final d = dist2(s);
    if (d < best) {
      best = d;
      owner = s;
    }
  }
  return owner;
}

/// Whether ([row], [col]) is someone else's land (see [landOwner]).
bool onOthersLand(int row, int col, int mySlot, Iterable<int> others) => landOwner(row, col, mySlot, others) != null;

/// Which harbor spots the first [members] people hold (0..8).
Set<int> takenSlotsFor(int members) =>
    kSlotOrder.take(members.clamp(0, kHarborSlots)).toSet();

/// The slot the person who joined [index]th (0-based) gets, or null when the
/// family is full.
int? slotForJoinIndex(int index) =>
    index < 0 || index >= kHarborSlots ? null : kSlotOrder[index];

bool _inWedge(int row, int col, int slot, [double halfDegrees = kBayHalfAngleDegrees]) {
  final dr = row - kLanternRow, dc = col - kLanternCol;
  if (dr == 0 && dc == 0) return false;
  var diff = math.atan2(dc.toDouble(), dr.toDouble()) - slotAngle(slot);
  while (diff > math.pi) {
    diff -= 2 * math.pi;
  }
  while (diff < -math.pi) {
    diff += 2 * math.pi;
  }
  return diff.abs() <= halfDegrees * math.pi / 180;
}

bool _shoreOrMeadow(Band b) => b == Band.sunnyShore || b == Band.meadow;

/// Whether ([row], [col]) lies in the Shore/Meadow wedge of *any* of the 8
/// harbor spots (taken or not). Specials are never placed there.
bool inAnyWedge(int row, int col) {
  if (!_shoreOrMeadow(bandAt(row, col))) return false;
  for (var s = 0; s < kHarborSlots; s++) {
    if (_inWedge(row, col, s)) return true;
  }
  return false;
}

bool _inland(Band b) =>
    b == Band.whisperWoods || b == Band.ribbonRiver || b == Band.ruinHills || b == Band.echoMountains;

/// Whether ([row], [col]) is kept free for someone who has not joined yet: the
/// strip inland of an empty harbor, through the Woods, River, Hills and
/// Mountains. No new tile may go there until someone takes that harbor (a
/// letter already standing stays). The Lantern's own end of the planet is
/// shared, so it is never reserved.
bool isReserved(int row, int col, Set<int> takenSlots) {
  if (!_inland(bandAt(row, col))) return false;
  for (var s = 0; s < kHarborSlots; s++) {
    if (takenSlots.contains(s)) continue;
    if (_inWedge(row, col, s, kReserveHalfAngleDegrees)) return true;
  }
  return false;
}

/// Whether ([row], [col]) is an open bay: the Shore/Meadow wedge of a spot
/// that nobody holds. Tiles can't go there.
bool isBay(int row, int col, Set<int> takenSlots) {
  if (!_shoreOrMeadow(bandAt(row, col))) return false;
  for (var s = 0; s < kHarborSlots; s++) {
    if (takenSlots.contains(s)) continue;
    if (_inWedge(row, col, s)) return true;
  }
  return false;
}
