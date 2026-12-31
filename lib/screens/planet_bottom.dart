import 'package:flutter/material.dart';

import '../letterra/globe_painter.dart' show reachName;
import '../letterra/town_layer.dart' show BuildingPicture;
import '../fair/carnival.dart' show WaitingDot;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_rewards.dart';

/// The planet seen whole: a goal for your town (the buildings of the region
/// you are filling, made ones in colour, the rest as grey shapes) and the way
/// down into your village.
class PlanetBottom extends StatelessWidget {
  const PlanetBottom({super.key, 
    required this.goal,
    this.open = true,
    required this.made,
    required this.onVisit,
    required this.onCarnival,
    required this.games,
    required this.onGoal,
  });

  final ({int reach, List<MagicWordDef> words, int built, bool reached})? goal;

  /// Whether the goal's card shows; else only the buttons.
  final bool open;

  /// Building words made so far.
  final Set<String> made;

  /// Down into your streets, to look round (Home's yellow Build is the letters).
  final VoidCallback onVisit;

  /// Down to the carnival at the South Pole, and how many games wait there.
  final VoidCallback onCarnival;
  final int games;
  final VoidCallback onGoal;

  @override
  Widget build(BuildContext context) {
    final buttons = Row(children: [
      Expanded(
        child: ChunkyButton(
          key: const ValueKey('planet-visit'),
          label: 'Visit village',
          kind: ChunkyKind.secondary,
          expand: true,
          onPressed: onVisit,
        ),
      ),
      const SizedBox(width: WSize.gap2),
      Expanded(
        child: Stack(clipBehavior: Clip.none, children: [
          ChunkyButton(
            key: const ValueKey('planet-to-carnival'),
            label: 'Carnival',
            icon: Icons.arrow_downward_rounded,
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: onCarnival,
          ),
          if (games > 0) Positioned(right: -4, top: -10, child: IgnorePointer(child: WaitingDot(games))),
        ]),
      ),
    ]);
    final g = goal;
    if (g == null) return buttons;
    final place = reachName(g.reach).substring(4);
    final title = g.reached
        ? '${place[0].toUpperCase()}${place.substring(1)} buildings: ${g.built} of ${g.words.length}'
        : 'Reach the $place';
    final line = g.reached ? 'Build them all for +$regionDoneCoins coins' : '${g.words.length} new buildings wait there';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Folding(
          open: open,
          child: Semantics(
          button: true,
          label: '$title. $line',
          child: GestureDetector(
            key: const ValueKey('planet-goal'),
            behavior: HitTestBehavior.opaque,
            onTap: onGoal,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: WColors.card,
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: BorderRadius.circular(WSize.radiusHero),
                boxShadow: wLip(WSize.lip),
              ),
              child: ExcludeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: WText.heading.copyWith(fontSize: 20, color: WColors.ink)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 46,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final d in g.words)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: SizedBox.square(dimension: 46, child: _Building(d, made: made.contains(d.word))),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  Text(line,
                      textAlign: TextAlign.center,
                      style: WText.body.copyWith(fontSize: 15, color: WColors.ink, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
          ),
        ),
        buttons,
      ],
    );
  }
}

/// Folds its child down out of the way, and back up.
class _Folding extends StatelessWidget {
  const _Folding({required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: !open,
        child: ExcludeSemantics(
          excluding: !open,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: open ? 1 : 0),
            duration: Duration(milliseconds: MediaQuery.of(context).disableAnimations ? 0 : 260),
            curve: Curves.easeInOut,
            builder: (_, t, child) => t == 0
                ? const SizedBox.shrink()
                : Opacity(
                    opacity: t,
                    child: Align(alignment: Alignment.topCenter, heightFactor: t, child: child),
                  ),
            child: Padding(padding: const EdgeInsets.only(bottom: WSize.gap2), child: child),
          ),
        ),
      );
}

/// Down at the carnival: play there, or back up.
class CarnivalBottom extends StatelessWidget {
  const CarnivalBottom({super.key, required this.onPlay, required this.onUp});

  final VoidCallback onPlay, onUp;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          flex: 3,
          child: ChunkyButton(
            key: const ValueKey('carnival-play'),
            label: 'Play games',
            size: ChunkySize.big,
            expand: true,
            onPressed: onPlay,
          ),
        ),
        const SizedBox(width: WSize.gap2),
        Expanded(
          flex: 2,
          child: ChunkyButton(
            key: const ValueKey('carnival-up'),
            label: 'Go up',
            icon: Icons.arrow_upward_rounded,
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: onUp,
          ),
        ),
      ]);
}

class _Building extends StatelessWidget {
  const _Building(this.def, {required this.made});

  final MagicWordDef def;
  final bool made;

  @override
  Widget build(BuildContext context) {
    final grey = made ? null : const Color(0xFFB9AE96);
    return BuildingPicture(def.word, silhouette: grey, fallback: Icon(def.icon, size: 30, color: grey ?? def.color));
  }
}
