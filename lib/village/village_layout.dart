import 'package:flutter/material.dart';

import '../explore/island_map.dart';
import '../villagers/villager_look.dart';

// What's left of the old angled Village view (removed in spec-22 C): where
// the middle of the letters is, what a special tile's outline looks like, and
// the drawn villager figure.

/// The middle of all letters as a cell; [emptyCell] (else the board's middle)
/// when there are none.
({int r, int c}) lettersCenter(List<String?> boardCells, int boardWidth, {int? emptyCell}) {
  var rs = 0, cs = 0, n = 0;
  for (var i = 0; i < boardCells.length; i++) {
    if (boardCells[i] == null) continue;
    rs += i ~/ boardWidth;
    cs += i % boardWidth;
    n++;
  }
  if (n == 0) {
    if (emptyCell != null) return (r: emptyCell ~/ boardWidth, c: emptyCell % boardWidth);
    final h = boardCells.length ~/ boardWidth;
    return (r: h ~/ 2, c: boardWidth ~/ 2);
  }
  return (r: (rs / n).round(), c: (cs / n).round());
}

/// Where the village opens: the letter you last built ([last]) while it is
/// still there, else the spot with the most letters round it, so you never
/// start on empty grass between two parts of a village.
int villageOpening(List<String?> boardCells, int boardWidth, {int? last, required int emptyCell}) {
  if (last != null && last >= 0 && last < boardCells.length && boardCells[last] != null) return last;
  final letters = [
    for (var i = 0; i < boardCells.length; i++)
      if (boardCells[i] != null) i,
  ];
  if (letters.isEmpty) return emptyCell;
  final mid = lettersCenter(boardCells, boardWidth);
  var best = letters.first, most = -1, near = 0;
  for (final i in letters) {
    final r = i ~/ boardWidth, c = i % boardWidth;
    var n = 0;
    for (var y = r - 4; y <= r + 4; y++) {
      if (y < 0 || y * boardWidth >= boardCells.length) continue;
      for (var x = c - 3; x <= c + 3; x++) {
        if (x >= 0 && x < boardWidth && boardCells[y * boardWidth + x] != null) n++;
      }
    }
    final d = (r - mid.r).abs() + (c - mid.c).abs();
    if (n > most || (n == most && d < near)) {
      best = i;
      most = n;
      near = d;
    }
  }
  return best;
}

/// A special tile not found yet (and a villager not met yet), drawn as a
/// faint outline through the fog.
class SpecialMarker {
  const SpecialMarker(this.cell, this.kind);
  final int cell;
  final SpecialKind kind;
}

/// The colour of an unfound special's outline.
Color specialMarkerColor(SpecialKind kind) => switch (kind) {
      SpecialKind.chest => const Color(0xFFFFC107),
      SpecialKind.goldenSquare => const Color(0xFFFFEB3B),
      SpecialKind.boulder => const Color(0xFF9E9E9E),
      SpecialKind.shrine => const Color(0xFFB06FFF),
      SpecialKind.landmark => const Color(0xFFFF8C42),
      SpecialKind.villager => const Color(0xFFE2557A),
      SpecialKind.lore => const Color(0xFF3FA7A0),
    };

/// A small villager standing with their feet at [base] (placeholder art).
void paintVillagerFigure(Canvas canvas, Offset base, String id, String name,
    {bool best = false, bool faded = false, double walk = 0, double facing = 1, double bob = 0, int? harbor}) {
  paintVillager(canvas, base, VillagerLook.of(id, harbor: harbor),
      best: best, faded: faded, walk: walk, facing: facing, bob: bob);
}
