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

/// What the village's board is drawn on and in (Ryan, 2026-12-15: one Build
/// view with the planet's look). Every painter works in the board's own
/// pixels. The letters themselves stay tiles you can pick up.
abstract class BoardScene {
  const BoardScene();

  /// The land, the fog and the grid, under everything.
  CustomPainter ground(BoardWindow window);

  /// Houses, under the plain letters, so no letter is ever hidden.
  CustomPainter houses(BoardWindow window, List<String?> letters);

  /// A house just dropping into place, over the letters (null: none).
  CustomPainter? dropping(BoardWindow window, List<String?> letters);

  /// Whether the letter on [index] is part of a house's picture.
  bool covers(List<String?> letters, int index);

  /// A letter in a house was tapped.
  void tapHouse(int index);
}
