import 'package:flutter/material.dart';

import '../sound/sound_service.dart';
import 'tokens.dart';

/// A card with an ink outline and a solid bottom lip. `hero` is the
/// bigger, rounder version for a screen's main card.
class ChunkyCard extends StatefulWidget {
  const ChunkyCard({
    super.key,
    required this.child,
    this.color = WColors.card,
    this.hero = false,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.stripe,
  });

  final Widget child;
  final Color color;
  final bool hero;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  // Optional 6px accent stripe down the left edge, inside the card.
  final Color? stripe;

  @override
  State<ChunkyCard> createState() => _ChunkyCardState();
}

class _ChunkyCardState extends State<ChunkyCard> {
  bool _pressed = false;

  void _press(bool on) => setState(() => _pressed = on);

  @override
  Widget build(BuildContext context) {
    final ChunkyCard(:child, :color, :hero, :padding, :onTap, :stripe) = widget;
    final radius = BorderRadius.circular(hero ? WSize.radiusHero : WSize.radiusCard);
    Widget content = Padding(padding: padding, child: child);
    if (stripe != null) {
      content = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: stripe),
            Expanded(child: content),
          ],
        ),
      );
    }
    // Only things you can tap get the ink outline and lip (spec-12); the
    // rest sit on a soft shadow, so tappable things stand out.
    final tappable = onTap != null;
    final lip = hero ? WSize.lipHero : WSize.lip;
    // Pushed in while a finger is on it, like the buttons.
    final down = tappable && _pressed ? lip - 1 : 0.0;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      transform: Matrix4.translationValues(0, down, 0),
      margin: EdgeInsets.only(bottom: lip),
      decoration: BoxDecoration(
        color: color,
        border: tappable ? Border.all(color: WColors.ink, width: WSize.outline) : null,
        borderRadius: radius,
        boxShadow: tappable
            ? wLip(lip - down)
            : const [BoxShadow(color: Color(0x2E3B2A1E), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((hero ? WSize.radiusHero : WSize.radiusCard) - (tappable ? WSize.outline : 0)),
        child: content,
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: card,
      ),
    );
  }
}
