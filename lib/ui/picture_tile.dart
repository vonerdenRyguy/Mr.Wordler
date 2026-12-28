import 'package:flutter/material.dart';

import '../fair/carnival.dart' show WaitingDot;
import 'chunky_card.dart';
import 'tokens.dart';

/// A big picture with one word under it: a green tick once it is done, a red
/// number when something waits, a bar for how far it is.
class PictureTile extends StatelessWidget {
  const PictureTile({
    super.key,
    required this.label,
    required this.says,
    required this.picture,
    required this.onTap,
    this.done = false,
    this.waiting = 0,
    this.fill,
  });

  final String label;

  /// For a screen reader.
  final String says;
  final Widget picture;
  final VoidCallback? onTap;
  final bool done;
  final int waiting;

  /// How far it is, 0 to 1 (no bar when null, or once it is done).
  final double? fill;

  @override
  Widget build(BuildContext context) => Semantics(
        label: says,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: ChunkyCard(padding: EdgeInsets.zero, onTap: onTap ?? () {}, child: const SizedBox.expand()),
          ),
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
                SizedBox(height: 56, width: double.infinity, child: Center(child: picture)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.ink)),
                ),
                if (fill case final f? when !done)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                          value: f.clamp(0.0, 1.0), minHeight: 8, color: WColors.grass, backgroundColor: WColors.boardCell),
                    ),
                  ),
              ]),
            ),
          ),
          if (done)
            const Positioned(
              right: -4,
              top: -6,
              child: DecoratedBox(
                key: ValueKey('tile-done'),
                decoration: BoxDecoration(color: WColors.grass, shape: BoxShape.circle),
                child: Padding(padding: EdgeInsets.all(3), child: Icon(Icons.check_rounded, size: 22, color: WColors.white)),
              ),
            )
          else if (waiting > 0)
            Positioned(right: -4, top: -8, child: WaitingDot(waiting)),
        ]),
      );
}
