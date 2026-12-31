import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart' show BuildingPicture;
import '../ui/chunky_card.dart';
import '../village/magic_word.dart';
import 'carnival.dart';
import 'fair_homes.dart';
import '../ui/tokens.dart';
import '../ui/sheet_bars.dart';

// The carnival's page: the raft up close, today's prizes, any older game still
// going on, and a card for each game (kOpenFairGames).

class FairIsland extends StatelessWidget {
  const FairIsland({
    super.key,
    required this.cards,
    required this.prizesUsed,
    required this.prizesPerDay,
    required this.onGame,
    this.going = const [],
  });

  final List<FairCard> cards;
  final int prizesUsed;
  final int prizesPerDay;

  /// A tap on the raft itself: its tower or its tent.
  final ValueChanged<FairGame> onGame;

  /// Older games and bottles going on, above the cards.
  final List<Widget> going;

  @override
  Widget build(BuildContext context) {
    final tiles = _roomy(context);
    // The games come first: with little room the pictures and the raft shrink.
    final tight = going.isNotEmpty || MediaQuery.sizeOf(context).height < 700;
    return CarnivalSea(
      horizon: 0.3,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => Column(children: [
            // (Room for the page's own bar.)
            const SizedBox(height: 76),
            Expanded(
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap1),
                child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 320), child: RaftUpClose(onGame: onGame)),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.max(box.maxHeight * 0.72, box.maxHeight - 76 - 96)),
              child: SingleChildScrollView(
                key: const ValueKey('fair-scroll'),
                padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ...going,
                  // Two by two, so all of them are on the screen; big text
                  // gets a row each.
                  for (var i = 0; i < cards.length; i += tiles ? 2 : 1) ...[
                    if (i > 0) const SizedBox(height: WSize.gap2),
                    if (!tiles)
                      cards[i]._sized(tight)
                    else
                      IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(child: cards[i]._sized(tight)),
                          const SizedBox(width: WSize.gap2),
                          Expanded(child: i + 1 < cards.length ? cards[i + 1]._sized(tight) : const SizedBox()),
                        ]),
                      ),
                  ],
                  const SizedBox(height: WSize.gap2),
                  _Tickets(used: prizesUsed, total: prizesPerDay),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Room for the games as picture tiles, two by two.
bool _roomy(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) < 1.4;

/// One game: a big picture, its name, what you do in it, and Play, or a gold
/// "Your turn!" when something waits for you.
class FairCard extends StatelessWidget {
  const FairCard({
    super.key,
    required this.id,
    required this.title,
    required this.line,
    this.picture = '',
    this.art,
    required this.color,
    required this.onPlay,
    required this.onTap,
    this.button = 'Play',
    this.waiting = 0,
    this.tight = false,
  });

  /// Short id for keys: tug, skelter...
  final String id;
  final String title;
  final String line;

  /// A picture's asset.
  final String picture;

  /// Or a drawn one, in its place.
  final Widget? art;
  final Color color;
  final String button;
  final int waiting;

  /// Little room: a smaller picture.
  final bool tight;

  FairCard _sized(bool tight) => FairCard(
      key: key, id: id, title: title, line: line, picture: picture, art: art, color: color, button: button,
      waiting: waiting, tight: tight, onPlay: onPlay, onTap: onTap);
  final VoidCallback onPlay;

  /// A tap anywhere else on it.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final yours = waiting > 0;
    final name = Text(title, style: WText.heading.copyWith(fontSize: 21));
    final what = Text(line, style: WText.body.copyWith(fontSize: 16, height: 1.2));
    final play = GestureDetector(
      key: ValueKey('fair-play-$id'),
      onTap: onPlay,
      child: Container(
      key: ValueKey(yours ? 'fair-waiting-$id' : 'fair-label-$id'),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: yours ? WColors.sun : (button == 'Look' ? WColors.card : WColors.grass),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Text(
        yours ? 'Your turn!' : button,
        maxLines: 1,
        style: WText.button.copyWith(fontSize: 18, color: yours || button == 'Look' ? WColors.ink : Colors.white),
      ),
    ));
    final big = _roomy(context);
    return Semantics(
      button: true,
      label: '$title. $line ${yours ? 'Your turn!' : button}',
      excludeSemantics: true,
      onTap: onPlay,
      child: ChunkyCard(
        key: ValueKey('fair-card-$id'),
        onTap: onTap,
        padding: big ? const EdgeInsets.all(9) : const EdgeInsets.all(14),
        child: big
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    height: tight ? 70 : 96,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
                    child: art == null
                        ? Image.asset(picture, fit: BoxFit.contain, cacheHeight: 320)
                        : FittedBox(child: art),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: name),
                  Expanded(child: what),
                  const SizedBox(height: 7),
                  play,
                ])
              : Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, what])),
                  const SizedBox(width: WSize.gap2),
                  play,
                ]),
      ),
    );
  }
}

