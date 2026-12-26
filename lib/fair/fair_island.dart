import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart' show BuildingPicture;
import '../ui/chunky_card.dart';
import '../village/magic_word.dart';
import 'fair_homes.dart';
import '../ui/tokens.dart';
import '../ui/sheet_bars.dart';

// spec-37: the Letter Fair island is the menu. Every game is a place on the
// picture with a flag over it; tapping the flag opens that game's sheet.

const kFairPicture = 'assets/fair/fair.jpg';
const double _pictureW = 780, _pictureH = 1688;

/// A game's place on the picture, as fractions of the picture's size.
class IslandFlag {
  const IslandFlag({
    required this.id,
    required this.title,
    required this.fx,
    required this.fy,
    required this.color,
    required this.onTap,
    this.waiting = 0,
    this.dailyStar = false,
  });

  /// Short id for keys: bridge, tug, post, pond, skelter, balloon, bottle.
  final String id;
  final String title;
  final double fx, fy;
  final Color color;
  final VoidCallback onTap;

  /// Things waiting for you here (a red number).
  final int waiting;

  /// A daily game not played yet today (a gold star).
  final bool dailyStar;
}

/// Where each game stands on the picture (measured on `fair.jpg`).
const kFlagPlaces = <String, ({double fx, double fy})>{
  'balloon': (fx: 0.50, fy: 0.215), // the ferris wheel
  'tug': (fx: 0.17, fy: 0.335), // the red tent
  'bridge': (fx: 0.84, fy: 0.345), // the blue tent
  'pond': (fx: 0.31, fy: 0.455), // the yellow tent
  'post': (fx: 0.70, fy: 0.455), // the purple tent
  'skelter': (fx: 0.86, fy: 0.545), // the slide on the right hill
  'bottle': (fx: 0.50, fy: 0.64), // the dock
};

/// The picture's placement for a box: filled to the box when it nearly fits
/// (a phone), otherwise whole and centred, so no flag is ever cut off.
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
    required this.flags,
    required this.prizesUsed,
    required this.prizesPerDay,
    this.strip,
  });

  final List<IslandFlag> flags;
  final int prizesUsed;
  final int prizesPerDay;

  /// Open games and bottles, a slim strip over the sea.
  final Widget? strip;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final box = Size(c.maxWidth, c.maxHeight);
      final r = islandRect(box);
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF4AA8E0)),
          Positioned.fromRect(
            rect: r,
            child: Image.asset(kFairPicture, fit: BoxFit.fill, excludeFromSemantics: true),
          ),
          for (final f in flags)
            Positioned(
              left: (r.left + f.fx * r.width - 52).clamp(12.0, box.width - 118),
              top: r.top + f.fy * r.height - 22,
              width: 104,
              child: _Flag(flag: f),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: r.top + 0.745 * r.height,
            child: Center(child: _Tickets(used: prizesUsed, total: prizesPerDay)),
          ),
          if (strip != null)
            Positioned(
              left: WSize.screenPadding,
              right: WSize.screenPadding,
              bottom: 8,
              child: SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.height * 0.2),
                  child: strip!,
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// A pennant on a pole: the game's name on a chunky label, a red number when
/// something waits and a gold star for a daily not played yet.
class _Flag extends StatelessWidget {
  const _Flag({required this.flag});
  final IslandFlag flag;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${flag.title}${flag.waiting > 0 ? ', ${flag.waiting} waiting' : ''}${flag.dailyStar ? ', daily not played' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('flag-${flag.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: flag.onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: flag.color,
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                    borderRadius: BorderRadius.circular(WSize.radiusChip),
                    boxShadow: wLip(WSize.lipSmall),
                  ),
                  child: Text(
                    flag.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: WText.buttonSmall.copyWith(color: WColors.ink, fontSize: 13, height: 1.0),
                  ),
                ),
                if (flag.waiting > 0)
                  Positioned(
                    right: -8,
                    top: -10,
                    child: Container(
                      key: ValueKey('flag-waiting-${flag.id}'),
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: WColors.brick,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text('${flag.waiting > 9 ? '9+' : flag.waiting}',
                          style: WText.label.copyWith(color: Colors.white, fontSize: 14, height: 1)),
                    ),
                  ),
                if (flag.dailyStar)
                  const Positioned(
                    left: -10,
                    top: -12,
                    child: Icon(Icons.star_rounded, key: ValueKey('flag-star'), color: Color(0xFFFFC53D), size: 26),
                  ),
              ],
            ),
            Container(width: 3, height: 10, color: WColors.ink),
          ],
        ),
      ),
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
