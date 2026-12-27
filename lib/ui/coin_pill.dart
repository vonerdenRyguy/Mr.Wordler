import 'package:flutter/material.dart';

import 'tokens.dart';

/// Where Home's coins sit: this far from the top of the safe area, and just
/// left of the Settings button. A reward's counter sits in the same place on
/// every screen, so the coins always fly to where your coins are.
const double kHomeBarTop = 12;
const double kCoinPillRight = WSize.screenPadding + WSize.tapTarget + WSize.gap2;

/// How many reward moments are showing their own coins right now. Home's
/// coins hide meanwhile: the moment's lie exactly on top of them.
final ValueNotifier<int> coinPillCovered = ValueNotifier(0);

/// Your coins: a gold coin and a number. The same pill on Home and in a
/// reward moment.
class CoinPill extends StatelessWidget {
  const CoinPill({super.key, required this.number, this.coinKey, this.glow = false});

  final Widget number;

  /// On the gold coin, for coins that fly to it.
  final Key? coinKey;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 50,
      margin: const EdgeInsets.only(bottom: WSize.lipSmall),
      padding: const EdgeInsets.only(left: 6, right: 12),
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(WSize.radiusChip),
        boxShadow: [
          if (glow) BoxShadow(color: WColors.sun.withOpacity(0.9), blurRadius: 16, spreadRadius: 2),
          ...wLip(WSize.lipSmall),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: coinKey,
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: WColors.sun,
              shape: BoxShape.circle,
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            ),
            child: const Icon(Icons.monetization_on, size: 18, color: WColors.ink),
          ),
          const SizedBox(width: 6),
          number,
        ],
      ),
    );
  }
}
