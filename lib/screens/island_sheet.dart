import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../game/letter_tile.dart';
import '../journey/journey.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart' show BuildingPicture;
import '../lore/lore_data.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/sheet_bars.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_cards.dart' show MeaningCard, showVillageSheet;
import '../village/village_rewards.dart' show regionDoneCoins;
import 'lore_book_screen.dart';

// One island's card (Ryan, 2026-12-25: the long checklist looked bad and was
// hard to close). Small enough never to scroll, so the island stays in view
// above it: a picture for every building, and one line about the picked one. It
// closes with its X, a swipe down, or a tap anywhere outside.

/// Coins for the first word in a new region.
const _regionCoins = 15;

/// Opens an island's card over the climb, which stays bright behind it.
Future<void> showIslandCard(BuildContext context, Widget card) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x2E000000),
      elevation: 0,
      builder: (context) => SheetBars(
        child: SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
            decoration: BoxDecoration(
              color: WColors.card,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusHero),
            ),
            clipBehavior: Clip.antiAlias,
            child: _FitOrScroll(
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 10, 14), child: card),
            ),
          ),
        ),
      ),
    );

/// Scrolls only when very large text needs it. Otherwise a swipe down anywhere
/// belongs to the card, and closes it.
class _FitOrScroll extends StatefulWidget {
  const _FitOrScroll({required this.child});

  final Widget child;

  @override
  State<_FitOrScroll> createState() => _FitOrScrollState();
}

class _FitOrScrollState extends State<_FitOrScroll> {
  bool _tall = false;

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          final tall = n.metrics.maxScrollExtent > 0;
          if (tall != _tall) setState(() => _tall = tall);
          return false;
        },
        child: SingleChildScrollView(
          physics: _tall ? null : const NeverScrollableScrollPhysics(),
          child: widget.child,
        ),
      );
}

class _Head extends StatelessWidget {
  const _Head(this.title, {this.chip, this.done = false});

  final String title;
  final String? chip;
  final bool done;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title, maxLines: 1, style: WText.heading),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (chip case final chip?)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: done ? WColors.sun : WColors.white,
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(chip, style: WText.buttonSmall.copyWith(color: WColors.ink)),
          ),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          height: 48,
          child: ChunkyIconButton(
            key: const ValueKey('island-close'),
            icon: Icons.close,
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ]);
}

class IslandSheet extends ConsumerStatefulWidget {
  const IslandSheet({super.key, required this.stop, required this.stops, required this.found, required this.onBuild});

  final RegionStop stop;

  /// Every region and what was found, for the Lore Book.
  final List<RegionStop> stops;
  final Set<String> found;
  final void Function(Band band) onBuild;

  @override
  ConsumerState<IslandSheet> createState() => _IslandSheetState();
}

class _IslandSheetState extends ConsumerState<IslandSheet> {
  // The first one still to build.
  late MagicWordDef _picked = widget.stop.buildings
      .firstWhere((d) => !widget.stop.isBuilt(d), orElse: () => widget.stop.buildings.first);

