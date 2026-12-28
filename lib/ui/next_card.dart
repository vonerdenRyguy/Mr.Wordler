import 'package:flutter/material.dart';

import 'tokens.dart';

/// The one thing to do next (Me and Family, 2026-12-28): a picture, a few
/// words, and one big button.
class NextCard extends StatelessWidget {
  const NextCard({super.key, required this.picture, required this.title, required this.text, this.below, required this.button});

  final Widget picture;
  final String title, text;

  /// Letters under the words.
  final Widget? below;
  final Widget button;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(
          color: WColors.card,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(WSize.radiusHero),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            // The same height for short and long ones, so what is above stays put.
            constraints: BoxConstraints(minHeight: 32 + MediaQuery.textScalerOf(context).scale(66)),
            child: Row(children: [
              ExcludeSemantics(
                child: Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: WColors.sunTint, borderRadius: BorderRadius.circular(18)),
                  child: picture,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, maxLines: 1, style: WText.heading.copyWith(fontSize: 21)),
                  ),
                  const SizedBox(height: 2),
                  Text(text, style: WText.body.copyWith(height: 1.2)),
                  if (below != null) ...[const SizedBox(height: 7), below!],
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          button,
        ]),
      );
}
