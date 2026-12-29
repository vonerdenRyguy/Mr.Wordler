import 'dart:math' as math;
import 'dart:typed_data';

import '../village/decorations.dart';
import '../explore/fog.dart';
import '../players/players.dart';
import 'globe_painter.dart';
import 'planet.dart';
import 'slide.dart';
import 'something_to_find.dart';

/// One village to show on the planet, as its own save has it.
class PlanetVillage {
  const PlanetVillage({
    required this.player,
    required this.slot,
    this.letters = const {},
    this.runs = const [],
    this.fog,
    this.loose = const {},
    this.footbridges = 0,
    this.yours = true,
    this.tile,
    this.shrines = const [],
    this.decor = const [],
  });

  /// What its player put on the grass (decorations.dart).
  final List<Placed> decor;

  /// The shrines found, each on its square.
  final List<ShrineSpot> shrines;

  /// The Shop tile colour its owner uses (an item id; null: the usual clay).
  /// Your own village wears yours instead while [yours].
  final String? tile;

  /// Your own village (so its plain words wear your Shop tile colour). False
  /// when it leads the picture only because you are visiting it.
  final bool yours;

  /// Footbridges from Word Bridges (spec-21), at most 3 shown.
  final int footbridges;

  /// Letters not settled into real words (known only inside the village).
  final Set<int> loose;

  final Player player;

  /// The harbor its letters were laid out from.
  final int slot;
  final Map<int, String> letters;
  final List<({String word, List<int> cells})> runs;
  final FogMap? fog;
}

/// Everything the turning Home planet and planet mode draw (spec-18b): your
/// village and those of the others. On one phone every player has harbor 0 in
/// their own save, so the others are shown slid to the next free harbors
/// (spec-19: a village slides, it never turns). Only the picture moves; no save
/// changes.
class PlanetData {
  PlanetData._(this.villages, this.players, this.mySlot, this._slices, this.finds, this.others);

  /// [roads] are pairs of harbors whose villages are joined (spec-19).
  factory PlanetData.of(PlanetVillage mine,
      [List<PlanetVillage> others = const [],
      List<SomethingToFind> finds = const [],
      List<(int, int)> roads = const []]) {
    final villages = <GlobeVillage>[];
    final players = <int, Player>{};
    final slices = <int, _Slice>{};
    // Which harbor each village is shown at.
    final shown = <(PlanetVillage, int)>[];
    for (final v in [mine, ...others]) {
      final taken = {for (final (_, s) in shown) s};
      final slot = taken.contains(v.slot)
          ? kSlotOrder.firstWhere((s) => !taken.contains(s), orElse: () => -1)
          : v.slot;
      if (slot < 0) break;
      shown.add((v, slot));
    }
    final land = {for (final (_, s) in shown) s};
    final standing = <int>{};
    for (var (v, slot) in shown) {
      if (slot != v.slot) v = _slid(v, slot, land: land, avoid: standing);
      standing.addAll(v.letters.keys);
      final fog = v.fog;
      final reach = fog == null ? 1 : reachFromFog(fog, slot);
      players[slot] = v.player;
      slices[slot] = _Slice(fog, reach);
      villages.add(GlobeVillage(
        slot: slot,
        name: v.player.name,
        color: v.player.color,
        buildings: [for (final r in v.runs.take(4)) r.word],
        reach: reach,
        footbridges: v.footbridges,
        letters: v.letters,
        loose: v.loose,
        buildingRuns: v.runs,
        roadsTo: [
          for (final (a, b) in roads)
            if (a == slot) b,
        ],
        mine: identical(v, mine) && mine.yours,
        tile: v.tile,
        shrines: v.shrines,
        decor: v.decor,
      ));
    }
    return PlanetData._(villages, players, mine.slot, slices, finds, others);
  }

