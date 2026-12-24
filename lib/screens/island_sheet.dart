import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../game/letter_tile.dart';
import '../journey/journey.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart' show BuildingPicture;
import '../lore/lore_data.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_cards.dart' show MeaningCard, showVillageSheet;
import '../village/village_rewards.dart' show regionDoneCoins;
import 'lore_book_screen.dart';

// One island's list (2026-12-24, from spec-34's Journey): its buildings, built
// or still to spell, then who and what is hidden there, and the Lore Book.

/// Coins for the first word in a new region.
const _regionCoins = 15;

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 48,
          height: 5,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: WColors.muted, borderRadius: BorderRadius.circular(3)),
        ),
      );
}

class IslandSheet extends ConsumerWidget {
  const IslandSheet({super.key, required this.stop, required this.stops, required this.found, required this.onBuild});

  final RegionStop stop;

  /// Every region and what was found, for the Lore Book.
  final List<RegionStop> stops;
  final Set<String> found;
  final void Function(Band band) onBuild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = stop.state == StopState.here || stop.state == StopState.done;
    final n = stop.buildings.length;
    return Column(
      key: ValueKey('stop-${stop.band.name}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Handle(),
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text(stop.band.displayName, style: WText.heading))),
          if (open)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(
                color: stop.state == StopState.done ? WColors.sun : WColors.white,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(stop.state == StopState.done ? 'All built!' : '${stop.built.length} of $n',
                  style: WText.buttonSmall.copyWith(color: WColors.ink)),
            ),
        ]),
        const SizedBox(height: 2),
        if (open) ...[
          if (stop.state != StopState.done) Text('Build all $n for $regionDoneCoins coins.', style: WText.label),
          const SizedBox(height: 4),
          for (final d in stop.buildings) ...[
            _BuildingLine(
              def: d,
              built: stop.isBuilt(d),
              onBuild: () => onBuild(stop.band),
              onMeaning: () => showVillageSheet<void>(
                  context, MeaningCard(word: d.word, loadDefinition: ref.read(definitionServiceProvider).getDefinition)),
            ),
            const Divider(height: 2, thickness: 2, color: WColors.boardCell),
          ],
          const SizedBox(height: 6),
          if (stop.villagersTotal > 0)
            _CountLine(
              key: ValueKey('villagers-${stop.band.name}'),
              icon: Icons.people,
              text: 'Villagers',
              found: stop.villagersFound,
              total: stop.villagersTotal,
            ),
          if (stop.findsTotal > 0)
            _CountLine(
              key: ValueKey('finds-${stop.band.name}'),
              icon: Icons.diamond_outlined,
              text: 'Treasures and shrines',
              found: stop.findsFound,
              total: stop.findsTotal,
            ),
          for (final name in stop.foundNames)
            Padding(
              key: ValueKey('found-$name'),
              padding: const EdgeInsets.only(left: 30, top: 1),
              child: Row(children: [
                const Icon(Icons.check, size: 16, color: WColors.grass),
                const SizedBox(width: 4),
                Expanded(child: Text(name, style: WText.body.copyWith(fontSize: 15))),
              ]),
            ),
          const SizedBox(height: 8),
          _LoreRow(
            pages: kLoreTablets.where((t) => found.contains(t.id)).length,
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => LoreBookScreen(stops: stops, found: found))),
          ),
          const SizedBox(height: 8),
          Text('Words of ${stop.minLetters}+ letters clear the fog here', style: WText.label),
        ] else ...[
          Text(
            stop.state == StopState.next
                ? '$n new buildings wait here. Spell words of ${stop.minLetters}+ letters to reach it: +$_regionCoins coins.'
                : '$n new buildings wait here.',
            style: WText.body,
          ),
          const SizedBox(height: 10),
          Center(child: _Skyline(stop: stop, dark: stop.state == StopState.next)),
        ],
      ],
    );
  }
}

/// The North Peak's.
class LanternSheet extends StatelessWidget {
  const LanternSheet({super.key});

