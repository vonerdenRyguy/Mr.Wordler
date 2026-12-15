import 'package:flutter/material.dart';

import 'board_turn.dart';

// Sprint 1: the Words (build) view's grid, picked in Settings or with the
// grid button above the board, and a faint glow along the borders between
// regions (Sunny Shore, Meadow, ...) that shows whether the grid is on or off.

/// How the squares of the Words board are marked out.
enum BoardGridStyle {
  /// No lines: only the ground and the letters.
  off,

  /// Thin, faint lines (the look the board always had).
  soft,

  /// Darker, thicker lines, easy to count squares by.
  bold,

  /// A small dot at each corner instead of lines.
  dots;

  String get label => switch (this) {
        BoardGridStyle.off => 'Off',
        BoardGridStyle.soft => 'Soft',
        BoardGridStyle.bold => 'Bold',
        BoardGridStyle.dots => 'Dots',
      };

  /// The style after this one, for the grid button (round and round).
  BoardGridStyle get next => BoardGridStyle.values[(index + 1) % BoardGridStyle.values.length];

  static BoardGridStyle fromName(String? name) =>
      BoardGridStyle.values.where((s) => s.name == name).firstOrNull ?? BoardGridStyle.soft;
}

/// The squares on screen whose right / bottom edge is a region border: the
/// region of the square (by [regionOf], null for none, such as the sea)
/// differs from its neighbour's and neither is null. In screen rows and
/// columns, so a turned board (spec-41) glows where it is drawn.
({List<(int, int)> right, List<(int, int)> below}) regionEdges({
  required int firstRow,
  required int lastRow,
  required int firstCol,
  required int lastCol,
  required int boardWidth,
  required int boardHeight,
  required int turn,
  required int? Function(int index) regionOf,
}) {
  final right = <(int, int)>[];
  final below = <(int, int)>[];
  // One extra row and column so a border just off the edge of view still
  // draws its half that is in view.
  final r1 = (lastRow + 1).clamp(0, boardHeight);
  final c1 = (lastCol + 1).clamp(0, boardWidth);
  final r0 = (firstRow - 1).clamp(0, boardHeight);
  final c0 = (firstCol - 1).clamp(0, boardWidth);
  final rows = r1 - r0, cols = c1 - c0;
  if (rows <= 0 || cols <= 0) return (right: right, below: below);
  // Each square's region once.
  final regions = List<int?>.filled(rows * cols, null);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      regions[r * cols + c] = regionOf(boardIndexAtScreen(r0 + r, c0 + c, turn, boardWidth));
    }
  }
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final here = regions[r * cols + c];
      if (here == null) continue;
      if (c + 1 < cols) {
        final there = regions[r * cols + c + 1];
        if (there != null && there != here) right.add((r0 + r, c0 + c));
      }
      if (r + 1 < rows) {
        final there = regions[(r + 1) * cols + c];
        if (there != null && there != here) below.add((r0 + r, c0 + c));
      }
    }
  }
  return (right: right, below: below);
}

/// The soft gold of a region border.
const kRegionGlow = Color(0xFFFFE9A8);

/// Paints the ground, the grid lines (or dots) under the letters.
class BoardGridPainter extends CustomPainter {
  BoardGridPainter({
    required this.style,
    required this.cell,
    required this.ground,
    required this.line,
    required this.firstRow,
    required this.lastRow,
    required this.firstCol,
    required this.lastCol,
  });

  final BoardGridStyle style;
  final double cell;
  final Color ground;
  final Color line;
  final int firstRow, lastRow, firstCol, lastCol;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(firstCol * cell, firstRow * cell, lastCol * cell, lastRow * cell);
    canvas.drawRect(area, Paint()..color = ground);
    switch (style) {
      case BoardGridStyle.off:
        return;
      case BoardGridStyle.soft:
      case BoardGridStyle.bold:
        final bold = style == BoardGridStyle.bold;
        final paint = Paint()
          ..color = line.withOpacity(bold ? 0.55 : 0.25)
          ..strokeWidth = bold ? 1.6 : 1.0;
        for (var c = firstCol; c <= lastCol; c++) {
          canvas.drawLine(Offset(c * cell, area.top), Offset(c * cell, area.bottom), paint);
        }
        for (var r = firstRow; r <= lastRow; r++) {
          canvas.drawLine(Offset(area.left, r * cell), Offset(area.right, r * cell), paint);
        }
      case BoardGridStyle.dots:
        final paint = Paint()..color = line.withOpacity(0.5);
        final radius = (cell * 0.045).clamp(1.2, 2.6);
        for (var r = firstRow; r <= lastRow; r++) {
          for (var c = firstCol; c <= lastCol; c++) {
            canvas.drawCircle(Offset(c * cell, r * cell), radius, paint);
          }
        }
    }
  }

  @override
  bool shouldRepaint(BoardGridPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.cell != cell ||
      oldDelegate.ground != ground ||
      oldDelegate.line != line ||
      oldDelegate.firstRow != firstRow ||
      oldDelegate.lastRow != lastRow ||
      oldDelegate.firstCol != firstCol ||
      oldDelegate.lastCol != lastCol;
}

/// A faint glow along each region border, over the letters (they sit 2 px
/// inside their squares, so the glow runs in the gaps between them).
class RegionGlowPainter extends CustomPainter {
  RegionGlowPainter({required this.edges, required this.cell, this.color = kRegionGlow});

  final ({List<(int, int)> right, List<(int, int)> below}) edges;
  final double cell;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (edges.right.isEmpty && edges.below.isEmpty) return;
    final path = Path();
    for (final (r, c) in edges.right) {
      path
        ..moveTo((c + 1) * cell, r * cell)
        ..lineTo((c + 1) * cell, (r + 1) * cell);
    }
    for (final (r, c) in edges.below) {
      path
        ..moveTo(c * cell, (r + 1) * cell)
        ..lineTo((c + 1) * cell, (r + 1) * cell);
    }
    final w = (cell * 0.16).clamp(3.0, 9.0);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w
        ..color = color.withOpacity(0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (w / 3).clamp(1.0, 2.5)
        ..color = color.withOpacity(0.7),
    );
  }

  @override
  bool shouldRepaint(RegionGlowPainter oldDelegate) => oldDelegate.cell != cell || oldDelegate.color != color || !_same(oldDelegate.edges, edges);

  static bool _same(({List<(int, int)> right, List<(int, int)> below}) a,
      ({List<(int, int)> right, List<(int, int)> below}) b) {
    if (a.right.length != b.right.length || a.below.length != b.below.length) return false;
    for (var i = 0; i < a.right.length; i++) {
      if (a.right[i] != b.right[i]) return false;
    }
    for (var i = 0; i < a.below.length; i++) {
      if (a.below[i] != b.below[i]) return false;
    }
    return true;
  }
}
