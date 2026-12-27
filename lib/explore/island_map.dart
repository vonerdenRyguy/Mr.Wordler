import 'dart:math' as math;

import '../letterra/planet.dart';

// ── Enumerations ─────────────────────────────────────────────────────────────

/// Each ring on the island, ordered outward from the village centre.
enum Ring {
  meadow,
  forest,
  river,
  hills,
  mountains,
  coast;

  /// Human-readable name shown on signs.
  String get displayName => switch (this) {
        Ring.meadow => 'Meadow',
        Ring.forest => 'Forest',
        Ring.river => 'River',
        Ring.hills => 'Hills',
        Ring.mountains => 'Mountains',
        Ring.coast => 'Sea',
      };
}

/// A special tile on the island.
enum SpecialKind {
  chest,
  goldenSquare,
  boulder,
  shrine,
  landmark,

  /// A villager waiting to be brought home (spec-16). Their id is `v0`..`v11` (`v19` on Letterra).
  villager,

  /// spec-36: a riddle stone (`t0`..`t13`); spell its answer over it.
  lore,
}

/// Which shrine a [SpecialKind.shrine] tile represents.
enum ShrineKind {
  /// Forest shrine — three things glow in planet mode instead of one (spec-22).
  sight,

  /// Hills shrine — one more free Swap, back every hour.
  wind,

  /// Hills shrine — a new song in the village.
  songs,

  /// Mountains shrine — an extra letter waits in the letter bag (the rack
  /// itself stays at 10).
  plenty;

  String get displayName => switch (this) {
        ShrineKind.sight => 'Shrine of Sight',
        ShrineKind.wind => 'Shrine of Wind',
        ShrineKind.songs => 'Shrine of Songs',
        ShrineKind.plenty => 'Shrine of Plenty',
      };

  /// What it does, told when it is found.
  String get gift => switch (this) {
        ShrineKind.sight => 'From now on, three places glow on your planet instead of one.',
        ShrineKind.wind => 'From now on, you can hold one more free Swap. It comes back an hour after you use it.',
        ShrineKind.songs => 'Listen! Your village has a new song.',
        ShrineKind.plenty => 'From now on, an extra letter waits in your bag when you visit.',
      };
}

/// Which landmark a [SpecialKind.landmark] tile represents.
enum LandmarkKind {
  /// Forest landmark.
  giantOak,

  /// River landmark.
  waterfall,

  /// Hills landmark.
  windmill,

  /// Mountains landmark.
  castle;

  String get displayName => switch (this) {
        LandmarkKind.giantOak => 'Giant Oak',
        LandmarkKind.waterfall => 'Waterfall',
        LandmarkKind.windmill => 'Windmill',
        LandmarkKind.castle => 'Castle',
      };
}

// ── SpecialTile ──────────────────────────────────────────────────────────────

/// A single special tile placed on the island map.
class SpecialTile {
  /// Unique identifier (stable across saves for the same seed).
  final String id;
  final SpecialKind kind;

  /// Board cell index (row * boardWidth + col).
  final int cell;

  /// Letter printed on the boulder — non-null only for [SpecialKind.boulder].
  final String? boulderLetter;

  /// Which shrine — non-null only for [SpecialKind.shrine].
  final ShrineKind? shrine;

  /// Which landmark — non-null only for [SpecialKind.landmark].
  final LandmarkKind? landmark;

  const SpecialTile({
    required this.id,
    required this.kind,
    required this.cell,
    this.boulderLetter,
    this.shrine,
    this.landmark,
  });

  @override
  String toString() => 'SpecialTile($id, $kind, cell=$cell)';
}

// ── Ring boundary constants ───────────────────────────────────────────────────

/// Chebyshev distances from the nearest home (inclusive upper bounds).
/// River spans _forestMax+1 .. _riverMax (inclusive), giving a 3-wide moat.
const _meadowMax = 12;
const _forestMax = 28;
const _riverMax = 31; // river = 29..31
const _hillsMax = 50;
const _mountainsMax = 75;

