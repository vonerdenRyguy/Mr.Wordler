import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../journey/journey.dart';
import '../lore/lore_data.dart';
import 'lore_book_screen.dart';
import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/globe_painter.dart' show reachFromFog;
import '../letterra/town_layer.dart';
import '../online/family_online_controller.dart';
import '../online/planet_state.dart' show kCloudsTestOpen;
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../dictionary/definition_service.dart';
import '../village/magic_word.dart';
import '../village/village_cards.dart' show MeaningCard, showVillageSheet;
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../tips/first_tips.dart';

// spec-34: The Journey. The climb from the Shore to the Peak, one stop per
// region, each with its own checklist. What is further up shows as
// silhouettes, so you can see what is to come.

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
    discoveredWords: save.discoveredWords,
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

class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key, this.save});

  /// A save to show (tests); otherwise the stored village is loaded.
  final VillageSaveData? save;

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  VillageSaveData? _save;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    GlobeArt.load().then((_) {
      if (mounted) setState(() {});
    });
    if (widget.save != null) {
      _save = widget.save;
      _loaded = true;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final raw = await VillageSaveController().load();
    if (!mounted) return;
    setState(() {
      _save = raw == null ? null : migrateVillageSave(raw, rackSize: 10, planetSlot: raw.planetSlot ?? 0);
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) => FirstTipOnOpen(tip: FirstTip.journey, child: _page(context));

  Widget _page(BuildContext context) {
    final level = ref.watch(settingsProvider).wordLevel;
    final online = ref.watch(familyOnlineProvider);
    final save = _save;
    final cloudsOpen = save != null && (save.wallSeen || kCloudsTestOpen || (online.planet?.wallOpen ?? false));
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
    final goal = nextGoal(stops);
    return WordlerScaffold(
      title: 'The Journey',
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(WSize.gap3, WSize.gap2, WSize.gap3, 32),
              children: [
                if (goal != null) _GoalCard(goal: goal),
                const SizedBox(height: WSize.gap2),
                _JobsCard(jobs: jobBuildings(stops)),
                const SizedBox(height: WSize.gap2),
                _LoreCard(
                  pages: kLoreTablets.where((t) => (save?.foundSpecials ?? const <String>{}).contains(t.id)).length,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => LoreBookScreen(stops: stops, found: save?.foundSpecials ?? const <String>{}),
                  )),
                ),
                const SizedBox(height: WSize.gap3),
                for (var i = 0; i < stops.length; i++)
                  _StopRow(stop: stops[i], first: i == 0, isCurrent: _isCurrent(stops, i), onMeaning: _showMeaning),
                const _PeakRow(),
              ],
            ),
    );
  }

  // A built building: what its word means.
  void _showMeaning(String word) {
    showVillageSheet<void>(
        context, MeaningCard(word: word, loadDefinition: ref.read(definitionServiceProvider).getDefinition));
  }

  /// The furthest open region: the one you are climbing now.
  bool _isCurrent(List<RegionStop> stops, int i) {
    var last = -1;
    for (var k = 0; k < stops.length; k++) {
      if (stops[k].state == StopState.here || stops[k].state == StopState.done) last = k;
    }
    return i == last;
  }
}

class _LoreCard extends StatelessWidget {
  const _LoreCard({required this.pages, required this.onTap});
  final int pages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('journey-lore'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: WColors.card,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
          boxShadow: wLip(4),
        ),
        child: Row(
          children: [
            const Icon(Icons.menu_book_rounded, color: WColors.ink, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text('Lore Book: $pages of ${kLoreTablets.length} riddle pages', style: WText.bodyBold)),
            const Icon(Icons.chevron_right_rounded, color: WColors.ink),
          ],
        ),
      ),
    );
  }
}

/// The buildings that do something: built, or where to spell them.
class _JobsCard extends StatelessWidget {
  const _JobsCard({required this.jobs});
  final List<({MagicWordDef def, bool built, bool reached})> jobs;

