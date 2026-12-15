import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../portfolio/portfolio_controller.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_items.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../tips/first_tips.dart';

/// Mr. W's Shop: spend coins on a streak freeze or a new tile colour.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FirstTipOnOpen(tip: FirstTip.shop, child: _page(context, ref));

  Widget _page(BuildContext context, WidgetRef ref) {
    final coins = ref.watch(portfolioProvider.select((p) => p.currency));
    final shop = ref.watch(shopProvider);
    return WordlerScaffold(
      title: "Mr. W's Shop",
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          ChunkyCard(
            color: WColors.sunTint,
            child: Row(children: [
              const Icon(Icons.monetization_on, color: WColors.ink),
              const SizedBox(width: 10),
              Expanded(child: Text('You have $coins coins', style: WText.heading.copyWith(fontSize: 22))),
            ]),
          ),
          const SizedBox(height: WSize.gap3),
          const Text('Tile colours', style: WText.heading),
          const SizedBox(height: WSize.gap2),
          _classicRow(ref, shop),
          for (final item in kShopItems.where((i) => i.kind == ShopKind.unlock)) _row(context, ref, item, shop, coins),
          const SizedBox(height: WSize.gap3),
          const Text('Handy things', style: WText.heading),
          const SizedBox(height: WSize.gap2),
          for (final item in kShopItems.where((i) => i.kind == ShopKind.stock)) _row(context, ref, item, shop, coins),
          const SizedBox(height: WSize.gap3),
          const Text('Coins also pay for a Swap in the village (5).', style: WText.body),
        ],
      ),
    );
  }

  Widget _classicRow(WidgetRef ref, ShopData shop) {
    final wearing = shop.tile == kClassicTile;
    return _Row(
      key: const ValueKey('shop-tile_classic'),
      swatch: WColors.tile,
      title: 'Classic tiles',
      blurb: 'The cream wooden tiles. Always yours.',
      trailing: wearing
          ? const Text('In use', style: WText.label)
          : ChunkyButton(
              label: 'Use', size: ChunkySize.small, onPressed: () => ref.read(shopProvider.notifier).equipTile(kClassicTile)),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, ShopItem item, ShopData shop, int coins) {
    final isUnlock = item.kind == ShopKind.unlock;
    final owned = shop.owned.contains(item.id);
    final held = shop.heldOf(item.id);
    final Widget trailing;
    if (isUnlock && owned) {
      trailing = shop.tile == item.id
          ? const Text('In use', style: WText.label)
          : ChunkyButton(
              label: 'Use', size: ChunkySize.small, onPressed: () => ref.read(shopProvider.notifier).equipTile(item.id));
    } else if (!isUnlock && held + item.grant > item.maxHeld) {
      trailing = const Text('Full', style: WText.label);
    } else {
      trailing = ChunkyButton(
        label: '${item.cost}',
        icon: Icons.monetization_on,
        size: ChunkySize.small,
        kind: coins >= item.cost ? ChunkyKind.primary : ChunkyKind.secondary,
        onPressed: coins >= item.cost ? () => _buy(context, ref, item) : null,
      );
    }
    return _Row(
      key: ValueKey('shop-${item.id}'),
      swatch: item.color,
      icon: isUnlock ? null : (item.icon ?? Icons.ac_unit),
      title: isUnlock ? item.name : '${item.name} ($held of ${item.maxHeld})',
      blurb: item.blurb,
      trailing: trailing,
    );
  }

  void _buy(BuildContext context, WidgetRef ref, ShopItem item) {
    final why = ref.read(shopProvider.notifier).buy(item, ref.read(portfolioProvider.notifier));
    final text = switch (why) {
      null => item.kind == ShopKind.unlock ? '${item.name}: yours, and in use.' : 'Got a ${item.name.toLowerCase()}.',
      ShopRefusal.cantAfford => 'Not enough coins yet.',
      ShopRefusal.alreadyOwned => 'You already have this.',
      ShopRefusal.holdingMax => 'You are holding as many as fit.',
      ShopRefusal.unknown => 'That is not for sale.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, this.swatch, this.icon, required this.title, required this.blurb, required this.trailing});

  final Color? swatch;
  final IconData? icon;
  final String title;
  final String blurb;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: WSize.gap2),
      child: ChunkyCard(
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: swatch ?? WColors.skyTint,
              border: Border.all(color: WColors.ink, width: 2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: icon == null ? Center(child: Text('A', style: WText.heading.copyWith(fontSize: 22))) : Icon(icon, color: WColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: WText.bodyBold),
              Text(blurb, style: WText.body.copyWith(fontSize: 14, color: WColors.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          trailing,
        ]),
      ),
    );
  }
}
