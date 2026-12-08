import 'dart:math';

import 'package:flutter/material.dart';

import '../explore/island_map.dart' show LandmarkKind;
import '../letterra/globe_painter.dart' show GlobePainter;
import '../letterra/planet.dart' show Band;
import '../letterra/sprite_picture.dart';
import '../online/town_square.dart' show squareBuilding;
import '../screens/square_art.dart' show SquareBuildingArt;
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'magic_word.dart';
import 'village_cards.dart';

// How many of `word`'s letters (respecting duplicates -- two A's needed
// means two A's in hand, not one) are currently in the player's rack.
// Used to show "3 of 4 letters needed" without requiring the player to
// count their own rack by eye.
int lettersTowardWord(String word, List<String?> rackCells) {
  final rackCounts = <String, int>{};
  for (final c in rackCells) {
    if (c != null) rackCounts[c] = (rackCounts[c] ?? 0) + 1;
  }
  final needed = <String, int>{};
  for (final ch in word.split('')) {
    needed[ch] = (needed[ch] ?? 0) + 1;
  }
  int have = 0;
  needed.forEach((letter, count) {
    have += min(count, rackCounts[letter] ?? 0);
  });
  return have;
}

// A scrollable sheet listing every magic word, whether it's been
// discovered (built at least once, ever) yet, and -- for ones not yet
// discovered -- how close the player's current hand is to being able to
// spell it. Deliberately shows the word/letters needed rather than
// hiding them: the point is to make "save up for this word" visible, not
// to turn it into a guessing game.
class DiscoveryJournalView extends StatelessWidget {
  const DiscoveryJournalView({
    super.key,
    required this.rackCells,
    required this.discoveredWords,
    this.foundLandmarks = const {},
    this.loadDefinition,
    this.villagersMet = 0,
    this.villagersTotal = 0,
    this.onVillagers,
    this.onJourney,
    this.regionsReached = const {0, 1},
    this.regionsDone = const {},
    this.cloudsOpen = false,
    this.squareBuildings = const [],
  });

  /// spec-34: opens The Journey (the climb, region by region).
  final VoidCallback? onJourney;

  /// spec-19: what the family built in the old Town Square (building ids),
  /// listed under the Cloud Cap.
  final List<String> squareBuildings;

  /// spec-19: the clouds are open, so the Cloud Cap's clues show.
  final bool cloudsOpen;

  /// spec-22 E: regions (reach numbers: 0 Shore, 1 Meadow, 2 Woods...) your
  /// cleared land has reached. Only their clues show.
  final Set<int> regionsReached;

  /// Regions whose every building has been built.
  final Set<int> regionsDone;

  final List<String?> rackCells;
  final Set<String> discoveredWords;
  // spec-15: landmarks found on the island.
  final Set<LandmarkKind> foundLandmarks;
  // spec-16: a row that opens Your villagers; hidden when [onVillagers] is null.
  final int villagersMet;
  final int villagersTotal;
  final VoidCallback? onVillagers;
  // For each row's "What it means" link; null hides the link.
  final DefinitionLoader? loadDefinition;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: WColors.card,
            border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
            borderRadius: BorderRadius.vertical(top: Radius.circular(WSize.radiusHero)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(16.0),
            children: [
              Semantics(header: true, child: const Text('Discovery Journal', style: WText.heading)),
              const SizedBox(height: 4),
              const Text('Buildings by region, and island discoveries.', style: WText.label),
              if (onJourney != null) ...[
                const SizedBox(height: 12),
                ChunkyCard(
                  key: const ValueKey('journal-journey'),
                  onTap: onJourney,
                  child: Row(
                    children: [
                      const Icon(Icons.landscape_rounded, color: WColors.ink),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('The Journey: see what is ahead', style: WText.bodyBold)),
                      const Icon(Icons.chevron_right, color: WColors.ink),
                    ],
                  ),
                ),
              ],
              if (onVillagers != null) ...[
                const SizedBox(height: 12),
                ChunkyCard(
                  onTap: onVillagers,
                  child: Row(
                    children: [
                      const Icon(Icons.people, color: WColors.ink),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('Villagers', style: WText.bodyBold)),
                      Text('$villagersMet/$villagersTotal', style: WText.button),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right, color: WColors.ink),
                    ],
                  ),
                ),
              ],
              if (foundLandmarks.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Landmarks', style: WText.bodyBold),
                const SizedBox(height: 8),
                for (final lk in LandmarkKind.values)
                  if (foundLandmarks.contains(lk))
                    _LandmarkEntry(kind: lk),
                const SizedBox(height: 8),
              ],
              // spec-22 E: one section per region, from the Shore upward.
              for (var reach = 0; reach < kBuildingBands.length; reach++) ...[
                const SizedBox(height: 8),
                _RegionHeader(
                  band: kBuildingBands[reach],
                  built: buildingsOf(kBuildingBands[reach]).where((d) => discoveredWords.contains(d.word)).length,
                  done: regionsDone.contains(reach),
                ),
                const SizedBox(height: 8),
                if (cloudsOpen && kBuildingBands[reach] == Band.cloudCap)
                  const Padding(
                    padding: EdgeInsets.only(bottom: WSize.gap2),
                    child: Text('The clouds are open! Spell these up there.', style: WText.body),
                  ),
                if (regionsReached.contains(reach) ||
                    reach <= 1 ||
                    (cloudsOpen && kBuildingBands[reach] == Band.cloudCap))
                  for (final def in buildingsOf(kBuildingBands[reach]))
                    discoveredWords.contains(def.word)
                        ? _JournalEntry(
                            def: def,
                            isDiscovered: true,
                            lettersHave: lettersTowardWord(def.word, rackCells),
                            onWhatItMeans: loadDefinition == null
                                ? null
                                : () => showVillageSheet<void>(
                                    context, MeaningCard(word: def.word, loadDefinition: loadDefinition!)),
                          )
                        : _ClueEntry(def: def)
                else
                  _NotReachedEntry(band: kBuildingBands[reach]),
                if (kBuildingBands[reach] == Band.cloudCap && squareBuildings.isNotEmpty)
                  _OldSquare(ids: squareBuildings),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// spec-19: the old Town Square's buildings. Since spec-24 this is where they
/// can be seen.
class _OldSquare extends StatelessWidget {
  const _OldSquare({required this.ids});

  final List<String> ids;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final id in ids) {
      final name = squareBuilding(id)?.name ?? id;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        key: const ValueKey('old-town-square'),
        color: WColors.sunTint,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('From the old Town Square', style: WText.bodyBold),
          const SizedBox(height: 4),
          Wrap(spacing: WSize.gap2, runSpacing: WSize.gap2, children: [
            for (final id in ids.toSet()) SquareBuildingArt(id: id, size: 56),
          ]),
          Text(
            '${[for (final e in counts.entries) e.value > 1 ? '${e.key} x${e.value}' : e.key].join(', ')}: '
            'your family built these.',
            style: WText.body.copyWith(fontSize: 15),
          ),
        ]),
      ),
    );
  }
}

