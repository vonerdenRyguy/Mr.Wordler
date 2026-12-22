import 'package:flutter/material.dart';

import '../letterra/globe_painter.dart' show reachName;
import '../letterra/town_layer.dart' show BuildingPicture;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_rewards.dart';

/// The planet seen whole: a goal for your town (the buildings of the region
/// you are filling, made ones in colour, the rest as grey shapes) and the way
/// down into your village.
class PlanetBottom extends StatelessWidget {
  const PlanetBottom({super.key, required this.goal, required this.made, required this.onMyVillage, required this.onGoal});

  final ({int reach, List<MagicWordDef> words, int built, bool reached})? goal;

  /// Building words made so far.
  final Set<String> made;
  final VoidCallback onMyVillage;
  final VoidCallback onGoal;

  @override
  Widget build(BuildContext context) {
    final button = ChunkyButton(
      key: const ValueKey('planet-my-village'),
      label: 'My village',
      icon: Icons.home_rounded,
      kind: ChunkyKind.mode,
      modeColor: WColors.sun,
      size: ChunkySize.big,
      expand: true,
      onPressed: onMyVillage,
    );
    final g = goal;
    if (g == null) return button;
    final place = reachName(g.reach).substring(4);
    final title = g.reached
        ? '${place[0].toUpperCase()}${place.substring(1)} buildings: ${g.built} of ${g.words.length}'
        : 'Reach the $place';
    final line = g.reached ? 'Build them all for +$regionDoneCoins coins' : '${g.words.length} new buildings wait there';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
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
        const SizedBox(height: WSize.gap2),
        button,
      ],
    );
  }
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
