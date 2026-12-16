// spec-41: a harbor's Words view draws the board turned by the harbor's
// quarter turns, so its Peak is up and words read the way `readingOf`
// (word_runs.dart) reads them: at turn 1 a board column's bottom-to-top goes
// left to right. (Until 2026-12-15 turns 1 and 3 were drawn the other way
// round, upside down.) Turn 0 changes nothing. Letters are never turned, only where each square sits.

/// Where the board square ([row], [col]) of an [n] x [n] board sits on screen
/// when the board is drawn turned by [turn] quarter turns.
({int row, int col}) screenOfBoard(int row, int col, int turn, int n) {
  var r = row, c = col;
  for (var k = turn % 4; k > 0; k--) {
    final nc = n - 1 - r;
    r = c;
    c = nc;
  }
  return (row: r, col: c);
}

/// The board square shown at screen square ([row], [col]): [screenOfBoard]
/// undone.
({int row, int col}) boardOfScreen(int row, int col, int turn, int n) {
  var r = row, c = col;
  for (var k = turn % 4; k > 0; k--) {
    final nr = n - 1 - c;
    c = r;
    r = nr;
  }
  return (row: r, col: c);
}

/// The board index shown at screen square ([row], [col]).
int boardIndexAtScreen(int row, int col, int turn, int n) {
  if (turn % 4 == 0) return row * n + col;
  final b = boardOfScreen(row, col, turn, n);
  return b.row * n + b.col;
}
