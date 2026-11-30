import 'dart:math' as math;

import 'planet.dart';

// spec-19: a village slides, as one piece, from one harbor to another. It
// never turns (turning would make words read backwards).

/// Whether ([row], [col]) is sea for a village whose family holds the harbors
/// in [slots]: the Deep, or the open bay of a harbor nobody holds.
bool isSeaFor(int row, int col, Set<int> slots) => bandAt(row, col) == Band.deep || isBay(row, col, slots);

/// The board cell [dRow] rows and [dCol] columns from [cell]; null when that is
/// off the board.
int? shiftedCell(int cell, int dRow, int dCol) {
  final r = cell ~/ kPlanetBoard + dRow, c = cell % kPlanetBoard + dCol;
  if (r < 0 || c < 0 || r >= kPlanetBoard || c >= kPlanetBoard) return null;
  return r * kPlanetBoard + c;
}

/// How far a village moves from harbor [from] to harbor [to], one offset for
/// everything. It starts as the difference between the two harbors, slides
/// inland until every letter in [letters] stands on land ([landSlots] and [to]
/// count as land), and along the shore until there is a one-square gap to
/// every letter in [avoid]. [keepOnBoard] (cleared fog, squares ever used)
/// stays on the board when any such place exists.
({int dRow, int dCol}) slideOffset({
  required Iterable<int> letters,
  required int from,
  required int to,
  Set<int> landSlots = const {},
  Set<int> avoid = const {},
  Iterable<int> keepOnBoard = const [],
}) {
  final a = harborCell(from), b = harborCell(to);
  final baseRow = b ~/ kPlanetBoard - a ~/ kPlanetBoard;
  final baseCol = b % kPlanetBoard - a % kPlanetBoard;
  final base = (dRow: baseRow, dCol: baseCol);
  final cells = [for (final i in letters) (i ~/ kPlanetBoard, i % kPlanetBoard)];
  if (cells.isEmpty) return base;
  final land = {...landSlots, to};
  final angle = slotAngle(to);
  // Inland is towards the Lantern; along the shore is square to that.
  final inRow = -math.cos(angle), inCol = -math.sin(angle);
  final alongRow = -math.sin(angle), alongCol = math.cos(angle);

  var minRow = kPlanetBoard, maxRow = -1, minCol = kPlanetBoard, maxCol = -1;
  for (final i in keepOnBoard) {
    final r = i ~/ kPlanetBoard, c = i % kPlanetBoard;
    minRow = math.min(minRow, r);
    maxRow = math.max(maxRow, r);
    minCol = math.min(minCol, c);
    maxCol = math.max(maxCol, c);
  }
  bool boxFits(int dRow, int dCol) =>
      maxRow < 0 ||
      (minRow + dRow >= 0 && maxRow + dRow < kPlanetBoard && minCol + dCol >= 0 && maxCol + dCol < kPlanetBoard);

  bool onLand(int dRow, int dCol) {
    for (final (r, c) in cells) {
      if (isSeaFor(r + dRow, c + dCol, land)) return false;
    }
    return true;
  }

  bool gapKept(int dRow, int dCol) {
    if (avoid.isEmpty) return true;
    for (final (r, c) in cells) {
      for (var y = -1; y <= 1; y++) {
        for (var x = -1; x <= 1; x++) {
          if (avoid.contains((r + dRow + y) * kPlanetBoard + c + dCol + x)) return false;
        }
      }
    }
    return true;
  }

  // First keeping all the cleared land on the board, then (never expected)
  // the letters alone.
  for (final strict in const [true, false]) {
    for (var step = 0; step <= 400; step++) {
      // 0, 1, -1, 2, -2 ... squares along the shore.
      final along = step.isOdd ? (step + 1) ~/ 2 : -(step ~/ 2);
      for (var up = 0; up <= 220; up++) {
        final dRow = baseRow + (along * alongRow + up * inRow).round();
        final dCol = baseCol + (along * alongCol + up * inCol).round();
        if (!onLand(dRow, dCol)) continue;
        // The first place on land this far along; if it is too close to
        // family, or pushes cleared land off the board, try further along.
        if (gapKept(dRow, dCol) && (!strict || boxFits(dRow, dCol))) return (dRow: dRow, dCol: dCol);
        break;
      }
    }
  }
  return base;
}
