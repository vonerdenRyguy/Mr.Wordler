import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart' show DecorPicture;
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../shop/gold_store.dart';
import '../ui/chunky_button.dart';
import '../ui/coin_pill.dart';
import '../ui/gold_coin.dart';
import '../ui/grown_up_gate.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

/// The way in, from the shop: first the grown-ups' question, then the page.
Future<void> openGoldScreen(BuildContext context) async {
  final yes = await askGrownUp(context);
  if (!yes || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GoldScreen()));
}

/// Get coins: three packs for real money (gold_store.dart).
class GoldScreen extends ConsumerStatefulWidget {
  const GoldScreen({super.key});

  @override
  ConsumerState<GoldScreen> createState() => _GoldScreenState();
}

class _GoldScreenState extends ConsumerState<GoldScreen> {
  late Future<List<GoldOffer>> _offers = _read();

  /// The pack being paid for: the buttons rest meanwhile.
  GoldPack? _buying;

  /// The last try did not work.
  bool _failed = false;

  Future<List<GoldOffer>> _read() async => await ref.read(goldStoreProvider)?.offers() ?? const [];

  Future<void> _buy(GoldPack pack) async {
    final store = ref.read(goldStoreProvider);
    if (store == null || _buying != null) return;
    // (Held on to: the coins are paid even if the page is closed meanwhile.)
    final orders = ref.read(goldOrdersProvider.notifier), portfolio = ref.read(portfolioProvider.notifier);
    setState(() {
      _buying = pack;
      _failed = false;
    });
    GoldResult result;
    try {
      result = await store.buy(pack);
    } catch (_) {
      result = const GoldResult.failed();
    }
    final order = result.order;
    final paid = order != null && await orders.payOut(order, pack, portfolio);
    if (!mounted) return;
    setState(() {
      _buying = null;
      _failed = result.failed;
    });
    if (!paid) return;
    await showRewardMoment(
      context,
      title: 'Thank you!',
      coins: pack.coins,
      picture: DecorPicture(pack.picture),
      pictureHeight: 150,
    );
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(portfolioProvider.select((p) => p.currency));
    final still = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    return WordlerScaffold(
      title: 'Get coins',
      actions: [
        Semantics(
          label: 'You have $coins coins',
          excludeSemantics: true,
          // (The thank-you card shows its own coins, counting up.)
          child: ValueListenableBuilder<int>(
            valueListenable: coinPillCovered,
            builder: (_, covered, pill) => Opacity(opacity: covered > 0 ? 0 : 1, child: pill),
            child: CoinPill(
              number: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: coins.toDouble()),
                duration: still ? Duration.zero : const Duration(milliseconds: 700),
                builder: (_, v, __) => Text('${v.round()}',
                    textScaler: TextScaler.noScaling, style: WText.button.copyWith(color: WColors.ink)),
              ),
            ),
          ),
        ),
      ],
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: FutureBuilder<List<GoldOffer>>(
          future: _offers,
          builder: (context, got) {
            if (got.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator(color: WColors.grass));
            }
            final offers = got.data ?? const <GoldOffer>[];
            return offers.isEmpty ? _noAnswer() : _packs(offers);
          },
        ),
      ),
    );
  }

  Widget _noAnswer() => Center(
        child: Padding(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('The store is not answering.', textAlign: TextAlign.center, style: WText.heading),
            const SizedBox(height: 8),
            Text('Check that this phone is online.', textAlign: TextAlign.center, style: WText.body),
            const SizedBox(height: 16),
            ChunkyButton(label: 'Try again', onPressed: () => setState(() => _offers = _read())),
          ]),
        ),
      );

  Widget _packs(List<GoldOffer> offers) => ListView(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 24),
        children: [
          for (final o in offers) Padding(padding: const EdgeInsets.only(bottom: 14), child: _pack(o)),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('That did not work. You did not get the coins yet.',
                  textAlign: TextAlign.center, style: WText.bodyBold),
            ),
          const SizedBox(height: 2),
          _fact('Playing earns you coins, too.'),
          _fact('You pay once. Nothing renews.'),
        ],
      );

  Widget _fact(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          const Icon(Icons.check_circle, size: 24, color: WColors.grass),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: WText.body)),
        ]),
      );

  Widget _pack(GoldOffer offer) {
    final pack = offer.pack, buying = _buying == pack;
    return Container(
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(20),
        boxShadow: wLip(WSize.lipSmall),
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(children: [
        Expanded(
          flex: 5,
          child: Container(
            height: 128,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: WColors.sunTint, borderRadius: BorderRadius.circular(14)),
            clipBehavior: Clip.antiAlias,
            child: DecorPicture(pack.picture),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const GoldCoin(size: 32),
                const SizedBox(width: 8),
                Text('${pack.coins}', style: WText.heading.copyWith(fontSize: 30)),
              ]),
            ),
            FittedBox(child: Text(pack.name, style: WText.body)),
            const SizedBox(height: 8),
            ChunkyButton(
              key: ValueKey('gold-${pack.id}'),
              label: buying ? 'One moment...' : offer.price,
              expand: true,
              onPressed: _buying == null ? () => _buy(pack) : null,
            ),
          ]),
        ),
      ]),
    );
  }
}
