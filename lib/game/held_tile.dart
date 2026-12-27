import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'grid_game_state.dart';
import 'grid_providers.dart';
import 'tile_location.dart';

/// The letter picked up with a tap, waiting for a tap on a square. Dragging
/// asks a lot of small and old hands, so every letter moves both ways.
class HeldTileNotifier extends StateNotifier<TileLocation?> {
  HeldTileNotifier() : super(null);

  /// A tap on a letter: hold it, or let go of the one already held.
  void toggle(TileLocation at) => state = state == at ? null : at;

  void hold(TileLocation at) => state = at;

  void letGo() => state = null;

  // The held letter went somewhere else (dragged, swapped, a new round).
  void onStateChanged(GridGameState? before, GridGameState now) {
    final at = state;
    if (at == null) return;
    final letter = now.letterAt(at);
    // A used bag letter leaves a gap the next one slides into: let go then too.
    final bagMoved = at.zone == TileZone.bag && before != null && before.bag.length != now.bag.length;
    if (letter == null || bagMoved || (before != null && before.letterAt(at) != letter)) state = null;
  }
}

/// The letter or square Mr. W is pointing at while a new player spells their
/// first word; null: nothing. The village has its own copy.
final guideSpotProvider = StateProvider<TileLocation?>((ref) => null, dependencies: const []);

final heldTileProvider = StateNotifierProvider.autoDispose<HeldTileNotifier, TileLocation?>((ref) {
  final held = HeldTileNotifier();
  ref.listen<GridGameState>(gridGameControllerProvider, held.onStateChanged);
  return held;
}, dependencies: [gridGameControllerProvider]);