/// Letters available for boulder tiles — common enough to combine into words,
/// rare enough to be an interesting obstacle.
const _boulderLetters = [
  'B', 'C', 'D', 'F', 'G', 'H', 'L', 'M', 'N', 'P', 'R', 'S', 'T', //
];

/// Which layout an [IslandMap] uses.
enum MapLayout {
  /// The pre-spec-18 square rings round the home cell. Kept for migration.
  legacy,

  /// Letterra (spec-18): round bands round the Lantern, harbor on the shore.
  letterra,
}

// ── IslandMap ─────────────────────────────────────────────────────────────────

/// The island's fixed layout: rings and special tiles.
///
/// Pure and seeded — the same [seed] and [homes] always produce the same map,
/// regardless of when or where it is constructed. Ready for spec-17's
/// multi-village island: [homes] accepts more than one home cell.
class IslandMap {
  final int seed;

  /// Board cell indices (row * boardWidth + col) of each village home spot.
  final List<int> homes;

  final int boardWidth;
  final int boardHeight;

  /// Every special tile on the island, in placement order.
  late final List<SpecialTile> specials;

  /// Fast lookup: board cell index → special tile.
  late final Map<int, SpecialTile> _byCell;

  /// Count of non-coast cells (Meadow through Mountains) for explored-fraction.
  late final int reachableCellCount;

  /// Which layout this map uses.
  final MapLayout layout;

  /// Letterra only: the harbor spot this map's village sits on.
  final int slot;

  /// Letterra only: harbor spots somebody holds; the rest are open bays.
  final Set<int> takenSlots;

  /// spec-19: harbors family members hold. Their bays are land too, but they
  /// never move a special, so your own map stays the same.
  final Set<int> familySlots;

  IslandMap({
    required this.seed,
    required this.homes,
    this.boardWidth = 500,
    this.boardHeight = 500,
    this.layout = MapLayout.legacy,
    this.slot = 0,
    this.takenSlots = const {0},
    this.familySlots = const {},
  }) {
    specials = _generateSpecials();
    _byCell = {for (final s in specials) s.cell: s};
    reachableCellCount = _countReachable();
  }

  /// The Letterra map for the person on harbor [slot] (spec-18). Only the
  /// villagers, the Meadow path and the shrines depend on the slot;
  /// everything else is the same for everyone with the same [seed].
  factory IslandMap.letterra({
    required int seed,
    int slot = 0,
    Set<int>? takenSlots,
    Set<int> familySlots = const {},
  }) {
    final taken = takenSlots ?? {slot};
    final key = '$seed $slot ${taken.toList()..sort()} ${familySlots.toList()..sort()}';
    // Home, the village, Me and the villagers all ask for the same map; making
    // it takes a phone long enough to see, and it never changes. The last few
    // are kept.
    final made = _made.remove(key) ??
        IslandMap(
          seed: seed,
          homes: [harborCell(slot)],
          boardWidth: kPlanetBoard,
          boardHeight: kPlanetBoard,
          layout: MapLayout.letterra,
          slot: slot,
          takenSlots: {...taken},
          familySlots: {...familySlots},
        );
    _made[key] = made;
    if (_made.length > 8) _made.remove(_made.keys.first);
    return made;
  }

  static final _made = <String, IslandMap>{};

  bool get isLetterra => layout == MapLayout.letterra;

  /// The Ring a Letterra [Band] plays by (Shore counts as Meadow; the Cloud
  /// Cap, the Peak and the Deep can't clear fog yet).
  static Ring ringForBand(Band b) => switch (b) {
        Band.sunnyShore || Band.meadow => Ring.meadow,
        Band.whisperWoods => Ring.forest,
        Band.ribbonRiver => Ring.river,
        Band.ruinHills => Ring.hills,
        Band.echoMountains => Ring.mountains,
        Band.cloudCap || Band.northPeak || Band.deep => Ring.coast,
      };

