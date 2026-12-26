import 'package:flutter/material.dart';

import '../explore/island_map.dart';
import '../explore/shrine_powers.dart';
import '../letterra/town_layer.dart' show BuildingPicture;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';

/// A shrine you found: what it always does, and its power for today.
class ShrineCard extends StatefulWidget {
  const ShrineCard({super.key, required this.kind, required this.ready, this.waiting, this.onUse, this.onLetter});

  final ShrineKind kind;

  /// Whether today's power is still to come.
  final bool ready;

  /// Why the power has nothing to do just now (null when it has).
  final String? waiting;

  final VoidCallback? onUse;

  /// The Shrine of Plenty: the letter picked.
  final void Function(String letter)? onLetter;

  @override
  State<ShrineCard> createState() => _ShrineCardState();
}

class _ShrineCardState extends State<ShrineCard> {
  bool _picking = false;

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind, note = widget.ready ? widget.waiting : 'Come back tomorrow.';
    return Column(
      key: ValueKey('shrine-card-${kind.name}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text(kind.displayName, style: WText.heading))),
          SizedBox(
            width: 48,
            height: 48,
            child: ChunkyIconButton(
                icon: Icons.close, tooltip: 'Close', onPressed: () => Navigator.of(context).pop()),
          ),
        ]),
        const SizedBox(height: WSize.gap2),
        if (_picking) ...[
          const Text('Which letter would you like?', textAlign: TextAlign.center, style: WText.bodyBold),
          const SizedBox(height: WSize.gap2),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final l in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''))
                Semantics(
                  button: true,
                  label: l,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('shrine-letter-$l'),
                    onTap: () => widget.onLetter!(l),
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: WColors.tile,
                        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(l, textScaler: TextScaler.noScaling, style: WText.heading.copyWith(fontSize: 24)),
                    ),
                  ),
                ),
            ],
          ),
        ] else ...[
          SizedBox(
            height: 150,
            child: BuildingPicture(kind.pic, fallback: const Icon(Icons.auto_awesome, size: 72, color: WColors.ink)),
          ),
          const SizedBox(height: WSize.gap2),
          Text(kind.power, textAlign: TextAlign.center, style: WText.bodyBold.copyWith(fontSize: 18)),
          const SizedBox(height: 2),
          Text('Always: ${kind.always}', textAlign: TextAlign.center, style: WText.label),
          const SizedBox(height: WSize.gap3),
          if (note == null)
            ChunkyButton(
              key: const ValueKey('shrine-use'),
              label: kind.action,
              expand: true,
              onPressed: widget.onLetter == null ? widget.onUse : () => setState(() => _picking = true),
            )
          else
            Text(note, key: const ValueKey('shrine-wait'), textAlign: TextAlign.center, style: WText.bodyBold),
        ],
      ],
    );
  }
}
