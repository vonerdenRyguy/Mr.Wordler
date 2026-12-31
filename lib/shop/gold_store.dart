import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../online/family_online_models.dart' show AgeGroup;
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/daily_test_screen.dart' show kDailyTest;
import '../util/saved_state.dart';

// Coins for real money (Ryan, 2026-12-30). The game only knows a [GoldStore];
// Google Play's and Apple's come behind it once the game is in their shops.
// Until then the store is null and nothing about it shows anywhere, except in a
// test build, which has a pretend one that never charges anybody.
//
// Kept on purpose: three plain packs, no timers, no surprise boxes, nothing
// that can't also be earned by playing, and a question only a grown-up can
// answer before the page opens (grown_up_gate.dart).

/// So many coins, at a price the store decides.
class GoldPack {
  const GoldPack(this.id, this.name, this.coins, this.picture);

  /// Its name in Google Play and the App Store. Never change one that is sold.
  final String id;
  final String name;
  final int coins;

  /// Its picture on the decorations' sheet (decor_part.js).
  final String picture;
}

const kGoldPacks = [
  GoldPack('coins_500', 'A few coins', 500, 'gold0'),
  GoldPack('coins_1200', 'A bag of coins', 1200, 'gold1'),
  GoldPack('coins_3500', 'A chest of coins', 3500, 'gold2'),
];

/// A pack with its price, the way the store writes it ("$0.99").
class GoldOffer {
  const GoldOffer(this.pack, this.price);
  final GoldPack pack;
  final String price;
}

/// How buying went. [order] is the store's own number for a paid order.
class GoldResult {
  const GoldResult.paid(String this.order) : failed = false;

  /// They closed the store's window: nothing happened.
  const GoldResult.cancelled()
      : order = null,
        failed = false;
  const GoldResult.failed()
      : order = null,
        failed = true;

  final String? order;
  final bool failed;
}

/// (A real store must also hand over, when the app starts, orders that were paid
/// but never answered: a phone can go flat in the middle. [GoldOrders.payOut]
/// pays each only once, however often it is told.)
abstract class GoldStore {
  /// The packs that can be bought now; throws when the store doesn't answer.
  Future<List<GoldOffer>> offers();
  Future<GoldResult> buy(GoldPack pack);
}

/// For test builds: looks like a store, and never charges anybody.
class PretendGoldStore implements GoldStore {
  static const _prices = [r'$0.99', r'$1.99', r'$4.99'];

  @override
  Future<List<GoldOffer>> offers() async => [for (final (i, p) in kGoldPacks.indexed) GoldOffer(p, _prices[i])];

  @override
  Future<GoldResult> buy(GoldPack pack) async => GoldResult.paid('pretend-${DateTime.now().microsecondsSinceEpoch}');
}

/// Null: there is no store yet, so nothing about buying shows.
final goldStoreProvider = Provider<GoldStore?>((ref) => kDailyTest ? PretendGoldStore() : null);

/// Whether to show the way to the coins page. Never to a player who said they
/// are under 13.
final goldOpenProvider = Provider<bool>((ref) =>
    ref.watch(goldStoreProvider) != null && ref.watch(familyOnlineProvider.select((f) => f.group)) != AgeGroup.child);

/// The orders this player has had their coins for, so that an order the store
/// tells us about twice pays once.
class GoldOrders extends SavedController<Set<String>> {
  GoldOrders() : super(const {}, saveKey: PlayerKeys.of('goldOrders'));

  @override
  Set<String> fromSaved(Object? json) => {for (final o in json! as List) o as String};

  @override
  Object toSaved(Set<String> state) => state.toList();

  /// Pays out [order] for [pack]; false when it was paid out before.
  Future<bool> payOut(String order, GoldPack pack, PortfolioController portfolio) async {
    await ready;
    await portfolio.ready;
    if (state.contains(order)) return false;
    portfolio.addCurrency(pack.coins);
    await change({...state, order});
    return true;
  }
}

final goldOrdersProvider = StateNotifierProvider<GoldOrders, Set<String>>((ref) {
  ref.watch(currentPlayerIdProvider);
  return GoldOrders();
});
