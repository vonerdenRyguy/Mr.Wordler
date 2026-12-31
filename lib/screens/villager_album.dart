import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band, kLanternCol, kLanternRow;
import '../sound/sound_service.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../village/block_homes.dart' show HomeKind;
import '../village/magic_word.dart' show whereToBuild;
import '../villagers/families.dart';
import '../villagers/town_story.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart';
import '../villagers/word_asks.dart';
import '../ui/ambient_loop.dart';
import 'homes_screens.dart';
import 'villager_figure.dart';
import 'villagers_screens.dart' show StoryCard, VillagerHomes, VillagerHost, VillagerHelp, WantCard;

// Your villagers (spec-35, on shelves since 2026-12-24): everyone you have met
// stands on a wooden shelf with their name and hearts. Whoever wants something
// waves and says so. The empty places are those still hiding, and where.

class VillagerAlbumPage extends ConsumerStatefulWidget {
  const VillagerAlbumPage({super.key, required this.host});

  final VillagerHost host;

  @override
  ConsumerState<VillagerAlbumPage> createState() => _VillagerAlbumPageState();
}

class _VillagerAlbumPageState extends ConsumerState<VillagerAlbumPage> with SingleTickerProviderStateMixin, AmbientLoop, CloseUpArt {
  @override
  Duration get loopTime => Duration(seconds: kFigureClock.round());

  @override
  void initState() {
    super.initState();
    GlobeArt.whenLoaded(() {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final asks = ref.watch(openAsksProvider);
    watchMotion();
    return ValueListenableBuilder<VillagerBook>(
      valueListenable: host.villagerBook,
      builder: (context, book, _) {
        final slots = host.islandMap.villagers;
        // Those who want something first, then everyone met, then the hidden.
        bool wants(Villager v) => asks.containsKey(v.id) || v.wish != null;
        final met = [...book.villagers]..sort((a, b) {
            int rank(Villager v) => asks.containsKey(v.id) ? 0 : (v.wish != null ? 1 : isKid(v.id) ? 3 : 2);
            final r = rank(a).compareTo(rank(b));
            return r != 0 ? r : a.id.compareTo(b.id);
          });
        // The nearest to the shore first: those can be reached soonest.
        double far(int cell) => math.sqrt(math.pow(cell ~/ host.islandMap.boardWidth - kLanternRow, 2) + math.pow(cell % host.islandMap.boardWidth - kLanternCol, 2));
        final hidden = [for (final s in slots) if (book.byId(s.id) == null) s]
          ..sort((a, b) => book.isPacking(a.id) != book.isPacking(b.id)
              ? (book.isPacking(a.id) ? -1 : 1)
              : far(b.cell).compareTo(far(a.cell)));
        final places = <Widget>[
          for (final v in met)
            _Met(
              villager: v,
              clock: loop,
              says: asks.containsKey(v.id) ? 'Help me!' : (wants(v) ? 'I have a wish!' : null),
              ask: asks[v.id],
              onTap: () => host.openVillagerCard(v.id),
            ),
          for (final s in hidden)
            _Hidden(
              id: s.id,
              hint: whereToBuild(host.islandMap.bandAtIndex(s.cell)),
              packing: book.isPacking(s.id),
            ),
        ];
        return WordlerScaffold(
          title: 'Your villagers',
          behind: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFA9DCF6), Color(0xFFFDECCF)],
                stops: [0, .6],
              ),
            ),
            child: SizedBox.expand(),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, WSize.screenPadding),
            children: [
              Text(
                book.count == 0
                    ? 'Nobody lives here yet. Spell a word over a faint outline to bring someone home.'
                    : '${book.grownUps.length} of ${slots.length} found'
                        '${book.kids.isEmpty ? '' : ', and ${book.kids.length} little ${book.kids.length == 1 ? 'one' : 'ones'}'}. Tap one to say hello.',
                style: WText.body,
              ),
              if (book.story case final story?) ...[
                const SizedBox(height: WSize.gap3),
                StoryCard(book: book, story: story, faces: true),
              ],
              if (book.notes.want case final want?) ...[
                const SizedBox(height: WSize.gap3),
                WantCard(
                  book: book,
                  want: want,
                  onBuild: switch (host) {
                    final VillagerHelp help => () {
                        Navigator.of(context).pop();
                        help.buildHouse();
                      },
                    _ => null,
                  },
                ),
              ],
              for (var i = 0; i < places.length; i += 3) _Shelf(places.skip(i).take(3).toList()),
              if (host case final VillagerHomes homes) ...[
                const SizedBox(height: WSize.gap5),
                ChunkyCard(
                  key: const ValueKey('album-homes'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => HomesPage(reached: homes.homesSoFar))),
                  child: Row(children: [
                    const SizedBox(
                        width: 52, height: 52, child: HomePicture(kind: HomeKind.cottage, band: Band.sunnyShore)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Villager homes', style: WText.button),
                        Text('${homes.homesSoFar.where((n) => n > 0).length} of ${HomeKind.values.length} kinds grown',
                            style: WText.label),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: WColors.ink),
                  ]),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// How tall a villager stands on a shelf, with room over them for what they say.
const _tall = 84.0, _room = 142.0;

/// Up to three places on a plank; what is written under them hangs below it.
class _Shelf extends StatelessWidget {
  const _Shelf(this.places);

  final List<Widget> places;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: _room - 4,
          child: Container(
            height: 16,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC08A52), WColors.wood]),
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < 3; i++) Expanded(child: i < places.length ? places[i] : const SizedBox()),
        ]),
      ]);
}

