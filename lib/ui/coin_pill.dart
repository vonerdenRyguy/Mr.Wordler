import 'package:flutter/material.dart';

import 'gold_coin.dart';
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
  const CoinPill({super.key, required this.number, this.coinKey, this.glow = false, this.plus = false});

  final Widget number;

  /// On the gold coin, for coins that fly to it.
  final Key? coinKey;
  final bool glow;

  /// A green plus after the number: tap to get more.
  final bool plus;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 50,
      margin: const EdgeInsets.only(bottom: WSize.lipSmall),
      padding: EdgeInsets.only(left: 6, right: plus ? 7 : 12),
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
          GoldCoin(key: coinKey, size: 30),
          const SizedBox(width: 6),
          number,
          if (plus) ...[
            const SizedBox(width: 6),
            const DecoratedBox(
              decoration: BoxDecoration(color: WColors.grass, shape: BoxShape.circle),
              child: Icon(Icons.add_rounded, size: 26, color: WColors.white),
            ),
          ],
        ],
      ),
    );
  }
}
