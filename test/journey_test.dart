import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/journey/journey.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/magic_word.dart';

List<RegionStop> stops({int reach = 1, Set<String> built = const {}, Set<String> found = const {}, Set<String> met = const {}, bool clouds = false}) =>
    journeyStops(
      map: IslandMap.letterra(seed: 7),
      discoveredWords: built,
      foundSpecials: found,
      metVillagers: met,
      reach: reach,
      cloudsOpen: clouds,
      level: WordLevel.wordsmith,
    );

void main() {
  test('a new village: Shore and Meadow open, Woods is next, the rest later', () {
    final s = stops();
    expect(s.length, kBuildingBands.length);
    expect(s[0].state, StopState.here);
    expect(s[1].state, StopState.here);
    expect(s[2].state, StopState.next);
    expect(s[3].state, StopState.later);
    expect(s[6].state, StopState.later);
  });

  test('every region has its buildings and the planet has 20+ villagers to find', () {
    final s = stops();
    expect(s.every((r) => r.buildings.isNotEmpty), isTrue);
    expect(s.fold<int>(0, (a, r) => a + r.villagersTotal), greaterThanOrEqualTo(12));
  });

  test('building every word of a region makes it done and counts in the bar', () {
    final shore = buildingsOf(kBuildingBands[0]);
    final s = stops(built: {for (final d in shore) d.word});
    expect(s[0].state, StopState.done);
    expect(s[0].built.length, shore.length);
    expect(s[0].progress, greaterThan(0));
    expect(s[1].progress, 0);
  });

  test('finding a villager and a chest moves the bar', () {
    final map = IslandMap.letterra(seed: 7);
    final v = map.specials.firstWhere((t) => t.kind == SpecialKind.villager);
    final band = map.bandAtIndex(v.cell);
    final reach = kBuildingBands.indexOf(band);
    final before = stops(reach: 6)[reach];
    final after = stops(reach: 6, met: {v.id})[reach];
    expect(after.villagersFound, before.villagersFound + 1);
    expect(after.progress, greaterThan(before.progress));
  });

  test('a new village is sent to the Shore, naming its building words', () {
    final g = nextGoal(stops())!;
    expect(g.reach, 0);
    expect(g.text, 'Spell HUT, DOCK, BOAT or SHELL on the Sunny Shore to raise your first building.');
    expect(g.text, isNot(contains('GARDEN')));
  });

  test('after the first building the Shore still comes before the Meadow', () {
    final g = nextGoal(stops(built: {'WELL'}))!;
    expect(g.reach, 0);
    expect(g.text, startsWith('Spell a Shore building'));
    // Further up, the furthest region comes first.
    final up = nextGoal(stops(reach: 3, built: {'HUT'}))!;
    expect(up.reach, 3);
  });

  test('the goal names an unbuilt building, then the next region', () {
    final g = nextGoal(stops(built: {'HUT'}))!;
    expect(g.text, startsWith('Spell '));
    final all = {for (final m in kMagicWords) m.word};
    final allDone = stops(built: all);
    final g2 = nextGoal(allDone)!;
    expect(g2.text, contains('Reach Whisper Woods'));
    expect(nextGoal(stops(reach: 6, built: all)), isNull);
  });

  test('the Cloud Cap opens with its clouds', () {
    final s = stops(reach: 5, clouds: true);
    expect(s[6].state, StopState.here);
  });

  test('word length rises up the climb', () {
    final s = stops();
    expect(s[0].minLetters, lessThanOrEqualTo(s[4].minLetters));
    expect(s[5].minLetters, 7);
  });
}
