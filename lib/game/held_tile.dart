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
    String? letterIn(GridGameState s) {
      final cells = at.zone == TileZone.board ? s.boardCells : s.rackCells;
      return at.index < cells.length ? cells[at.index] : null;
    }

    final letter = letterIn(now);
    if (letter == null || (before != null && letterIn(before) != letter)) state = null;
  }
}

final heldTileProvider = StateNotifierProvider.autoDispose<HeldTileNotifier, TileLocation?>((ref) {
  final held = HeldTileNotifier();
  ref.listen<GridGameState>(gridGameControllerProvider, held.onStateChanged);
  return held;
}, dependencies: [gridGameControllerProvider]);
