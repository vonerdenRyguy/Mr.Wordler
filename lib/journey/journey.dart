import '../explore/explore_rules.dart' show minLength;
import '../explore/island_map.dart';
import '../letterra/planet.dart';
import '../settings/word_level.dart';
import '../village/magic_word.dart';

// spec-34: what the planet's climb looks like, worked out from what the
// village already saved. Pure: nothing here is stored.

enum StopState {
  /// Every building of the region is built.
  done,

  /// The furthest region the village has reached.
  here,

  /// The very next region: its buildings show as dark silhouettes.
  next,

  /// Further away: only how many buildings wait.
  later,
}

/// One region on the climb, with its checklist.
class RegionStop {
  const RegionStop({
    required this.band,
    required this.reach,
    required this.state,
    required this.buildings,
    required this.built,
    required this.villagersFound,
    required this.villagersTotal,
    required this.findsFound,
    required this.findsTotal,
    required this.minLetters,
    this.foundNames = const [],
  });

  final Band band;

  /// The region's reach number (0 = the Shore ... 7 = the Peak).
  final int reach;
  final StopState state;
  final List<MagicWordDef> buildings;
  final Set<String> built;
  final int villagersFound;
  final int villagersTotal;

  /// Chests, golden squares, shrines and landmarks.
  final int findsFound;
  final int findsTotal;

  /// The shortest word that clears fog here for the player's word level.
  final int minLetters;

  /// Names of the landmarks and shrines found here.
  final List<String> foundNames;

  bool isBuilt(MagicWordDef d) => built.contains(d.word);

  int get total => buildings.length + villagersTotal + findsTotal;
  int get ticked => built.length + villagersFound + findsFound;

  /// 0..1 across buildings, villagers and finds together.
  double get progress => total == 0 ? 0 : ticked / total;
}

/// The single next thing to do, in words.
class JourneyGoal {
  const JourneyGoal(this.text, {this.reach, this.clue, this.letters, this.gives});
  final String text;

  /// For a building to spell: its riddle, how many letters, and what it does.
  final String? clue;
  final int? letters;
  final String? gives;

  /// The region it is about.
  final int? reach;
}


/// Every stop from the Shore up to the Peak.
///
/// [reached] are the region reach numbers the village has cleared fog in (the
/// Shore and Meadow count from the start); [cloudsOpen] opens the Cloud Cap.
List<RegionStop> journeyStops({
  required IslandMap map,
  required Set<String> discoveredWords,
  required Set<String> foundSpecials,
  required Set<String> metVillagers,
  required int reach,
  required bool cloudsOpen,
  required WordLevel level,
}) {
  final furthest = reach.clamp(1, kBuildingBands.length - 1);
  final stops = <RegionStop>[];
  var nextIndex = furthest + 1;
  if (cloudsOpen && nextIndex == kBuildingBands.indexOf(Band.cloudCap)) nextIndex++;
  for (var i = 0; i < kBuildingBands.length; i++) {
    final band = kBuildingBands[i];
    final buildings = buildingsOf(band);
    final built = {for (final d in buildings) if (discoveredWords.contains(d.word)) d.word};
    var vTotal = 0, vFound = 0, fTotal = 0, fFound = 0;
    final names = <String>[];
    for (final s in map.specials) {
      if (map.bandAtIndex(s.cell) != band) continue;
      if (s.kind == SpecialKind.villager) {
        vTotal++;
        if (metVillagers.contains(s.id)) vFound++;
      } else if (s.kind != SpecialKind.boulder) {
        fTotal++;
        if (foundSpecials.contains(s.id)) {
          fFound++;
          if (s.landmark case final lk?) names.add(lk.displayName);
          if (s.shrine case final sh?) names.add(sh.displayName);
        }
      }
    }
    final isDone = buildings.isNotEmpty && built.length == buildings.length;
    final reached = i <= furthest || (cloudsOpen && band == Band.cloudCap);
    final state = reached
        ? (isDone ? StopState.done : StopState.here)
        : (i == nextIndex ? StopState.next : StopState.later);
    stops.add(RegionStop(
      band: band,
      reach: i,
      state: state,
      buildings: buildings,
      built: built,
      villagersFound: vFound,
      villagersTotal: vTotal,
      findsFound: fFound,
      findsTotal: fTotal,
      minLetters: minLength(IslandMap.ringForBand(band), level),
      foundNames: names,
    ));
  }
  return stops;
}

/// The one thing to suggest next, or null when everything is built.
JourneyGoal? nextGoal(List<RegionStop> stops) {
  final inReach = stops.where((s) => s.state == StopState.here || s.state == StopState.done).toList();
  // A brand-new village stands on the Sunny Shore, and a building word builds
  // only in its own region: name the Shore's words outright, not a riddle
  // about a Meadow building (Sprint 1).
  if (stops.every((s) => s.built.isEmpty)) {
    final shore = stops.where((s) => s.band == Band.sunnyShore).firstOrNull;
    if (shore != null && shore.buildings.isNotEmpty) {
      return JourneyGoal('Spell ${orList([for (final d in shore.buildings) d.word])} on the Sunny Shore '
          'to raise your first building.',
          reach: shore.reach);
    }
  }
  // The furthest region you are in, then the ones behind it, nearest first;
  // of the two starting regions the Shore (where a village begins) comes
  // before the Meadow.
  final order = [
    for (final s in inReach.reversed)
      if (s.reach > 1) s,
    ...inReach.where((s) => s.reach <= 1),
  ];
  // Buildings that do something come first (spec-43): they are worth the most.
  for (final s in order) {
    for (final d in s.buildings) {
      if (d.hasAbility && !s.isBuilt(d)) {
        return JourneyGoal('Spell ${regionBuildingName(s.band)}',
            clue: d.clue, letters: d.word.length, gives: d.description, reach: s.reach);
      }
    }
  }
  for (final s in order) {
    for (final d in s.buildings) {
      if (!s.isBuilt(d)) {
        return JourneyGoal('Spell ${regionBuildingName(s.band)}', clue: d.clue, letters: d.word.length, reach: s.reach);
      }
    }
  }
  final next = stops.where((s) => s.state == StopState.next).firstOrNull;
  if (next != null) {
    return JourneyGoal(
        'Reach ${next.band.displayName}: spell words of ${next.minLetters} or more letters to clear the fog.',
        reach: next.reach);
  }
  return null;
}


/// "HUT", "HUT or DOCK", "HUT, DOCK, BOAT or SHELL".
String orList(List<String> words) {
  if (words.length <= 1) return words.join();
  return '${words.sublist(0, words.length - 1).join(', ')} or ${words.last}';
}

/// The buildings that do something, in climbing order, and whether each is
/// built: the Journey's list of goals (spec-43).
List<({MagicWordDef def, bool built, bool reached})> jobBuildings(List<RegionStop> stops) => [
      for (final s in stops)
        for (final d in s.buildings)
          if (d.hasAbility) (def: d, built: s.isBuilt(d), reached: s.state == StopState.here || s.state == StopState.done),
    ];