  /// Letterra: every cell a special may use, per ring (row-major order, so
  /// picks are deterministic). Never in any harbor's wedge.
  late final Map<Ring, List<int>> _letterraCells = _scanLetterra();

  Map<Ring, List<int>> _scanLetterra() {
    final out = {for (final r in Ring.values) r: <int>[]};
    const lo = kLanternRow - kShoreEdge, hi = kLanternRow + kShoreEdge;
    for (var r = lo; r <= hi; r++) {
      for (var c = lo; c <= hi; c++) {
        final ring = ringForBand(bandAt(r, c));
        if (ring == Ring.coast) continue;
        if (inAnyWedge(r, c)) continue;
        out[ring]!.add(r * boardWidth + c);
      }
    }
    return out;
  }

  int _countReachable() {
    if (isLetterra) {
      var count = 0;
      const lo = kLanternRow - kShoreEdge, hi = kLanternRow + kShoreEdge;
      for (var r = lo; r <= hi; r++) {
        for (var c = lo; c <= hi; c++) {
          if (ringForBand(bandAt(r, c)) == Ring.coast) continue;
          if (isBay(r, c, takenSlots)) continue;
          count++;
        }
      }
      return count;
    }
    // Count all cells that belong to a non-coast ring.
    if (homes.isEmpty) return 0;
    final homeR = homes.first ~/ boardWidth;
    final homeC = homes.first % boardWidth;
    const maxDist = _mountainsMax;
    var count = 0;
    final r0 = math.max(0, homeR - maxDist);
    final r1 = math.min(boardHeight - 1, homeR + maxDist);
    final c0 = math.max(0, homeC - maxDist);
    final c1 = math.min(boardWidth - 1, homeC + maxDist);
    for (var r = r0; r <= r1; r++) {
      for (var c = c0; c <= c1; c++) {
        if (ringAt(r, c) != Ring.coast) count++;
      }
    }
    return count;
  }

  // ── Ring queries ─────────────────────────────────────────────────────────

  /// Minimum Chebyshev distance from any home to ([row], [col]).
  int _distFromHome(int row, int col) {
    if (homes.isEmpty) return 999;
    var min = 999;
    for (final h in homes) {
      final hr = h ~/ boardWidth;
      final hc = h % boardWidth;
      final d = math.max((row - hr).abs(), (col - hc).abs());
      if (d < min) min = d;
    }
    return min;
  }

  /// The [Ring] that ([row], [col]) belongs to.
  Ring ringAt(int row, int col) {
    if (row < 0 || row >= boardHeight || col < 0 || col >= boardWidth) {
      return Ring.coast;
    }
    if (isLetterra) return ringForBand(bandAt(row, col));
    final d = _distFromHome(row, col);
    if (d <= _meadowMax) return Ring.meadow;
    if (d <= _forestMax) return Ring.forest;
    if (d <= _riverMax) return Ring.river;
    if (d <= _hillsMax) return Ring.hills;
    if (d <= _mountainsMax) return Ring.mountains;
    return Ring.coast;
  }

  /// The [Ring] that cell [index] belongs to.
  Ring ringAtIndex(int index) =>
      ringAt(index ~/ boardWidth, index % boardWidth);

  /// The ring a word plays by when it clears fog on [index]: like
  /// [ringAtIndex], except that the Cloud Cap and the North Peak ask for the
  /// Mountains' length (spec-19). Specials never use this.
  Ring climbRingAt(int index) {
    if (isLetterra && isUnderClouds(index ~/ boardWidth, index % boardWidth)) return Ring.mountains;
    return ringAtIndex(index);
  }

  /// The Letterra band of cell [index] (legacy maps have none: the Deep
  /// stands in for off-island cells).
  Band bandAtIndex(int index) => bandAt(index ~/ boardWidth, index % boardWidth);