  @override
  Widget build(BuildContext context) {
    final built = jobs.where((j) => j.built).length;
    final todo = [...jobs.where((j) => !j.built && j.reached), ...jobs.where((j) => !j.built && !j.reached)];
    final next = todo.take(3).toList(), more = todo.length - next.length;
    return Container(
      key: const ValueKey('journey-jobs'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusCard),
        boxShadow: wLip(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Expanded(child: Text('Buildings that do things', style: WText.heading)),
            Text('$built of ${jobs.length}', style: WText.bodyBold),
          ]),
          const SizedBox(height: WSize.gap1),
          // The ones built, small; then the next few to build (reached
          // regions first), so the card stays short as the list grows.
          if (built > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final j in jobs.where((j) => j.built))
                  Tooltip(
                    message: j.def.word,
                    child: Container(
                      key: ValueKey('job-built-${j.def.word}'),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: j.def.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: WColors.ink, width: 2),
                      ),
                      child: Icon(j.def.icon, color: WColors.ink, size: 18),
                    ),
                  ),
              ]),
            ),
          for (final j in next)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: j.built ? j.def.color : WColors.boardCell,
                      shape: BoxShape.circle,
                      border: Border.all(color: WColors.ink, width: 2),
                    ),
                    child: Icon(j.built ? Icons.check_rounded : j.def.icon, color: WColors.ink, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (j.built || j.reached)
                          Text(j.def.word, style: WText.bodyBold)
                        else ...[
                          Text('A${regionBuildingName(j.def.band).substring(1)}', style: WText.bodyBold),
                          const SizedBox(height: 4),
                          _LetterBoxes(j.def.word.length),
                        ],
                        Text(
                          j.built ? j.def.description : '${j.def.description} Builds ${whereToBuild(j.def.band)}.',
                          style: WText.body.copyWith(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('...and $more more further up',
                  key: const ValueKey('job-more'), style: WText.body.copyWith(fontSize: 15, color: WColors.muted)),
            ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});
  final JourneyGoal goal;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('journey-goal'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WColors.sun,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusCard),
        boxShadow: wLip(4),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, color: WColors.ink, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Next goal', style: WText.label),
                Text(goal.text, style: WText.bodyBold),
                if (goal.clue != null) ...[
                  const SizedBox(height: 4),
                  Text('"${goal.clue}"', key: const ValueKey('goal-clue'), style: WText.heading.copyWith(fontSize: 20)),
                ],
                if (goal.letters != null) ...[
                  const SizedBox(height: 6),
                  _LetterBoxes(goal.letters!, size: 20, color: WColors.ink),
                ],
                if (goal.gives != null) ...[
                  const SizedBox(height: 6),
                  Text('Gives you: ${goal.gives}',
                      key: const ValueKey('goal-gives'), style: WText.body.copyWith(fontSize: 15)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _stopColor(Band b) => switch (b) {
      Band.sunnyShore => const Color(0xFFF2D9A0),
      Band.meadow => const Color(0xFFB8E08A),
      Band.whisperWoods => const Color(0xFF7DBE78),
      Band.ribbonRiver => const Color(0xFF86C5E8),
      Band.ruinHills => const Color(0xFFD7BC8E),
      Band.echoMountains => const Color(0xFFB9B3C9),
      Band.cloudCap => const Color(0xFFE6EEF7),
      _ => const Color(0xFFFFF1B8),
    };

/// One stop: a node on the path and its card.
class _StopRow extends StatelessWidget {
  const _StopRow({required this.stop, required this.first, required this.isCurrent, required this.onMeaning});

  final RegionStop stop;
  final bool first;
  final bool isCurrent;
  final void Function(String word) onMeaning;

  @override
  Widget build(BuildContext context) {
    final open = stop.state == StopState.here || stop.state == StopState.done;
    final node = switch (stop.state) {
      StopState.done => const Icon(Icons.check_circle, color: WColors.grass, size: 30),
      StopState.here =>
        Icon(isCurrent ? Icons.location_on : Icons.radio_button_unchecked, color: WColors.ink, size: 30),
      StopState.next => const Icon(Icons.visibility_outlined, color: WColors.ink, size: 28),
      StopState.later => const Icon(Icons.lock_outline, color: WColors.muted, size: 26),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Expanded(
                    child: Container(
                        width: 4,
                        color: first ? Colors.transparent : (open ? WColors.ink : WColors.muted.withOpacity(0.4)))),
                node,
                Expanded(child: Container(width: 4, color: open ? WColors.ink : WColors.muted.withOpacity(0.4))),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: _StopCard(stop: stop, isCurrent: isCurrent, onMeaning: onMeaning),
            ),
          ),
        ],
      ),
    );
  }
}

class _StopCard extends StatelessWidget {
  const _StopCard({required this.stop, required this.isCurrent, required this.onMeaning});

  final RegionStop stop;
  final bool isCurrent;
  final void Function(String word) onMeaning;

