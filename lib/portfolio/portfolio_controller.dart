import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../util/saved_state.dart';
import 'portfolio_data.dart';
import 'property_tier.dart';

// Global (not per-screen-scoped, unlike the grid game engine) -- the
// player's Portfolio persists across the whole app session and every
// mode. Persisted as a single JSON blob via shared_preferences, matching
// the storage pattern the leaderboard already uses elsewhere in the app.
class PortfolioController extends SavedController<PortfolioData> {
  PortfolioController() : super(PortfolioData.initial(), saveKey: PlayerKeys.of('portfolioData'));

  @override
  PortfolioData fromSaved(Object? json) => PortfolioData.fromJson(json as Map<String, dynamic>);

  @override
  Object toSaved(PortfolioData state) => state.toJson();

  void addCurrency(int amount) {
    if (amount == 0) return;
    change(state.copyWith(currency: state.currency + amount));
  }

  /// Coins and XP together for finishing a game with others (the Letter Fair):
  /// every coin is worth two XP, so a game is worth about what a few words are.
  void addPlayReward(int coins) {
    if (coins <= 0) return;
    change(state.copyWith(currency: state.currency + coins, totalXp: state.totalXp + coins * 2));
  }

  // Returns false (and changes nothing) if the player can't afford it.
  bool spendCurrency(int amount) {
    if (amount < 0 || state.currency < amount) return false;
    if (amount == 0) return true;
    change(state.copyWith(currency: state.currency - amount));
    return true;
  }

  void addXp(int amount) {
    if (amount == 0) return;
    change(state.copyWith(totalXp: state.totalXp + amount));
  }

  // Awards a property tile at a specific slot. Never downgrades: if the
  // slot already holds an equal-or-better tier, this is a no-op.
  void awardPropertyTile(String neighborhoodId, int slotIndex, PropertyTier tier) {
    final slots = state.neighborhoodSlots[neighborhoodId];
    if (slots == null || slotIndex < 0 || slotIndex >= slots.length) return;
    if (tier.index <= slots[slotIndex].index) return;

    final newSlots = Map<String, List<PropertyTier>>.from(state.neighborhoodSlots);
    final updated = List<PropertyTier>.from(slots);
    updated[slotIndex] = tier;
    newSlots[neighborhoodId] = updated;

    change(state.copyWith(neighborhoodSlots: newSlots));
  }

  // Awards a tier to the first empty slot in a neighborhood. Used by
  // modes that just need "give the player a property" without picking a
  // specific slot (e.g. Daily Estate Challenge results).
  void awardToFirstEmptySlot(String neighborhoodId, PropertyTier tier) {
    final slots = state.neighborhoodSlots[neighborhoodId];
    if (slots == null) return;
    final emptyIndex = slots.indexWhere((t) => !t.isOwned);
    if (emptyIndex == -1) return;
    awardPropertyTile(neighborhoodId, emptyIndex, tier);
  }
}

final portfolioProvider = StateNotifierProvider<PortfolioController, PortfolioData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return PortfolioController();
});