  /// Letterra: whether cell [index] is open sea (the Deep, or an open bay of
  /// an empty harbor spot). No new tile may go there; a letter already there
  /// is a pier.
  bool isSeaIndex(int index) {
    if (!isLetterra) return false;
    final r = index ~/ boardWidth, c = index % boardWidth;
    if (bandAt(r, c) == Band.deep) return true;
    return isBay(r, c, takenSlots) && (familySlots.isEmpty || isBay(r, c, familySlots));
  }

  /// Letterra: whether cell [index] is kept free for a person who has not
  /// joined yet (the strip inland of an empty harbor). New tiles are refused
  /// there; see [isReserved].
  bool isReservedIndex(int index) {
    if (!isLetterra) return false;
    final r = index ~/ boardWidth, c = index % boardWidth;
    return isReserved(r, c, takenSlots) && (familySlots.isEmpty || isReserved(r, c, familySlots));
  }

  /// Whether ([row], [col]) is a water (river-ring) cell.
  bool isWater(int row, int col) => ringAt(row, col) == Ring.river;

  /// Whether cell [index] is a water cell.
  bool isWaterIndex(int index) =>
      ringAt(index ~/ boardWidth, index % boardWidth) == Ring.river;

  /// The special tile at board cell [index], or null if none.
  SpecialTile? specialAt(int index) => _byCell[index];

  // ── Specials generation ──────────────────────────────────────────────────

  List<SpecialTile> _generateSpecials() {
    final rng = math.Random(seed);
    final used = <int>{};
    final result = <SpecialTile>[];
    var counter = 0;

    // ---- helpers ----

    String nextId() => 's${counter++}';

    void placeShrine(Ring ring, ShrineKind kind) {
      final cells = _pickCells(rng, ring, 1, used, waterOk: false);
      for (final c in cells) {
        result.add(SpecialTile(
            id: nextId(), kind: SpecialKind.shrine, cell: c, shrine: kind));
        used.add(c);
      }
    }

    void placeLandmark(Ring ring, LandmarkKind kind) {
      // Waterfall sits in the river itself; all other landmarks avoid water.
      final cells = _pickCells(rng, ring, 1, used, waterOk: ring == Ring.river);
      for (final c in cells) {
        result.add(SpecialTile(
            id: nextId(),
            kind: SpecialKind.landmark,
            cell: c,
            landmark: kind));
        used.add(c);
      }
    }

    void placeChests(Ring ring, int count) {
      final cells = _pickCells(rng, ring, count, used, waterOk: false);
      for (final c in cells) {
        result.add(SpecialTile(id: nextId(), kind: SpecialKind.chest, cell: c));
        used.add(c);
      }
    }

    void placeGolden(Ring ring, int count) {
      final cells = _pickCells(rng, ring, count, used, waterOk: false);
      for (final c in cells) {
        result.add(SpecialTile(
            id: nextId(), kind: SpecialKind.goldenSquare, cell: c));
        used.add(c);
      }
    }

    void placeBoulders(Ring ring, int count) {
      final cells = _pickCells(rng, ring, count, used, waterOk: false);
      for (final c in cells) {
        final letter = _boulderLetters[rng.nextInt(_boulderLetters.length)];
        result.add(SpecialTile(
            id: nextId(),
            kind: SpecialKind.boulder,
            cell: c,
            boulderLetter: letter));
        used.add(c);
      }
    }

    // ---- placement order (matches spec-15 decision 7) ----

    // Meadow — one chest as a first taste.
    placeChests(Ring.meadow, 1);

    // Forest — shrine of Sight, Giant Oak landmark, 4 chests, 6 golden, 3 boulders.
    placeShrine(Ring.forest, ShrineKind.sight);
    placeLandmark(Ring.forest, LandmarkKind.giantOak);
    placeChests(Ring.forest, 4);
    placeGolden(Ring.forest, 6);
    placeBoulders(Ring.forest, 3);

    // River — Waterfall landmark (sits in the water).
    placeLandmark(Ring.river, LandmarkKind.waterfall);

    // Hills — shrine of Wind (far bank, just past the river),
    // shrine of Songs, Windmill, 6 chests (4 normal + 2 "far bank"), 6 golden, 3 boulders.
    placeShrine(Ring.hills, ShrineKind.wind);
    placeShrine(Ring.hills, ShrineKind.songs);
    placeLandmark(Ring.hills, LandmarkKind.windmill);
    placeChests(Ring.hills, 6);
    placeGolden(Ring.hills, 6);
    placeBoulders(Ring.hills, 3);

    // Mountains — shrine of Plenty, Castle, 4 chests, 6 golden, 3 boulders.
    placeShrine(Ring.mountains, ShrineKind.plenty);
    placeLandmark(Ring.mountains, LandmarkKind.castle);
    placeChests(Ring.mountains, 4);
    placeGolden(Ring.mountains, 6);
    placeBoulders(Ring.mountains, 3);

    _placeVillagers(result, used);

    // spec-22 D: Letterra grew about 3 times in squares, so about 3 times the
    // chests and golden squares. Added after everything older, so each old id
    // keeps its kind (found ones stay found).
    if (isLetterra) {
      placeChests(Ring.meadow, 2);
      placeGolden(Ring.meadow, 3);
      placeChests(Ring.forest, 8);
      placeGolden(Ring.forest, 12);
      placeChests(Ring.hills, 12);
      placeGolden(Ring.hills, 12);
      placeChests(Ring.mountains, 8);
      placeGolden(Ring.mountains, 12);
      _placeMoreVillagers(result, used);
      _placeMeadowPath(result, used);
      _placeLoreTablets(result, used);
      _bringShrinesNear(result, used);
      _bringVillagersNear(result, used);
    }

    return result;
  }