  /// [v] slid to harbor [to] for the picture. Worked out once for each.
  static PlanetVillage _slid(PlanetVillage v, int to, {required Set<int> land, required Set<int> avoid}) {
    final made = _slides[v] ??= {};
    return made[to] ??= () {
      // spec-41: a harbor with a turn of its own shows the village turned with
      // it (round its letters' middle), so its words read right there.
      final q = (harborTurn(to) - harborTurn(v.slot)) % 4;
      var pr = 0, pc = 0;
      if (q != 0 && v.letters.isNotEmpty) {
        final rows = v.letters.keys.map((i) => i ~/ kPlanetBoard), cols = v.letters.keys.map((i) => i % kPlanetBoard);
        pr = (rows.reduce(math.min) + rows.reduce(math.max)) ~/ 2;
        pc = (cols.reduce(math.min) + cols.reduce(math.max)) ~/ 2;
      }
      int? spin(int cell) {
        if (q == 0) return cell;
        var dr = cell ~/ kPlanetBoard - pr, dc = cell % kPlanetBoard - pc;
        for (var k = 0; k < q; k++) {
          final nr = -dc;
          dc = dr;
          dr = nr;
        }
        final r = pr + dr, c = pc + dc;
        return r < 0 || c < 0 || r >= kPlanetBoard || c >= kPlanetBoard ? null : r * kPlanetBoard + c;
      }

      final turned = [for (final i in v.letters.keys) if (spin(i) case final n?) n];
      final by = slideOffset(letters: turned, from: v.slot, to: to, landSlots: land, avoid: avoid);
      int? move(int cell) => spin(cell) == null ? null : shiftedCell(spin(cell)!, by.dRow, by.dCol);
      return PlanetVillage(
        player: v.player,
        tile: v.tile,
        shrines: [
          for (final s in v.shrines)
            if (move(s.cell) case final i?) (pic: s.pic, cell: i),
        ],
        decor: [
          for (final d in v.decor)
            if (move(d.cell) case final i?) (what: d.what, cell: i),
        ],
        slot: to,
        letters: {
          for (final e in v.letters.entries)
            if (move(e.key) case final i?) i: e.value,
        },
        loose: {
          for (final c in v.loose)
            if (move(c) case final i?) i,
        },
        runs: [
          for (final r in v.runs)
            (
              word: r.word,
              cells: [
                for (final c in r.cells)
                  if (move(c) case final i?) i,
              ],
            ),
        ],
        fog: v.fog?.shifted(by.dRow, by.dCol),
        footbridges: v.footbridges,
      );
    }();
  }

  static final _slides = Expando<Map<int, PlanetVillage>>();

  final List<GlobeVillage> villages;

  /// The others, as their own saves have them.
  final List<PlanetVillage> others;

  /// Whose village each shown harbor is.
  final Map<int, Player> players;
  final int mySlot;

  /// What glows in planet mode, nearest first.
  final List<SomethingToFind> finds;
  SomethingToFind? get find => finds.isEmpty ? null : finds.first;
  final Map<int, _Slice> _slices;

  late final Set<int> takenSlots = players.keys.toSet();

  /// Whether the Hush covers a square: never where anyone has cleared it. A
  /// part of the planet whose nearest village has no fog to go by follows how
  /// far that village has climbed.
  bool isHushed(int row, int col, double _) {
    final i = row * kPlanetBoard + col;
    for (final s in _slices.values) {
      if (s.fog?.isCleared(i) ?? false) return false;
    }
    final known = _rest[i];
    if (known != 0) return known == 2;
    var slot = mySlot;
    if (_slices.length > 1) {
      final lon = math.atan2((col - kLanternCol).toDouble(), (row - kLanternRow).toDouble());
      var best = double.infinity;
      for (final s in _slices.keys) {
        final d = lonDelta(lon, slotAngle(s)).abs();
        if (d < best) {
          best = d;
          slot = s;
        }
      }
    }
    final slice = _slices[slot]!;
    final hushed = slice.fog != null || hushedByReach(row, col, slice.reach);
    _rest[i] = hushed ? 2 : 1;
    return hushed;
  }

  // What nobody cleared, once worked out (0: not yet, 1: open, 2: under Hush).
  late final _rest = Uint8List(kPlanetBoard * kPlanetBoard);
}

class _Slice {
  const _Slice(this.fog, this.reach);
  final FogMap? fog;
  final int reach;
}

/// How Home's planet turns by itself: round and round at one steady speed,
/// starting from your village. It never rests or slows (Ryan, 2026-12-25).
class HomeTurn {
  const HomeTurn(this.mySlot);

  final int mySlot;

  /// One whole turn.
  static const seconds = 40.0;

  /// The longitude facing you [t] seconds into the turn.
  double lonAt(double t) => wrapLon(slotAngle(mySlot) + t / seconds * 2 * math.pi);
}
