import 'grid_config.dart';
import 'tile_location.dart';

// Immutable snapshot of one grid game's board/rack/pool. Board and rack are
// kept as separate lists (rather than one combined list with a hardcoded
// split index, as the original single-mode implementation did) so board
// size can vary freely per mode (10x10 for most modes, a larger pannable
// grid for Infinite Estate) without any index-arithmetic assumptions
// leaking into the game logic.
/// The most letters the letter bag holds (Ryan, 2026-12-25). An older, fuller
/// bag keeps what it has; nothing more goes in until it is below this.
const kBagSize = 20;

class GridGameState {
  final GridConfig config;
  final List<String?> boardCells;
  final List<String?> rackCells;

  // Remaining draw pool (letters not yet dealt to the rack).
  final List<String> pool;

  // Every letter ever dealt to this game (initial deal + any trade-ins/
  // refills). Used by finite modes to know when "the pool is empty" (every
  // dealt letter is on the board).
  final List<String> dealtLetters;

  // The letter bag: letters that are the player's but don't fit the rack (put
  // back from the board, gifts, the Well). They stay until the player uses
  // them, straight from the bag onto the board.
  final List<String> bag;

  const GridGameState({
    required this.config,
    required this.boardCells,
    required this.rackCells,
    required this.pool,
    required this.dealtLetters,
    this.bag = const [],
  });

  /// The letter at [at], or null when nothing is there (any more).
  String? letterAt(TileLocation at) {
    final cells = switch (at.zone) {
      TileZone.board => boardCells,
      TileZone.rack => rackCells,
      TileZone.bag => bag,
    };
    return at.index < cells.length ? cells[at.index] : null;
  }

  int get filledBoardCount => boardCells.where((c) => c != null).length;

  // True once every letter this game has ever dealt out is placed on the
  // board -- the finite-mode "emptied the pool" win condition.
  bool get isPoolEmptied =>
      dealtLetters.isNotEmpty && filledBoardCount == dealtLetters.length;

  GridGameState copyWith({
    List<String?>? boardCells,
    List<String?>? rackCells,
    List<String>? pool,
    List<String>? dealtLetters,
    List<String>? bag,
  }) {
    return GridGameState(
      config: config,
      boardCells: boardCells ?? this.boardCells,
      rackCells: rackCells ?? this.rackCells,
      pool: pool ?? this.pool,
      dealtLetters: dealtLetters ?? this.dealtLetters,
      bag: bag ?? this.bag,
    );
  }
}