  /// How many villagers wait on the island (spec-16); Letterra has
  /// [letterraVillagerCount] since spec-22 D.
  static const villagerCount = 12;
  static const letterraVillagerCount = 20;

  /// spec-22 D: the Meadow in front of your own harbor is 40 squares deep
  /// now, and no shared special may stand in a harbor's wedge (it could be an
  /// open bay for someone else). So your own map adds four of its own there,
  /// one every 8-9 squares on the way to the Woods: chest, golden square,
  /// chest, golden square (ids `m0`..`m3`, the same on every harbor).
  void _placeMeadowPath(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x22E ^ slot);
    final a = slotAngle(slot);
    final home = homes.first;
    const at = [197.0, 189.0, 180.0, 171.0];
    for (var k = 0; k < at.length; k++) {
      final options = <int>[];
      for (var along = at[k] - 2; along <= at[k] + 2; along++) {
        for (var side = -10.0; side <= 10; side++) {
          final r = (kLanternRow + along * math.cos(a) - side * math.sin(a)).round();
          final c = (kLanternCol + along * math.sin(a) + side * math.cos(a)).round();
          final cell = r * boardWidth + c;
          if (used.contains(cell) || options.contains(cell)) continue;
          if (ringAt(r, c) != Ring.meadow || isBay(r, c, takenSlots)) continue;
          if (math.max((r - home ~/ boardWidth).abs(), (c - home % boardWidth).abs()) < 5) continue;
          options.add(cell);
        }
      }
      if (options.isEmpty) continue;
      final cell = options[rng.nextInt(options.length)];
      used.add(cell);
      result.add(SpecialTile(id: 'm$k', kind: k.isEven ? SpecialKind.chest : SpecialKind.goldenSquare, cell: cell));
    }
  }

  /// How far from the Lantern each shrine stands on your own climb.
  static const _shrineAt = {
    ShrineKind.sight: 143.0,
    ShrineKind.wind: 110.0,
    ShrineKind.songs: 90.0,
    ShrineKind.plenty: 58.0,
  };

  /// A shrine's gift is for everyone, but most of the shared spots lie on land
  /// that is someone else's or kept for a friend, where no letter may go. On
  /// your own map such a shrine stands on your own climb instead, in the same
  /// region and with the same id. Last of all, so nothing else moves.
  void _bringShrinesNear(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x541 ^ slot);
    final everyone = {for (var s = 0; s < kHarborSlots; s++) s};
    final a = slotAngle(slot);
    bool mine(int r, int c) => !isReserved(r, c, {slot}) && landOwner(r, c, slot, everyone) == null;
    for (var i = 0; i < result.length; i++) {
      final tile = result[i];
      final kind = tile.shrine;
      if (kind == null || mine(tile.cell ~/ boardWidth, tile.cell % boardWidth)) continue;
      final ring = ringAtIndex(tile.cell);
      final options = <int>{};
      for (var along = _shrineAt[kind]! - 4; along <= _shrineAt[kind]! + 4; along++) {
        for (var side = -10.0; side <= 10; side++) {
          final r = (kLanternRow + along * math.cos(a) - side * math.sin(a)).round();
          final c = (kLanternCol + along * math.sin(a) + side * math.cos(a)).round();
          if (ringAt(r, c) != ring || !mine(r, c) || used.contains(r * boardWidth + c)) continue;
          options.add(r * boardWidth + c);
        }
      }
      if (options.isEmpty) continue;
      final cell = options.elementAt(rng.nextInt(options.length));
      used.add(cell);
      result[i] = SpecialTile(id: tile.id, kind: tile.kind, cell: cell, shrine: kind);
    }
  }

  /// Where each villager is stuck on your own climb: how far from the Lantern
  /// (your harbor is at $kHarborDistance), lowest first in each region. The
  /// first four Woods villagers and those above them keep the region they had.
  static const _villagerAt = {
    'v15': 210.0, // the Shore
    'v12': 193.0, 'v13': 183.0, 'v14': 172.0, // the Meadow
    'v1': 161.0, 'v2': 152.0, 'v3': 142.0, 'v4': 133.0, 'v16': 125.0, // the Woods
    'v5': 113.0, 'v6': 106.0, 'v7': 99.0, 'v8': 92.0, 'v17': 84.0, // the Hills
    'v9': 75.0, 'v10': 69.0, 'v11': 62.0, 'v18': 53.0, 'v19': 45.0, // the Mountains
  };

  /// How far a villager keeps from every shrine, so no word finds both.
  static const villagerShrineGap = 8;

  /// Ryan, 2026-12-26: the shared spots mostly lay on land you can't build on
  /// (one harbor could only ever find one villager), and one stood right next
  /// to a shrine. So each of the others waits on your own climb, first on one
  /// side of the way up and then the other. Last of all: nothing else moves,
  /// and whoever has moved in already keeps the home square in their save.
  void _bringVillagersNear(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x26C ^ slot);
    final everyone = {for (var s = 0; s < kHarborSlots; s++) s};
    final a = slotAngle(slot), home = homes.first;
    int apart(int a, int b) => math.max(
        (a ~/ boardWidth - b ~/ boardWidth).abs(), (a % boardWidth - b % boardWidth).abs());
    final shrines = [for (final t in result) if (t.kind == SpecialKind.shrine) t.cell];
    final folk = [home];
    var left = rng.nextBool();
    for (final MapEntry(key: id, value: at) in _villagerAt.entries) {
      final i = result.indexWhere((t) => t.id == id);
      if (i < 0) continue;
      left = !left;
      final wide = math.min(20.0, at * .28);
      final ring = ringForBand(bandAt(kLanternRow + at.round(), kLanternCol));
      List<int> spots(int gap) {
        final out = <int>{};
        for (var along = at - 3; along <= at + 3; along++) {
          for (var side = 4.0; side <= wide; side++) {
            final s = left ? -side : side;
            final r = (kLanternRow + along * math.cos(a) - s * math.sin(a)).round();
            final c = (kLanternCol + along * math.sin(a) + s * math.cos(a)).round();
            final cell = r * boardWidth + c;
            if (ringAt(r, c) != ring) continue;
            if (used.contains(cell) || isWater(r, c) || isBay(r, c, {slot}) || isReserved(r, c, {slot})) continue;
            if (landOwner(r, c, slot, everyone) != null) continue;
            if (shrines.any((s) => apart(s, cell) < villagerShrineGap)) continue;
            if (folk.any((f) => apart(f, cell) < gap)) continue;
            out.add(cell);
          }
        }
        return out.toList();
      }

      var options = spots(8);
      if (options.isEmpty) {
        left = !left;
        options = spots(8);
      }
      if (options.isEmpty) options = spots(4);
      if (options.isEmpty) continue;
      final cell = options[rng.nextInt(options.length)];
      used.add(cell);
      folk.add(cell);
      result[i] = SpecialTile(id: id, kind: SpecialKind.villager, cell: cell);
    }
  }

  /// spec-36: two riddle stones in each of the seven regions (14), from their
  /// own random stream so nothing else ever moves. Ids `t0`..`t13`.
  void _placeLoreTablets(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x36A);
    const bands = [
      Band.sunnyShore,
      Band.meadow,
      Band.whisperWoods,
      Band.ribbonRiver,
      Band.ruinHills,
      Band.echoMountains,
      Band.cloudCap,
    ];
    const lo = kLanternRow - kShoreEdge, hi = kLanternRow + kShoreEdge;
    final cellsOf = {for (final b in bands) b: <int>[]};
    for (var r = lo; r <= hi; r++) {
      for (var c = lo; c <= hi; c++) {
        // (No bay needs leaving out: every bay is in a wedge.)
        final cells = cellsOf[bandAt(r, c)];
        if (cells != null && !inAnyWedge(r, c)) cells.add(r * boardWidth + c);
      }
    }
    for (var b = 0; b < bands.length; b++) {
      final cells = cellsOf[bands[b]]!;
      for (var k = 0; k < 2 && cells.isNotEmpty; k++) {
        final cell = cells[rng.nextInt(cells.length)];
        cells.remove(cell);
        if (used.contains(cell)) {
          k--;
          continue;
        }
        used.add(cell);
        result.add(SpecialTile(id: 't${b * 2 + k}', kind: SpecialKind.lore, cell: cell));
      }
    }
  }

  /// spec-22 D: 8 more villagers (`v12`..`v19`) higher up, where the climb is
  /// long, from their own random stream so the first 12 never move.
  void _placeMoreVillagers(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x22D);
    var n = villagerCount;
    for (final (ring, count) in const [(Ring.hills, 4), (Ring.mountains, 4)]) {
      for (final cell in _pickCells(rng, ring, count, used, waterOk: false)) {
        result.add(SpecialTile(id: 'v${n++}', kind: SpecialKind.villager, cell: cell));
        used.add(cell);
      }
    }
  }

  /// Villagers per ring: the first stands a few squares from home.
  static const _villagersPerRing = {
    Ring.meadow: 1,
    Ring.forest: 4,
    Ring.hills: 4,
    Ring.mountains: 3,
  };

  /// Adds the 12 villagers after every other special, from their own random
  /// stream, so no earlier chest, shrine or landmark ever moves.
  void _placeVillagers(List<SpecialTile> result, Set<int> used) {
    final rng = math.Random(seed ^ 0x16F);
    var n = 0;
    void add(int cell) {
      result.add(SpecialTile(id: 'v${n++}', kind: SpecialKind.villager, cell: cell));
      used.add(cell);
    }

    // The first one: 4..8 squares from the (first) home, inside the meadow.
    final hr = homes.first ~/ boardWidth, hc = homes.first % boardWidth;
    final near = <int>[];
    for (var r = hr - 8; r <= hr + 8; r++) {
      for (var c = hc - 8; c <= hc + 8; c++) {
        if (r < 0 || c < 0 || r >= boardHeight || c >= boardWidth) continue;
        final d = math.max((r - hr).abs(), (c - hc).abs());
        final cell = r * boardWidth + c;
        if (d < 4 || used.contains(cell)) continue;
        // Letterra: stay on land (not the Deep, not an open bay).
        if (isLetterra &&
            (ringAt(r, c) == Ring.coast || isBay(r, c, takenSlots))) {
          continue;
        }
        near.add(cell);
      }
    }
    if (near.isNotEmpty) add(near[rng.nextInt(near.length)]);

    for (final entry in _villagersPerRing.entries) {
      if (entry.key == Ring.meadow) continue;
      for (final cell in _pickCells(rng, entry.key, entry.value, used, waterOk: false)) {
        add(cell);
      }
    }
  }

  /// The villager tiles, in id order (the meadow one is first).
  List<SpecialTile> get villagers => [for (final s in specials) if (s.kind == SpecialKind.villager) s];

  // ── Cell selection helpers ───────────────────────────────────────────────

  /// Returns up to [count] non-overlapping cell indices from [ring].
  /// Skips water cells unless [waterOk] is true.
  /// Cells already in [used] are excluded from the result (not from [used]).
  List<int> _pickCells(
    math.Random rng,
    Ring ring,
    int count,
    Set<int> used, {
    required bool waterOk,
  }) {
    final candidates = isLetterra
        ? [
            for (final c in _letterraCells[ring]!)
              if (waterOk || !isWater(c ~/ boardWidth, c % boardWidth)) c
          ]
        : _cellsInRing(ring, waterOk: waterOk);
    // Fisher-Yates shuffle drawing from the shared RNG so placement is
    // globally deterministic.
    for (var i = candidates.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = candidates[i];
      candidates[i] = candidates[j];
      candidates[j] = tmp;
    }
    final picks = <int>[];
    for (final c in candidates) {
      if (picks.length >= count) break;
      if (!used.contains(c)) picks.add(c);
    }
    return picks;
  }

  /// All cells in [ring], scanning just the ring's bounding box.
  /// Optionally excludes water cells.
  List<int> _cellsInRing(Ring ring, {required bool waterOk}) {
    final (minR, maxR, minC, maxC) = _ringBounds(ring);
    final result = <int>[];
    for (var r = minR; r <= maxR; r++) {
      for (var c = minC; c <= maxC; c++) {
        if (ringAt(r, c) != ring) continue;
        if (!waterOk && isWater(r, c)) continue;
        result.add(r * boardWidth + c);
      }
    }
    return result;
  }

  /// Tight bounding box that contains all cells of [ring].
  (int, int, int, int) _ringBounds(Ring ring) {
    if (homes.isEmpty) {
      return (0, boardHeight - 1, 0, boardWidth - 1);
    }
    // For multi-village (spec-17), the union of all homes' bounding boxes.
    var minR = boardHeight - 1;
    var maxR = 0;
    var minC = boardWidth - 1;
    var maxC = 0;
    final maxDist = switch (ring) {
      Ring.meadow => _meadowMax,
      Ring.forest => _forestMax,
      Ring.river => _riverMax,
      Ring.hills => _hillsMax,
      Ring.mountains => _mountainsMax,
      Ring.coast => math.max(boardWidth, boardHeight),
    };
    for (final h in homes) {
      final hr = h ~/ boardWidth;
      final hc = h % boardWidth;
      minR = math.min(minR, math.max(0, hr - maxDist));
      maxR = math.max(maxR, math.min(boardHeight - 1, hr + maxDist));
      minC = math.min(minC, math.max(0, hc - maxDist));
      maxC = math.max(maxC, math.min(boardWidth - 1, hc + maxDist));
    }
    return (minR, maxR, minC, maxC);
  }
}
