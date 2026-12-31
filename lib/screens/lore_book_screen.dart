import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../journey/journey.dart';
import '../lore/lore_data.dart';
import '../story/chapter_movies.dart';
import '../story/opening_story.dart';
import '../story/story_progress.dart';
import '../tips/first_tips.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

/// The Lore Book (spec-36, spec-49): the story so far, as movies to watch
/// again. Under each one are the two riddle stones of its region: what they
/// said once found, the riddle while you are looking. Only the next chapter
/// you haven't reached shows, as a "?".
class LoreBookScreen extends ConsumerWidget {
  const LoreBookScreen({super.key, required this.stops, required this.found});

  final List<RegionStop> stops;
  final Set<String> found;

  /// How far you have come, without a gap: the clouds can stand open for the
  /// whole family long before you get there, and the story keeps its order.
  int get _open => stops.takeWhile((s) => s.state == StopState.here || s.state == StopState.done).length;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FirstTipOnOpen(tip: FirstTip.loreBook, child: _page(context, ref));

  Widget _page(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(storyProgressProvider).seen;
    final open = [for (var i = 0; i < kStoryChapters.length; i++) if (seen.contains(i) || i < math.min(_open, kEndingChapter)) i];
    final locked = [for (var i = 0; i < kStoryChapters.length; i++) if (!open.contains(i)) i];
    return WordlerScaffold(
      title: 'Lore Book',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.gap3, WSize.gap2, WSize.gap3, 32),
        children: [
          _Movie(
            key: const ValueKey('lore-replay-story'),
            still: 0,
            label: 'The beginning',
            name: 'The day the words left',
            onPlay: (_) => OpeningStory.open(context),
          ),
          for (final i in open)
            _Movie(
              key: ValueKey('lore-movie-$i'),
              still: i + 1,
              label: i == kEndingChapter ? 'The end' : 'Chapter ${i + 1}',
              name: kStoryChapters[i].name,
              isNew: !seen.contains(i),
              onPlay: (from) => tellChapter(context, ref, i, from: from),
              stones: [
                for (final t in loreTabletsOf(i))
                  if (found.contains(t.id))
                    Text('${t.answer}: ${t.page}', key: ValueKey('lore-page-${t.id}'), style: WText.body)
                  else
                    Text('Riddle stone: ${t.riddle}', key: ValueKey('lore-riddle-${t.id}'), style: WText.label),
              ],
            ),
          if (locked.isNotEmpty) _Locked(next: locked.first),
        ],
      ),
    );
  }
}

class _Movie extends StatelessWidget {
  const _Movie({super.key, required this.still, required this.label, required this.name, required this.onPlay, this.isNew = false, this.stones = const []});

  final int still;
  final String label, name;
  final bool isNew;
  final List<Widget> stones;

  /// Told where the picture is, so the movie opens out of it.
  final void Function(Offset? from) onPlay;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: WSize.gap2),
        child: ChunkyCard(
          padding: const EdgeInsets.all(10),
          onTap: () {
            final box = context.findRenderObject();
            onPlay(box is RenderBox && box.hasSize ? box.localToGlobal(const Offset(70, 62)) : null);
          },
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(alignment: Alignment.center, children: [
                  Image.asset('assets/story/still_$still.webp', width: 125, height: 100, fit: BoxFit.cover, cacheWidth: 375, excludeFromSemantics: true),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: WColors.white.withOpacity(.92), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, size: 32, color: WColors.ink),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(isNew ? '$label · New' : label, style: WText.label),
                  Text(name, style: WText.heading.copyWith(fontSize: 21)),
                ]),
              ),
            ]),
            for (final s in stones) Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 0), child: s),
          ]),
        ),
      );
}

// What comes next is a surprise.
class _Locked extends StatelessWidget {
  const _Locked({required this.next});
  final int next;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          Container(
            width: 125,
            height: 100,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: WColors.ink.withOpacity(.14), borderRadius: BorderRadius.circular(12)),
            child: const Text('?', style: WText.title),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              next == kEndingChapter
                  ? 'Light the Great Lantern to see how it ends.'
                  : 'Reach ${kStoryChapters[next].place.replaceFirst('The ', 'the ')} to see what happens next.',
              style: WText.body,
            ),
          ),
        ]),
      );
}