/// How many more games win coins today, with a ticket for each.
class _Tickets extends StatelessWidget {
  const _Tickets({required this.used, required this.total});
  final int used;
  final int total;

  @override
  Widget build(BuildContext context) {
    final left = (total - used).clamp(0, total);
    return Semantics(
      label: left == 0 ? 'No more coins today. Play for fun!' : '$left more ${left == 1 ? 'game wins' : 'games win'} coins today',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('fair-tickets'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.88),
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(
              switch (left) {
                0 => 'No more coins today. Play for fun!',
                1 => '1 more game wins coins today',
                _ => 'Your next $left games win coins',
              },
              textAlign: TextAlign.center,
              style: WText.label.copyWith(color: WColors.ink),
            ),
          ),
          for (var i = 0; i < left; i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 8 : 3),
              child: const Icon(Icons.confirmation_number_rounded, size: 24, color: Color(0xFFFFB300)),
            ),
        ]),
      ),
    );
  }
}

/// One game's sheet: a short how-to, the prize line, then the game's own
/// buttons (the same for every game).
class FairGameSheet extends StatefulWidget {
  const FairGameSheet({
    super.key,
    required this.title,
    required this.howTo,
    required this.prize,
    required this.status,
    required this.actions,
    this.foot,
    this.home,
    this.howToOpen = true,
  });

  /// The steps show until you have played it once; after that they wait
  /// behind the question mark.
  final bool howToOpen;

  /// spec-44 B: the game's home building and what it does for you.
  final Widget? home;

  final String title;
  final List<String> howTo;
  final String prize;

  /// Where this game stands now ("Your turn", "Today's pond is ready.").
  final String status;
  final List<Widget> actions;
  final String? foot;

  @override
  State<FairGameSheet> createState() => _FairGameSheetState();
}

class _FairGameSheetState extends State<FairGameSheet> {
  late bool _howTo = widget.howToOpen;

  @override
  Widget build(BuildContext context) {
    final s = widget;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(WSize.gap3, WSize.gap2, WSize.gap3, WSize.gap3),
        child: Column(
          key: ValueKey('fair-sheet-${s.title}'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const SizedBox(width: 48),
              Expanded(
                child: Text(s.title, style: WText.heading.copyWith(fontSize: 26), textAlign: TextAlign.center),
              ),
              IconButton(
                key: const ValueKey('fair-how-to'),
                tooltip: 'How to play',
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: WColors.ink,
                icon: Icon(_howTo ? Icons.help : Icons.help_outline),
                onPressed: () => setState(() => _howTo = !_howTo),
              ),
            ]),
            for (var i = 0; _howTo && i < s.howTo.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('${i + 1}. ${s.howTo[i]}', style: WText.body.copyWith(fontSize: 16, height: 1.25)),
              ),
            const SizedBox(height: 8),
            Text(s.status, textAlign: TextAlign.center, style: WText.bodyBold.copyWith(fontSize: 17)),
            const SizedBox(height: 4),
            Text(s.prize, textAlign: TextAlign.center, style: WText.label),
            if (s.foot != null) Text(s.foot!, textAlign: TextAlign.center, style: WText.label),
            if (s.home != null) ...[const SizedBox(height: 10), s.home!],
            const SizedBox(height: 12),
            for (final a in s.actions) ...[a, const SizedBox(height: 8)],
          ],
        ),
      ),
    );
  }
}

/// A game sheet over the island.
Future<void> showFairSheet(BuildContext context, Widget sheet) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SheetBars(child: sheet),
    );

/// spec-44 B: a game's home building: its picture and what it does for you,
/// or where to spell it.
class FairHomeLine extends ConsumerWidget {
  const FairHomeLine({super.key, required this.game, this.built});

  final FairGame game;

  /// Whether the home is built; null: read the village (and update when it
  /// has been read).
  final bool? built;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final built = this.built ?? ref.watch(fairHomesProvider).valueOrNull?.contains(game) ?? false;
    final def = magicWordFor(game.home);
    final where = def == null ? '' : ' ${whereToBuild(def.band)}';
    return ChunkyCard(
      key: ValueKey('fair-home-${game.name}'),
      color: built ? WColors.leafTint : WColors.card,
      padding: const EdgeInsets.all(10),
      child: Row(children: [
        SizedBox(
          width: 44,
          height: 44,
          child: Opacity(
            opacity: built ? 1 : 0.5,
            child: BuildingPicture(game.home, fallback: Icon(def?.icon ?? Icons.home_rounded, color: WColors.ink)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            built ? game.helpLine : 'Spell ${game.home}$where for extra help in this game.',
            style: WText.body.copyWith(fontSize: 15, height: 1.25),
          ),
        ),
      ]),
    );
  }
}
