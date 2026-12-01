// spec-24: what the plain Family page says. Everything here is worked out from
// data alone (no widgets), so tests can check the words.

import '../explore/fog.dart';
import '../letterra/planet.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import 'land_sync.dart';

// ---- How far someone has climbed -------------------------------------------

/// The furthest region (the one nearest the Great Lantern) with fog this person
/// cleared themselves or one of their letters. Null when they have neither.
Band? regionOf({FogMap? fog, Iterable<int> letters = const []}) {
  int? nearest;
  var best = 1 << 30;
  void look(int cell) {
    final dr = cell ~/ kPlanetBoard - kLanternRow, dc = cell % kPlanetBoard - kLanternCol;
    final d = dr * dr + dc * dc;
    if (d < best) {
      best = d;
      nearest = cell;
    }
  }

  letters.forEach(look);
  fog?.clearedCells.forEach(look);
  final cell = nearest;
  if (cell == null) return null;
  final band = bandAt(cell ~/ kPlanetBoard, cell % kPlanetBoard);
  return band == Band.deep ? null : band;
}

final _landRegions = Expando<({Band? band})>();

/// [regionOf] a family member's shared land. Worked out once for each land as
/// it arrives: walking the board on every rebuild would be too slow.
Band? landRegion(FamilyLand land) =>
    (_landRegions[land] ??= (band: regionOf(fog: land.fogMap, letters: land.letters.keys))).band;

/// [regionOf] a village as saved on this phone, read as it will be once it
/// opens (an older save is brought up to date first).
Band? savedRegion(VillageSaveData saved, {required int rackSize}) {
  final village = migrateVillageSave(saved, rackSize: rackSize, planetSlot: saved.planetSlot ?? 0);
  final cleared = village.cleared;
  return regionOf(
    fog: cleared == null ? null : FogMap.fromBase64(cleared),
    letters: [
      for (var i = 0; i < village.boardCells.length; i++)
        if (village.boardCells[i] != null) i,
    ],
  );
}

/// A region's name where two people share a line.
String shortRegionName(Band band) => switch (band) {
      Band.sunnyShore => 'Shore',
      Band.meadow => 'Meadow',
      Band.whisperWoods => 'Woods',
      Band.ribbonRiver => 'River',
      Band.ruinHills => 'Hills',
      Band.echoMountains => 'Mountains',
      Band.cloudCap => 'Cloud Cap',
      Band.northPeak => 'Peak',
      Band.deep => 'Shore',
    };

/// Whether [band] is as far up as [target], or further.
bool hasReached(Band? band, Band target) => band != null && band.index <= target.index;