class _LandmarkEntry extends StatelessWidget {
  const _LandmarkEntry({required this.kind});

  final LandmarkKind kind;

  static const _icons = {
    LandmarkKind.giantOak: Icons.park,
    LandmarkKind.waterfall: Icons.water,
    LandmarkKind.windmill: Icons.wind_power,
    LandmarkKind.castle: Icons.castle,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        color: const Color(0xFFFFF8E1),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: WColors.sun,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_icons[kind] ?? Icons.star, color: WColors.ink, size: 22),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind.displayName, style: WText.bodyBold),
                  Text('Landmark discovered!', style: WText.label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JournalEntry extends StatelessWidget {
  const _JournalEntry({required this.def, required this.isDiscovered, required this.lettersHave, this.onWhatItMeans});

  final MagicWordDef def;
  final bool isDiscovered;
  final int lettersHave;
  final VoidCallback? onWhatItMeans;

  @override
  Widget build(BuildContext context) {
    final needed = def.word.length;
    final ready = lettersHave >= needed;
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        color: isDiscovered ? WColors.card : WColors.paper,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: def.color,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(def.icon, color: WColors.ink, size: 24),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(def.displayName, style: WText.bodyBold),
                  Text(def.description, style: WText.body.copyWith(fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                    isDiscovered ? 'Discovered!' : '$lettersHave of $needed letters needed',
                    style: WText.label.copyWith(
                      color: isDiscovered ? WColors.grass : (ready ? WColors.ink : WColors.muted),
                    ),
                  ),
                  if (onWhatItMeans != null)
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onWhatItMeans,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'What it means',
                            style: WText.label.copyWith(color: WColors.ink, decoration: TextDecoration.underline),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A region's title in the Journal: "Whisper Woods 1/4", a tick when done.
class _RegionHeader extends StatelessWidget {
  const _RegionHeader({required this.band, required this.built, required this.done});

  final Band band;
  final int built;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final total = buildingsOf(band).length;
    return Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(child: Text(band.displayName, style: WText.bodyBold)),
          if (done) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.check_circle, color: WColors.grass)),
          Text('$built/$total', style: WText.button),
        ],
      ),
    );
  }
}

/// spec-22 E: a building not made yet, as a riddle: a grey shape, one box
/// per letter, and its clue.
class _ClueEntry extends StatelessWidget {
  const _ClueEntry({required this.def});

  final MagicWordDef def;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        key: ValueKey('clue-${def.word}'),
        color: WColors.paper,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: WColors.boardCell,
                border: Border.all(color: WColors.muted, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SpritePicture(
                GlobePainter.spriteForWord(def.word),
                silhouette: WColors.muted,
                fallback: Icon(def.icon, color: WColors.muted, size: 24),
              ),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: '${def.word.length} letters',
                    child: ExcludeSemantics(
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (var i = 0; i < def.word.length; i++)
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: WColors.white,
                                border: Border.all(color: WColors.muted, width: 1.5),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('"${def.clue}"', style: WText.body.copyWith(fontSize: 15)),
                  Text('Spell it ${whereToBuild(def.band)}', style: WText.label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A region the village hasn't reached yet: only how many buildings wait.
class _NotReachedEntry extends StatelessWidget {
  const _NotReachedEntry({required this.band});

  final Band band;

  @override
  Widget build(BuildContext context) {
    final n = buildingsOf(band).length;
    final where = whereToBuild(band).replaceFirst(RegExp(r'^(on|in|by) '), '');
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        key: ValueKey('not-reached-${band.name}'),
        color: WColors.paper,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.lock_outline, color: WColors.muted),
            const SizedBox(width: WSize.gap3),
            Expanded(child: Text('Reach $where to see $n new buildings', style: WText.body)),
          ],
        ),
      ),
    );
  }
}

