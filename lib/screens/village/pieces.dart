part of '../infinite_estate_screen.dart';

// The village screen's own small pieces: the rack's tray, the Swap and Bag
// buttons, the first steps, and what stands on a square.

/// Shows while the board moves and a few seconds after, then fades, so it
/// never sits on the letters under it.
class _WhileMoving extends StatefulWidget {
  const _WhileMoving({required this.moves, required this.child});
  final Listenable moves;
  final Widget child;

  @override
  State<_WhileMoving> createState() => _WhileMovingState();
}

class _WhileMovingState extends State<_WhileMoving> {
  bool _shown = true;
  Timer? _rest;

  @override
  void initState() {
    super.initState();
    widget.moves.addListener(_moved);
    _wait();
  }

  void _wait() {
    _rest?.cancel();
    _rest = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _shown = false);
    });
  }

  void _moved() {
    _wait();
    if (_shown) return;
    // The board may be moved while the page is being laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_shown) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    widget.moves.removeListener(_moved);
    _rest?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedOpacity(opacity: _shown ? 1 : 0, duration: const Duration(milliseconds: 300), child: widget.child);
}

/// What Mr. W says in a brand-new village, and what he points at: [kFirstWord]
/// letter by letter, then a second word, then someone who is stuck nearby.
typedef FirstStep = ({String text, TileLocation? spot});

/// The next step of the first word, from what is on the board from the [star]
/// on, what is in the rack and what is [held].
FirstStep firstWordStep(GridGameState s, int star, TileLocation? held, {required bool guide}) {
  const plain = (text: 'Your first word must cover the gold star', spot: null);
  if (!guide) return plain;
  // Null: they are on their own way, and that's fine.
  final next = spellAlong(s, kFirstWord, star, held);
  if (next == null) return plain;
  if (next.spot == null) return (text: 'You spelled $kFirstWord!', spot: null);
  final letter = kFirstWord[next.at];
  if (next.placing) {
    return (
      text: next.at == 0 ? 'Now tap the gold star!' : 'Now tap the square after the ${kFirstWord[next.at - 1]}.',
      spot: next.spot,
    );
  }
  return (
    text: switch (next.missing) {
      3 => "Let's spell $kFirstWord! First, tap the $letter.",
      2 => 'Good! Now tap the $letter.',
      _ => 'One more: tap the $letter.',
    },
    spot: next.spot,
  );
}

class _FirstSteps extends ConsumerStatefulWidget {
  const _FirstSteps({required this.star, required this.guide, this.after});

  /// The gold star's square while the first word is still to come.
  final int? star;

  /// Whether words read across the board from left to right here, so Mr. W can
  /// point at squares.
  final bool guide;

  /// What to say once the first word is down.
  final String? after;

  @override
  ConsumerState<_FirstSteps> createState() => _FirstStepsState();
}

class _FirstStepsState extends ConsumerState<_FirstSteps> {
  // While a word lands, its own banner is there.
  Timer? _quiet;

  void _hush() {
    _quiet?.cancel();
    _quiet = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _quiet = null);
    });
  }

  @override
  void initState() {
    super.initState();
    if (ref.read(tileLandingProvider) != null) _hush();
  }

  @override
  void dispose() {
    _quiet?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tileLandingProvider, (_, landed) {
      if (landed != null && landed.words.isNotEmpty) setState(_hush);
    });
    final star = widget.star;
    final FirstStep step = star == null
        ? (text: widget.after!, spot: null)
        : firstWordStep(ref.watch(gridGameControllerProvider), star, ref.watch(heldTileProvider), guide: widget.guide);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(guideSpotProvider.notifier).state = step.spot;
    });
    return Center(
      child: AnimatedOpacity(
        opacity: _quiet == null ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: MrWNote(text: step.text),
      ),
    );
  }
}

/// The letters, filling the whole bottom of the screen edge to edge (Ryan,
/// 2026-12-24). On a wide screen the tiles stop growing and sit in the middle.
class _RackTray extends StatelessWidget {
  const _RackTray({required this.child});

  final Widget child;

  static const _maxWidth = 520.0;

  /// How high the tray stands, for a note that must not cover your letters.
  static double heightOn(BuildContext context) =>
      (math.min(MediaQuery.sizeOf(context).width, _maxWidth) - 12) / 5 * 2 + 14 + MediaQuery.paddingOf(context).bottom;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('rack-tray'),
        padding: EdgeInsets.fromLTRB(6, 6, 6, 6 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(
          color: WColors.soil,
          border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            // The grid would add the bottom inset a second time.
            child: MediaQuery.removePadding(context: context, removeBottom: true, removeTop: true, child: child),
          ),
        ),
      );
}

/// Swap, in the top row: trade the letters you haven't pinned, and what it
/// costs this time.
class _SwapButton extends StatelessWidget {
  const _SwapButton({
    required this.allPinned,
    required this.freeLeft,
    required this.packs,
    required this.canAfford,
    required this.onSwap,
  });