  @override
  Widget build(BuildContext context) {
    final open = stop.state == StopState.here || stop.state == StopState.done;
    final tint = _stopColor(stop.band);
    final dim = stop.state == StopState.later;
    return Container(
      key: ValueKey('stop-${stop.band.name}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: open ? Color.lerp(WColors.white, tint, 0.45) : WColors.paper,
        border: Border.all(
            color: dim ? WColors.muted : WColors.ink, width: isCurrent ? WSize.outline + 1 : WSize.outlineSmall),
        borderRadius: BorderRadius.circular(WSize.radiusCard),
        boxShadow: isCurrent ? [BoxShadow(color: WColors.sun.withOpacity(0.8), blurRadius: 14)] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(stop.band.displayName,
                    style: WText.heading.copyWith(fontSize: 22, color: dim ? WColors.muted : WColors.ink)),
              ),
              if (stop.state == StopState.done)
                _Ribbon(text: 'All built!', color: WColors.sun)
              else if (open)
                Text('${stop.ticked}/${stop.total}', style: WText.button),
            ],
          ),
          if (open) ...[
            const SizedBox(height: 6),
            _Bar(value: stop.progress, done: stop.state == StopState.done),
            const SizedBox(height: 10),
            for (final d in stop.buildings) _BuildingLine(def: d, built: stop.isBuilt(d), onMeaning: onMeaning),
            const SizedBox(height: 4),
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
            for (final n in stop.foundNames)
              Padding(
                key: ValueKey('found-$n'),
                padding: const EdgeInsets.only(left: 30, top: 1),
                child: Row(children: [
                  const Icon(Icons.check, size: 16, color: WColors.grass),
                  const SizedBox(width: 4),
                  Text(n, style: WText.body.copyWith(fontSize: 15)),
                ]),
              ),
            const SizedBox(height: 4),
            Text('Words of ${stop.minLetters}+ letters clear the fog here', style: WText.label),
          ] else ...[
            const SizedBox(height: 6),
            _Skyline(stop: stop, dark: stop.state == StopState.next),
            const SizedBox(height: 6),
            Text(
              stop.state == StopState.next
                  ? '${stop.buildings.length} new buildings wait here. Spell words of ${stop.minLetters}+ letters to reach it: +$kRegionCoinsLabel coins.'
                  : 'Reach ${whereToBuild(stop.band).replaceFirst(RegExp(r'^(on|in|by) '), '')} to see ${stop.buildings.length} new buildings.',
              style: WText.body.copyWith(fontSize: 15, color: dim ? WColors.muted : WColors.ink),
            ),
          ],
        ],
      ),
    );
  }
}

const kRegionCoinsLabel = '15';

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
            color: color, border: Border.all(color: WColors.ink, width: 2), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: WText.label.copyWith(color: WColors.ink)),
      );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.done});
  final double value;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 12,
        decoration: BoxDecoration(
            color: WColors.white,
            border: Border.all(color: WColors.ink, width: 1.5),
            borderRadius: BorderRadius.circular(8)),
        alignment: Alignment.centerLeft,
        // The bar fills up when the page opens.
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduce ? value : 0, end: value.clamp(0.0, 1.0)),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, w, __) => FractionallySizedBox(
              widthFactor: w, child: Container(color: done && value >= 1 ? WColors.sun : WColors.grass)),
        ),
      ),
    );
  }
}

/// A building on the checklist: its picture (grey until built), name or boxes.
class _BuildingLine extends StatelessWidget {
  const _BuildingLine({required this.def, required this.built, required this.onMeaning});
  final MagicWordDef def;
  final bool built;
  final void Function(String word) onMeaning;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: ValueKey('b-${def.word}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: built ? () => onMeaning(def.word) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 38,
              height: 38,
              child: built
                  ? BuildingPicture(def.word, fallback: Icon(def.icon, color: def.color, size: 26))
                  // Still to build: the real picture, pale and grey, so you can
                  // see what you are looking for.
                  : Opacity(
                      opacity: 0.45,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.matrix(kGreyMatrix),
                        child: BuildingPicture(def.word, fallback: Icon(def.icon, color: WColors.muted, size: 26)),
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: built
                  ? Text(def.displayName, style: WText.bodyBold)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LetterBoxes(def.word.length),
                        Text('"${def.clue}"', style: WText.body.copyWith(fontSize: 14)),
                      ],
                    ),
            ),
            Icon(built ? Icons.check_circle : Icons.radio_button_unchecked,
                color: built ? WColors.grass : WColors.muted),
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

class _PeakRow extends StatelessWidget {
  const _PeakRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 40, child: Icon(Icons.star_rounded, color: WColors.sun, size: 32)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              key: const ValueKey('stop-peak'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1B8),
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(WSize.radiusCard),
              ),
              child: const Text(
                'The North Peak: the Great Lantern. Light every pane with your family.',
                style: WText.bodyBold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Turns a picture grey (keeps its light and dark).
const kGreyMatrix = <double>[
  0.30, 0.59, 0.11, 0, 0, //
  0.30, 0.59, 0.11, 0, 0, //
  0.30, 0.59, 0.11, 0, 0, //
  0, 0, 0, 1, 0,
];

/// One empty box per letter of a word still to spell.
class _LetterBoxes extends StatelessWidget {
  const _LetterBoxes(this.count, {this.size = 16, this.color = WColors.muted});
  final int count;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$count letters',
        child: ExcludeSemantics(
          child: Wrap(spacing: 3, runSpacing: 3, children: [
            for (var i = 0; i < count; i++)
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: WColors.white,
                  border: Border.all(color: color, width: 1.5),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ]),
        ),
      );
}
