import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart' show BuildingPicture;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../village/magic_word.dart';
import 'fair_homes.dart';
import '../ui/tokens.dart';
import '../ui/sheet_bars.dart';

// The Letter Fair's page: the fair picture, today's prizes, the games going on,
// and a card for each game (kOpenFairGames). A card tells how its game works;
// its button plays.

const kFairPicture = 'assets/fair/fair.jpg';
const double _pictureW = 780, _pictureH = 1688;

/// The picture's placement for a box: filled to the box when it nearly fits
/// (a phone), otherwise whole and centred.
Rect islandRect(Size box) {
  final byHeight = box.height / _pictureH;
  final byWidth = box.width / _pictureW;
  final cover = byWidth > byHeight ? byWidth : byHeight;
  // Cover when it crops no more than about a sixth of the height.
  final scale = (_pictureH * cover <= box.height * 1.18) ? cover : byHeight;
  final w = _pictureW * scale, h = _pictureH * scale;
  return Rect.fromLTWH((box.width - w) / 2, 0, w, h);
}

class FairIsland extends StatelessWidget {
  const FairIsland({
    super.key,
    required this.cards,
    required this.prizesUsed,
    required this.prizesPerDay,
    this.going = const [],
  });

  final List<Widget> cards;
  final int prizesUsed;
  final int prizesPerDay;

  /// Games and bottles going on, above the cards.
  final List<Widget> going;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final box = Size(c.maxWidth, c.maxHeight);
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF4AA8E0)),
          Positioned.fromRect(
            rect: islandRect(box),
            child: Image.asset(kFairPicture, fit: BoxFit.fill, excludeFromSemantics: true),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.height * 0.72),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, 12),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _Tickets(used: prizesUsed, total: prizesPerDay),
                    const SizedBox(height: WSize.gap2),
                    ...going,
                    for (final (i, card) in cards.indexed) ...[
                      if (i > 0) const SizedBox(height: WSize.gap2),
                      card,
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// One game: its picture, name and where it stands, a red number when
/// something waits, and Play. A tap elsewhere on it tells how it works.
class FairCard extends StatelessWidget {
  const FairCard({
    super.key,
    required this.id,
    required this.title,
    required this.line,
    required this.picture,
    required this.color,
    required this.onPlay,
    required this.onTap,
    this.button = 'Play',
    this.waiting = 0,
  });

  /// Short id for keys: tug, skelter...
  final String id;
  final String title;
  final String line;

  /// A picture's name in assets/fair/pictures.
  final String picture;
  final Color color;
  final String button;
  final int waiting;
  final VoidCallback onPlay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Big text needs the picture's room.
    final roomy = MediaQuery.textScalerOf(context).scale(1) < 1.4;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ChunkyCard(
          key: ValueKey('fair-card-$id'),
          onTap: onTap,
          child: Row(children: [
            if (roomy) ...[
              Container(
                width: 64,
                height: 64,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
                child: Image.asset('assets/fair/pictures/$picture.png', excludeFromSemantics: true),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: WText.heading.copyWith(fontSize: 22)),
                Text(line, style: WText.body.copyWith(fontSize: 16, height: 1.2)),
              ]),
            ),
            const SizedBox(width: WSize.gap2),
            ChunkyButton(
              key: ValueKey('fair-play-$id'),
              label: button,
              size: ChunkySize.small,
              kind: button == 'Look' ? ChunkyKind.secondary : ChunkyKind.primary,
              onPressed: onPlay,
            ),
          ]),
        ),
        if (waiting > 0)
          Positioned(
            right: -6,
            top: -8,
            child: Semantics(
              label: '$waiting waiting',
              excludeSemantics: true,
              child: Container(
                key: ValueKey('fair-waiting-$id'),
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WColors.brick,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(waiting > 9 ? '9+' : '$waiting',
                    textScaler: TextScaler.noScaling,
                    style: WText.label.copyWith(color: Colors.white, fontSize: 14, height: 1)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Today's prizes: three ticket stubs, filled in as games are finished.
class _Tickets extends StatelessWidget {
  const _Tickets({required this.used, required this.total});
  final int used;
  final int total;

  @override
  Widget build(BuildContext context) {
    final left = (total - used).clamp(0, total);
    return Semantics(
      label: left == 0 ? 'No prizes left today' : '$left of $total prizes left today',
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
          Text('Prizes today', style: WText.label.copyWith(color: WColors.ink)),
          const SizedBox(width: 8),
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.confirmation_number_rounded,
                size: 26,
                color: i < used ? WColors.ink.withOpacity(0.25) : const Color(0xFFFFB300),
              ),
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