  @override
  Widget build(BuildContext context) => const Column(
        key: ValueKey('stop-peak'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Handle(),
          Text('The Great Lantern', style: WText.heading),
          SizedBox(height: 4),
          Text('It waits on the North Peak. Light every pane with your family.', style: WText.body),
        ],
      );
}

/// A building on the list: its word in tiles, or a box for each letter, what it
/// is, and Build.
class _BuildingLine extends StatelessWidget {
  const _BuildingLine({required this.def, required this.built, required this.onBuild, required this.onMeaning});

  final MagicWordDef def;
  final bool built;
  final VoidCallback onBuild, onMeaning;

  @override
  Widget build(BuildContext context) => Semantics(
        button: built,
        label: built
            ? '${def.displayName}, built. ${def.clue}'
            : 'Not built. ${def.word.length} letters. ${def.clue}',
        child: GestureDetector(
          key: ValueKey('b-${def.word}'),
          behavior: HitTestBehavior.opaque,
          onTap: built ? onMeaning : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(
                child: ExcludeSemantics(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (built)
                      Wrap(spacing: 2, children: [
                        for (final ch in def.word.split(''))
                          SizedBox(width: 28, height: 28, child: LetterTile(letter: ch, fontSize: 18)),
                      ])
                    else
                      _LetterBoxes(def.word.length),
                    const SizedBox(height: 4),
                    Text(def.clue, style: WText.body.copyWith(fontSize: 16)),
                    if (def.hasAbility) Text(def.description, style: WText.label),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              if (built)
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(color: WColors.grass, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, size: 22, color: WColors.white),
                )
              else
                ChunkyButton(key: ValueKey('build-${def.word}'), label: 'Build', size: ChunkySize.small, onPressed: onBuild),
            ]),
          ),
        ),
      );
}

class _LoreRow extends StatelessWidget {
  const _LoreRow({required this.pages, required this.onTap});
  final int pages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('journey-lore'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: WColors.white,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
        ),
        child: Row(
          children: [
            const Icon(Icons.menu_book_rounded, color: WColors.ink, size: 24),
            const SizedBox(width: 12),
            Expanded(child: Text('Lore Book: $pages of ${kLoreTablets.length} riddle pages', style: WText.bodyBold)),
            const Icon(Icons.chevron_right_rounded, color: WColors.ink),
          ],
        ),
      ),
    );
  }
}

class _CountLine extends StatelessWidget {
  const _CountLine({super.key, required this.icon, required this.text, required this.found, required this.total});
  final IconData icon;
  final String text;
  final int found;
  final int total;

  @override
  Widget build(BuildContext context) {
    final done = found >= total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 22, color: WColors.ink),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: WText.body)),
          Text('$found of $total', style: WText.button),
          const SizedBox(width: 6),
          Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 22, color: done ? WColors.grass : WColors.muted),
        ],
      ),
    );
  }
}

/// The buildings of a region not reached: dark shapes (the very next region)
/// or pale ones.
class _Skyline extends StatelessWidget {
  const _Skyline({required this.stop, required this.dark});
  final RegionStop stop;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? const Color(0xFF4A4458) : WColors.muted.withOpacity(0.55);
    return Wrap(spacing: 4, children: [
      for (final d in stop.buildings)
        SizedBox(
          key: ValueKey('shape-${d.word}'),
          width: 40,
          height: 40,
          child: BuildingPicture(d.word, silhouette: color, fallback: Icon(d.icon, color: color, size: 28)),
        ),
    ]);
  }
}

/// One empty box per letter of a word still to spell.
class _LetterBoxes extends StatelessWidget {
  const _LetterBoxes(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$count letters',
        child: ExcludeSemantics(
          child: Wrap(spacing: 3, runSpacing: 3, children: [
            for (var i = 0; i < count; i++)
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: WColors.white,
                  border: Border.all(color: WColors.muted, width: 1.5),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ]),
        ),
      );
}