  @override
  Widget build(BuildContext context) {
    final stop = widget.stop, n = stop.buildings.length;
    final open = stop.state == StopState.here || stop.state == StopState.done;
    final done = stop.state == StopState.done;
    return Column(
      key: ValueKey('stop-${stop.band.name}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(stop.band.displayName,
            chip: !open ? null : (done ? 'All built!' : '${stop.built.length} of $n'), done: done),
        if (open && !done) Text('Build all $n for $regionDoneCoins coins.', style: WText.label),
        const SizedBox(height: 8),
        if (open) ...[
          Row(children: [
            for (final d in stop.buildings)
              Expanded(
                child: _BuildingTile(
                  def: d,
                  built: stop.isBuilt(d),
                  picked: d == _picked,
                  onTap: () => setState(() => _picked = d),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          _Picked(
            def: _picked,
            built: stop.isBuilt(_picked),
            onBuild: () => widget.onBuild(stop.band),
            onMeaning: () => showVillageSheet<void>(
                context,
                MeaningCard(
                    word: _picked.word, loadDefinition: ref.read(definitionServiceProvider).getDefinition)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            if (stop.villagersTotal > 0)
              _Count(
                key: ValueKey('villagers-${stop.band.name}'),
                icon: Icons.people,
                name: 'Villagers',
                found: stop.villagersFound,
                total: stop.villagersTotal,
              ),
            if (stop.findsTotal > 0)
              _Count(
                key: ValueKey('finds-${stop.band.name}'),
                icon: Icons.diamond_outlined,
                name: 'Treasures and shrines',
                found: stop.findsFound,
                total: stop.findsTotal,
              ),
            Expanded(
              child: _LoreButton(
                pages: kLoreTablets.where((t) => widget.found.contains(t.id)).length,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => LoreBookScreen(stops: widget.stops, found: widget.found))),
              ),
            ),
          ]),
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
          _Head('The Great Lantern'),
          SizedBox(height: 4),
          Text('It waits on the North Peak. Light every pane with your family.', style: WText.body),
        ],
      );
}

/// A building's picture, or its grey shape until it is built.
class _BuildingTile extends StatelessWidget {
  const _BuildingTile({required this.def, required this.built, required this.picked, required this.onTap});

  final MagicWordDef def;
  final bool built, picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = Color(0xFFB9AE9C);
    return Semantics(
      button: true,
      selected: picked,
      label: built ? '${def.displayName}, built' : 'Not built. ${def.word.length} letters. ${def.clue}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('b-${def.word}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              height: 66,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: picked ? WColors.sun : WColors.white,
                border: Border.all(
                    color: picked ? WColors.ink : WColors.boardCell, width: picked ? WSize.outline : WSize.outlineSmall),
                borderRadius: BorderRadius.circular(14),
              ),
              child: BuildingPicture(def.word,
                  silhouette: built ? null : shape,
                  fallback: Center(child: Icon(def.icon, color: built ? WColors.ink : shape, size: 30))),
            ),
            if (built)
              const Positioned(
                right: -3,
                top: -5,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: WColors.grass, shape: BoxShape.circle),
                  child: Padding(padding: EdgeInsets.all(2), child: Icon(Icons.check_rounded, size: 17, color: WColors.white)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// About the picked building: its word in tiles, or a box for each letter, what
/// it is, and Build.
class _Picked extends StatelessWidget {
  const _Picked({required this.def, required this.built, required this.onBuild, required this.onMeaning});

  final MagicWordDef def;
  final bool built;
  final VoidCallback onBuild, onMeaning;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: ConstrainedBox(
            // The same height for short and long ones, so nothing jumps about.
            constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(74) + 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (built)
                Wrap(spacing: 2, children: [
                  for (final ch in def.word.split(''))
                    SizedBox(width: 28, height: 28, child: LetterTile(letter: ch, fontSize: 18)),
                ])
              else
                _LetterBoxes(def.word.length),
              const SizedBox(height: 5),
              Text(def.clue, style: WText.body.copyWith(fontSize: 17, height: 1.2)),
              if (def.hasAbility) Text(def.description, style: WText.label.copyWith(height: 1.2)),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        if (built)
          ChunkyButton(
              key: ValueKey('meaning-${def.word}'),
              label: 'Meaning',
              kind: ChunkyKind.secondary,
              size: ChunkySize.small,
              onPressed: onMeaning)
        else
          ChunkyButton(key: ValueKey('build-${def.word}'), label: 'Build', size: ChunkySize.small, onPressed: onBuild),
      ]);
}

/// How many were found: a picture and a count.
class _Count extends StatelessWidget {
  const _Count({super.key, required this.icon, required this.name, required this.found, required this.total});

  final IconData icon;
  final String name;
  final int found, total;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$name: $found of $total found',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Row(children: [
            Icon(icon, size: 22, color: found >= total ? WColors.grass : WColors.ink),
            const SizedBox(width: 4),
            Text('$found/$total', style: WText.buttonSmall.copyWith(color: WColors.ink)),
          ]),
        ),
      );
}

class _LoreButton extends StatelessWidget {
  const _LoreButton({required this.pages, required this.onTap});

  final int pages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Lore Book: $pages of ${kLoreTablets.length} riddle pages',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('journey-lore'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.menu_book_rounded, color: WColors.ink, size: 22),
                const SizedBox(width: 6),
                Text('Lore Book $pages/${kLoreTablets.length}', style: WText.buttonSmall.copyWith(color: WColors.ink)),
                const Icon(Icons.chevron_right_rounded, color: WColors.ink),
              ]),
            ),
          ),
        ),
      );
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
