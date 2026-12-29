import 'package:flutter/material.dart';

import '../letterra/town_layer.dart' show DecorPicture;
import '../ui/chunky_button.dart';
import '../ui/picture_tile.dart';
import '../ui/tokens.dart';
import '../village/decorations.dart';

// The cards for what you put on the grass (village/decorate.dart).

/// A decoration you tapped: move it (true) or put it back in the box (false).
class DecorCard extends StatelessWidget {
  const DecorCard({super.key, required this.what});
  final String what;

  @override
  Widget build(BuildContext context) {
    final name = kDecorKinds[what]!.name;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: 150, child: DecorPicture(what)),
      const SizedBox(height: WSize.gap2),
      Semantics(
        header: true,
        child: Text('Your $name', textAlign: TextAlign.center, style: WText.heading),
      ),
      const SizedBox(height: WSize.gap3),
      Row(children: [
        Expanded(
          child: ChunkyButton(
            label: 'Put away',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ),
        const SizedBox(width: WSize.gap2),
        Expanded(
          child: ChunkyButton(
            label: 'Move it',
            icon: Icons.open_with_rounded,
            expand: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ),
      ]),
    ]);
  }
}

/// What waits in the box, to pick one to put out (closes with its name).
class DecorBoxCard extends StatelessWidget {
  const DecorBoxCard({super.key, required this.box});
  final Map<String, int> box;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: const Text('What shall we put out?', style: WText.heading)),
        const SizedBox(height: WSize.gap3),
        LayoutBuilder(builder: (context, room) {
          final wide = (room.maxWidth - 2 * WSize.gap2) / 3;
          return Wrap(spacing: WSize.gap2, runSpacing: WSize.gap3, children: [
            for (final MapEntry(key: what, value: n) in box.entries)
              SizedBox(
                width: wide,
                child: PictureTile(
                  label: n > 1 ? '${sentence(kDecorKinds[what]!.name)} x$n' : sentence(kDecorKinds[what]!.name),
                  says: 'Put out your ${kDecorKinds[what]!.name}',
                  picture: DecorPicture(what),
                  onTap: () => Navigator.of(context).pop(what),
                ),
              ),
          ]);
        }),
      ]);
}

/// [name] with a capital letter in front.
String sentence(String name) => name[0].toUpperCase() + name.substring(1);