class _NameTag extends StatelessWidget {
  const _NameTag(this.text, {this.gold = false});

  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: gold ? WColors.sun : WColors.card,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.ink)),
        ),
      );
}

class _Met extends StatelessWidget {
  const _Met({required this.villager, required this.clock, this.says, this.ask, required this.onTap});

  final Villager villager;
  final Animation<double> clock;

  /// What they call out, and the building where they wait for a hand.
  final String? says, ask;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = villager;
    return Semantics(
      button: true,
      label: '${v.name}, ${isKid(v.id) ? 'a child' : '${v.hearts} of 5 hearts'}${v.bestFriend ? ', best friend' : ''}'
          '${ask != null ? ', waiting at the $ask' : (says != null ? ', has a wish' : '')}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('album-${v.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: Column(children: [
          SizedBox(
            height: _room,
            child: Stack(alignment: Alignment.bottomCenter, children: [
              VillagerFigure(id: v.id, best: v.bestFriend, height: _tall, clock: clock, wave: says != null),
              if (says case final text?)
                Positioned(
                  top: 8,
                  left: 2,
                  right: 2,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: ask != null ? WColors.sun : WColors.white,
                        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text, maxLines: 1, style: WText.buttonSmall.copyWith(fontSize: 15, color: WColors.ink)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: _NameTag(v.name, gold: v.bestFriend)),
          const SizedBox(height: 4),
          if (!isKid(v.id)) Hearts(filled: v.hearts, part: v.filling, size: 14),
        ]),
      ),
    );
  }
}

/// Somebody still hiding: their shape, and where to look.
class _Hidden extends StatelessWidget {
  const _Hidden({required this.id, required this.hint, this.packing = false});

  final String id, hint;

  /// Found already: they come tomorrow.
  final bool packing;

  @override
  Widget build(BuildContext context) => Semantics(
        label: packing ? 'Packing a bag. They move in soon.' : 'Not met yet. Somewhere $hint.',
        excludeSemantics: true,
        child: Column(key: ValueKey('hidden-$id'), children: [
          SizedBox(
            height: _room,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(Color(0x553B2A1E), BlendMode.srcIn),
                child: VillagerFigure(id: id, height: _tall),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Opacity(opacity: packing ? 1 : .75, child: _NameTag(packing ? 'Packing' : 'Not met yet', gold: packing))),
          const SizedBox(height: 3),
          Text(packing ? 'Moves in soon' : '${hint[0].toUpperCase()}${hint.substring(1)}', textAlign: TextAlign.center, style: WText.label),
        ]),
      );
}
