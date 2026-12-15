import 'package:flutter/material.dart';

import '../journey/journey.dart';
import '../lore/lore_data.dart';
import '../story/opening_story.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../tips/first_tips.dart';

/// The Lore Book (spec-36): the story so far. Each region shows its Keeper's
/// line once you have been there, and its two riddle stones: the page when
/// found, the riddle while you are looking, "?" before you arrive.
class LoreBookScreen extends StatelessWidget {
  const LoreBookScreen({super.key, required this.stops, required this.found});

  final List<RegionStop> stops;
  final Set<String> found;

  bool _open(int reach) => reach < stops.length && (stops[reach].state == StopState.here || stops[reach].state == StopState.done);

  @override
  Widget build(BuildContext context) => FirstTipOnOpen(tip: FirstTip.loreBook, child: _page(context));

  Widget _page(BuildContext context) {
    return WordlerScaffold(
      title: 'Lore Book',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.gap3, WSize.gap2, WSize.gap3, 32),
        children: [
          Text(kStoryIntro, style: WText.body),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(
            key: const ValueKey('lore-replay-story'),
            label: 'Watch the story',
            icon: Icons.play_arrow_rounded,
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => OpeningStory.open(context),
          ),
          const SizedBox(height: WSize.gap3),
          Container(
            key: const ValueKey('lore-homes'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WColors.sunTint,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusCard),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('The villagers\' homes', style: WText.bodyBold),
                SizedBox(height: 4),
                Text(kHomesLore, style: WText.body),
              ],
            ),
          ),
          const SizedBox(height: WSize.gap2),
          for (var r = 0; r < kKeepers.length; r++) ...[
            _RegionPage(reach: r, open: r == 7 ? false : _open(r), found: found),
            const SizedBox(height: WSize.gap2),
          ],
        ],
      ),
    );
  }
}

class _RegionPage extends StatelessWidget {
  const _RegionPage({required this.reach, required this.open, required this.found});
  final int reach;
  final bool open;
  final Set<String> found;

  @override
  Widget build(BuildContext context) {
    final keeper = kKeepers[reach];
    return Container(
      key: ValueKey('lore-region-$reach'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Chapter ${chapterOf(reach)} · ${keeper.region}', style: WText.label),
          const SizedBox(height: 4),
          if (open) ...[
            Text('"${keeper.line}"', style: WText.bodyBold),
            Text('- ${keeper.name}', style: WText.label),
          ] else
            const Text('?', style: WText.heading),
          for (final t in loreTabletsOf(reach)) ...[
            const SizedBox(height: 10),
            if (found.contains(t.id))
              Text('${t.answer}: ${t.page}', key: ValueKey('lore-page-${t.id}'), style: WText.body)
            else
              Text(open ? 'Riddle stone: ${t.riddle}' : 'A riddle stone waits here.',
                  key: ValueKey('lore-riddle-${t.id}'), style: WText.label),
          ],
        ],
      ),
    );
  }
}
