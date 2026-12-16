import 'package:flutter/material.dart';

import 'board_grid.dart';

/// The squares of the lazy board that are on screen (screen rows and columns).
@immutable
class BoardWindow {
  const BoardWindow({
    required this.firstRow,
    required this.lastRow,
    required this.firstCol,
    required this.lastCol,
    required this.cell,
    required this.turn,
    this.grid = BoardGridStyle.off,
    this.far = false,
  });

  final int firstRow, lastRow, firstCol, lastCol;

  /// Pixels a square is, before the board's own zoom.
  final double cell;
  final int turn;
  final BoardGridStyle grid;

  /// Zoomed out so far that small things on the ground are left out.
  final bool far;

  Rect get rect => Rect.fromLTRB(firstCol * cell, firstRow * cell, lastCol * cell, lastRow * cell);

  @override
  bool operator ==(Object other) =>
      other is BoardWindow &&
      other.firstRow == firstRow &&
      other.lastRow == lastRow &&
      other.firstCol == firstCol &&
      other.lastCol == lastCol &&
      other.cell == cell &&
      other.turn == turn &&
      other.grid == grid &&
      other.far == far;

  @override
  int get hashCode => Object.hash(firstRow, lastRow, firstCol, lastCol, cell, turn, grid, far);
}

/// What the village's board is drawn on and in (Ryan, 2026-12-15: one simple
/// Build view on the planet's land; the houses themselves are for the planet).
/// Every painter works in the board's own pixels. The letters stay tiles.
abstract class BoardScene {
  const BoardScene();

  /// The land, the fog and the grid, under everything.
  CustomPainter ground(BoardWindow window);

  /// The mats under the letters of homes and building words.
  CustomPainter mats(BoardWindow window, List<String?> letters);

  /// What says which is which, over the letters.
  CustomPainter badges(BoardWindow window, List<String?> letters);
}
