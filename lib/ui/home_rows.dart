import 'package:flutter/material.dart';

import '../sound/sound_service.dart';
import 'gold_coin.dart';
import 'tokens.dart';

// The building blocks Me and Family share (2026-12-10, Ryan: the pages looked
// scattered). Every group is a small heading over one cream card; every line
// in a card is a [HomeRow]: a round icon, a title and a short line, and what
// you can do on the right. Same sizes, same gaps, everywhere.

/// A group's small heading, outside its card.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        child: Semantics(
          header: true,
          child: Row(children: [
            Expanded(child: Text(text, style: WText.label.copyWith(letterSpacing: 1.2))),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

/// One group's card: its rows with a thin rule between them.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  static const _rule = Divider(height: 2, thickness: 2, color: WColors.boardCell);

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: WColors.card,
          borderRadius: BorderRadius.circular(WSize.radiusCard),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          boxShadow: wLip(WSize.lipSmall),
        ),
        margin: const EdgeInsets.only(bottom: WSize.lipSmall),
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) _rule, children[i]],
        ]),
      );
}

/// The round icon at the start of a row.
class RowIcon extends StatelessWidget {
  const RowIcon({super.key, this.icon, this.child, this.color = WColors.sunTint, this.iconColor = WColors.ink});

  final IconData? icon;
  final Widget? child;
  final Color color;
  final Color iconColor;

  static const size = 42.0;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        alignment: Alignment.center,
        child: child ?? Icon(icon, size: 24, color: iconColor),
      );
}

/// One line in a [GroupCard].
class HomeRow extends StatelessWidget {
  const HomeRow({
    super.key,
    required this.leading,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.onTap,
    this.semanticsLabel,
  });

  final Widget leading;
  final String title;

  /// Replaces [title]'s text (e.g. a big word), [title] still names it.
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? subtitleWidget;

  /// What's on the right: a chip, a button, a tick. A chevron when null and
  /// the row can be tapped.
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  static final titleStyle = WText.heading.copyWith(fontSize: 19);
  static final subtitleStyle = WText.label.copyWith(height: 1.25);

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          leading,
          const SizedBox(width: WSize.gap3),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleWidget ?? Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
                if (subtitleWidget != null)
                  subtitleWidget!
                else if (subtitle != null)
                  Text(subtitle!, style: subtitleStyle),
              ],
            ),
          ),
          const SizedBox(width: WSize.gap2),
          if (trailing != null) trailing! else if (tap != null) const Icon(Icons.chevron_right, color: WColors.ink),
        ]),
      ),
    );
    final label = semanticsLabel;
    Widget out = tap == null
        ? row
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              playSfx(context, Sfx.tap);
              tap();
            },
            child: row,
          );
    if (label != null) {
      out = Semantics(button: tap != null, label: label, excludeSemantics: true, onTap: tap, child: out);
    }
    return out;
  }
}

/// A small rounded chip for a row's right side: a reward to earn, or Done.
class RowChip extends StatelessWidget {
  const RowChip({super.key, required this.text, this.color = WColors.sun, this.icon}) : coins = false;

  /// Coins to earn: a gold coin before the number.
  const RowChip.coins(this.text, {super.key, this.color = WColors.card})
      : icon = null,
        coins = true;

  final String text;
  final Color color;
  final IconData? icon;
  final bool coins;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(WSize.radiusChip),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (coins) ...[const GoldCoin(size: 18), const SizedBox(width: 4)],
          if (icon != null) ...[Icon(icon, size: 16, color: WColors.ink), const SizedBox(width: 3)],
          Text(text, maxLines: 1, style: WText.buttonSmall.copyWith(fontSize: 15, color: WColors.ink)),
        ]),
      );
}

/// "Done" with a green tick, for a row whose job is finished today.
class RowDone extends StatelessWidget {
  const RowDone({super.key});

  @override
  Widget build(BuildContext context) =>
      const RowChip(text: 'Done', color: WColors.leafTint, icon: Icons.check_rounded);
}
