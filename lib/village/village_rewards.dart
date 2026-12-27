import 'magic_word.dart';
import 'structures.dart';

// Infinite Estate's small rewards, as pure rules so they're easy to test.

const int firstBuildingCoins = 10;

/// The word a brand-new village's first letters can always spell: a Sunny
/// Shore building.
const String kFirstWord = 'HUT';

/// Whether [rack] holds every letter of [word].
bool hasLettersFor(String word, List<String?> rack) {
  final left = List<String?>.from(rack);
  return word.split('').every(left.remove);
}
const int swapCoinCost = 5;

/// Magic words built now that have never been built before. Words already
/// in [discovered] (including from older saves) never count again.
Set<String> newDiscoveries(List<BoardStructure> structures, Set<String> discovered) =>
    structures.map((s) => s.def.word).where((w) => !discovered.contains(w)).toSet();

/// Coins for building [words] for the first time.
int coinsForDiscoveries(Set<String> words) => words.length * firstBuildingCoins;

/// A gold chest comes with every this many things built: kinds of building, and
/// houses (Ryan, 2026-12-26).
const kBuiltPerChest = 5;
const kChestCoins = 20;

/// Everything ever built here: each building counts once, and so does each
/// house of the most there have been at once, so nothing taken apart and built
/// again counts twice.
int builtSoFar(Set<String> discovered, List<int> homesReached) =>
    discovered.length + (homesReached.isEmpty ? 0 : homesReached.first);

/// Chests [built] has earned beyond the [opened] ones.
int chestsWaiting(int built, int opened) => (built ~/ kBuiltPerChest - opened).clamp(0, 1000).toInt();

/// "2 more to a gold chest."; null just as one comes.
String? nextChestLine(int built) =>
    built % kBuiltPerChest == 0 ? null : '${kBuiltPerChest - built % kBuiltPerChest} more to a gold chest.';

/// The most free Swaps you can hold: 1 for everyone, one more with a Farm and one more
/// with the Shrine of Wind.
int maxFreeSwaps({required bool hasFarm, bool hasWind = false}) => 1 + (hasFarm ? 1 : 0) + (hasWind ? 1 : 0);

/// How long a used free Swap takes to come back (Ryan, 2026-12-25; they used
/// to start again every visit).
const kSwapRest = Duration(hours: 1);

/// The free Swaps of [uses] that aren't back yet at [now]. A phone clock set
/// back never makes anyone wait longer.
List<DateTime> swapsResting(Iterable<DateTime> uses, DateTime now) =>
    [for (final at in uses) if (!now.isBefore(at) && now.difference(at) < kSwapRest) at];

/// How many free Swaps are left with [used] of them not back yet.
int freeSwapsLeft({required int used, required bool hasFarm, bool hasWind = false}) {
  final left = maxFreeSwaps(hasFarm: hasFarm, hasWind: hasWind) - used;
  return left < 0 ? 0 : left;
}

/// What the next Swap costs: free ones are used before coins.
int nextSwapCost({required int used, required bool hasFarm, bool hasWind = false}) =>
    freeSwapsLeft(used: used, hasFarm: hasFarm, hasWind: hasWind) > 0 ? 0 : swapCoinCost;

/// Coins for reaching [level]: 10, and 25 for every fifth one.
int levelCoins(int level) => level % 5 == 0 ? 25 : 10;

/// Levels up to [level] whose coins haven't been paid ([paid]), lowest first.
/// Points from the Daily and the fair count too, so there can be several.
List<int> unpaidLevels(int level, Set<int> paid) => [
      for (var lv = 2; lv <= level; lv++)
        if (!paid.contains(lv)) lv,
    ];

/// spec-22 E: coins once for building every building of a region.
const int regionDoneCoins = 50;

/// Regions (reach numbers, the order of [kBuildingBands]) whose every
/// building is in [discovered] and that haven't been paid yet.
Set<int> newlyDoneRegions(Set<String> discovered, Set<int> done) => {
      for (var reach = 0; reach < kBuildingBands.length; reach++)
        if (!done.contains(reach) && buildingsOf(kBuildingBands[reach]).every((d) => discovered.contains(d.word)))
          reach,
    };


/// The planet's goal card: the nearest region you have reached that still
/// has buildings to make, or else the next region to reach. Null when every
/// region's buildings are made.
({int reach, List<MagicWordDef> words, int built, bool reached})? townGoalFor(Set<int> reached, Set<String> discovered) {
  for (var reach = 0; reach < kBuildingBands.length; reach++) {
    final words = buildingsOf(kBuildingBands[reach]);
    final built = words.where((d) => discovered.contains(d.word)).length;
    if (built == words.length) continue;
    return (reach: reach, words: words, built: built, reached: reached.contains(reach));
  }
  return null;
}

/// How long your Well needs to fill up again after a free letter (Ryan,
/// 2026-12-25: a few hours; it used to be once a visit).
const kWellRest = Duration(hours: 4);

/// How long until the Well gives a letter again: zero when it is ready. A
/// phone clock set back never makes the wait longer than [kWellRest].
Duration wellWait(DateTime? last, DateTime now) {
  if (last == null || now.isBefore(last)) return Duration.zero;
  final left = kWellRest - now.difference(last);
  return left.isNegative ? Duration.zero : left;
}

/// "Next letter in 3 hours", for the Well's card.
String wellWaitLabel(Duration left) {
  final minutes = (left.inSeconds / 60).ceil();
  if (minutes < 60) return 'Next letter in $minutes ${minutes == 1 ? 'minute' : 'minutes'}';
  final hours = (minutes / 60).ceil();
  return 'Next letter in $hours ${hours == 1 ? 'hour' : 'hours'}';
}