  final bool allPinned;
  final int freeLeft;

  /// Swaps bought in the Shop.
  final int packs;
  final bool canAfford;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    const cost = InfiniteEstateScreen.swapCost;
    final free = freeLeft > 0;
    final enabled = !allPinned && (free || packs > 0 || canAfford);
    // Short of coins it still takes the tap, to say so.
    final tappable = !allPinned;
    final String chip = allPinned
        ? 'All letters pinned'
        : (free
            ? (freeLeft > 1 ? 'Free x$freeLeft' : 'Free')
            : (packs > 0 ? 'Pack x$packs' : (canAfford ? '$cost coins' : 'Need $cost coins')));
    final chipColor = !enabled ? WColors.boardCell : ((free || packs > 0) ? WColors.leaf : WColors.sun);
    final ink = enabled ? WColors.ink : WColors.muted;
    return _TwoLineButton(
      buttonKey: const ValueKey('swap-letters'),
      semantics: 'Swap letters, $chip',
      icon: allPinned ? Icons.push_pin : Icons.swap_horiz,
      label: 'Swap',
      chip: chip,
      chipColor: chipColor,
      ink: ink,
      color: enabled ? WColors.card : WColors.boardCell,
      raised: enabled,
      onTap: tappable ? onSwap : null,
    );
  }
}

/// The letter bag, in the top row: how many letters are in it. Opens and
/// closes [LetterBagTray].
class _BagButton extends StatelessWidget {
  const _BagButton({required this.count, required this.open, required this.onTap});

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _TwoLineButton(
        buttonKey: const ValueKey('letter-bag'),
        semantics: '${open ? 'Close' : 'Open'} your letter bag, $count of $kBagSize letters',
        icon: open ? Icons.keyboard_arrow_down_rounded : Icons.shopping_bag,
        label: 'Bag',
        chip: '$count/$kBagSize',
        chipColor: count == 0 ? WColors.boardCell : WColors.sun,
        ink: WColors.ink,
        color: open ? WColors.sunTint : WColors.card,
        raised: true,
        onTap: onTap,
      );
}

/// A top-row button, with a small chip under its word when it has one. What is
/// in it shrinks to fit, so the row stays one line on every phone.
class _TwoLineButton extends StatelessWidget {
  const _TwoLineButton({
    required this.buttonKey,
    required this.semantics,
    required this.icon,
    required this.label,
    this.chip,
    this.chipColor,
    required this.ink,
    required this.color,
    required this.raised,
    required this.onTap,
  });

  final Key buttonKey;
  final String semantics, label;
  final String? chip;

  final IconData icon;
  final Color? chipColor;
  final Color ink, color;
  final bool raised;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: WSize.tapTarget + 8,
          margin: const EdgeInsets.only(bottom: WSize.lip),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            boxShadow: raised ? wLip(WSize.lip) : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, color: ink, size: 32),
                const SizedBox(width: 4),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: WText.buttonSmall.copyWith(color: ink, height: 1.1, fontSize: 21)),
                    if (chip case final chip?) Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: chipColor,
                        border: Border.all(color: ink, width: WSize.outlineSmall),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(chip, style: WText.label.copyWith(color: ink, height: 1.1)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A villager standing on their square, a little taller than it.
// Something still to find, standing on its square in Build.
class _FindOnSquare extends CustomPainter {
  const _FindOnSquare(this.find, this.seen);
  final FindScene find;
  final bool seen;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = GlobeArt.loaded?.life;
    if (sheet == null) return;
    // A little wider than its square, and a ruin wider still.
    final px = size.width * (find.who != null ? 0.66 : (find.pic.startsWith('find_') ? 1.05 : 1.45) / find.wide);
    paintFind(canvas, sheet, find, Offset(size.width / 2, size.height * 0.8), px, 0, seen: seen ? 1 : 0.88);
  }

  @override
  bool shouldRepaint(_FindOnSquare old) => old.seen != seen || old.find.pic != find.pic;
}

class _StandingVillager extends CustomPainter {
  _StandingVillager(this.id, this.best) : look = VillagerLook.of(id).key;

  final String look;

  final String id;
  final bool best;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = GlobeArt.loaded?.life;
    if (sheet != null) {
      final walker = TownWalker.standing(TownFolk(id: id, name: '', best: best));
      return paintTownPerson(canvas, sheet, walker, Offset(size.width / 2, size.height * 0.92), size.width * 1.15, 0);
    }
    canvas.translate(size.width / 2, size.height * 0.92);
    canvas.scale(size.width / (isKid(id) ? 56 : 40));
    paintVillagerFigure(canvas, Offset.zero, id, '', best: best);
  }

  @override
  bool shouldRepaint(_StandingVillager old) => old.id != id || old.best != best || old.look != look;
}
