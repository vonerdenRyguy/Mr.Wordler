import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../journey/journey.dart';
import '../letterra/globe_painter.dart' show reachFromFog;
import '../settings/word_level.dart';
import '../village/village_save.dart';

// spec-34: where a village stands on its way up: its regions and next goal.
// Me draws them (me_climb.dart); the planet's goal card opens one of them.

/// Works out the stops from a saved village (the village screen and Home both
/// have one).
List<RegionStop> stopsFromSave(VillageSaveData save, {required bool cloudsOpen, required WordLevel level}) {
  var fog = save.cleared == null ? null : FogMap.fromBase64(save.cleared!);
  if (save.familyCleared case final String theirs) {
    fog = fog?.union(FogMap.fromBase64(theirs)) ?? FogMap.fromBase64(theirs);
  }
  final slot = save.planetSlot ?? 0;
  return journeyStops(
    map: IslandMap.letterra(seed: save.mapSeed, slot: slot),
    discoveredWords: save.builtNow,
    foundSpecials: save.foundSpecials,
    metVillagers: {for (final v in save.villagers.villagers) v.id},
    reach: fog == null ? 1 : reachFromFog(fog, slot),
    cloudsOpen: cloudsOpen,
    level: level,
  );
}

/// The next goal for a village (null save: a brand-new one).
JourneyGoal? goalFromSave(VillageSaveData? save, {required bool cloudsOpen, required WordLevel level}) {
  final stops = save == null
      ? journeyStops(
          map: IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed),
          discoveredWords: const {},
          foundSpecials: const {},
          metVillagers: const {},
          reach: 1,
          cloudsOpen: false,
          level: level,
        )
      : stopsFromSave(save, cloudsOpen: cloudsOpen, level: level);
  return nextGoal(stops);
}
