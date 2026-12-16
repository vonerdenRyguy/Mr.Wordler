import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../explore/fog.dart';
import '../game/board_grid.dart';
import '../game/board_scene.dart';
import '../game/board_turn.dart';
import '../game/letter_tile.dart';
import '../village/block_homes.dart';
import 'close_up.dart';
import 'globe_art.dart';
import 'globe_painter.dart';
import 'home_house.dart';
import 'planet.dart';
import 'town_sheet.dart';

const _n = kPlanetBoard;

/// The Build view's land and houses: the very pictures the planet uses, seen
/// from straight above.
class BuildScene extends BoardScene {
  BuildScene({
    required this.art,
    required this.slot,
    required this.land,
    required this.runs,
    required this.homes,
    required this.onHouse,
    this.fog,
    this.waiting = const [],
    this.drop,
  });

  final GlobeArt art;

  /// Whose harbor it is, and the harbors that are land and not open sea.
  final int slot;
  final Set<int> land;

  /// Building words standing, and the villager homes.
  final List<({String word, List<int> cells})> runs;
  final List<BlockHome> homes;

  /// One pixel a square (see [fogPicture]); null until it is ready.
  final ui.Image? fog;

  /// Houses whose moment hasn't come yet: still only letters.
  final List<List<int>> waiting;

  /// The one dropping in now.
  final ({List<int> cells, double t})? drop;

  final void Function(int index) onHouse;

  bool _held(List<int> cells) {
    bool same(List<int> other) => other.length == cells.length && other.toSet().containsAll(cells);
    return (drop != null && same(drop!.cells)) || waiting.any(same);
  }

  late final _standingRuns = [
    for (final r in runs)
      if (kTownSheet.containsKey('${r.word}_a') && !_held(r.cells)) r,
  ];
  late final _standingHomes = [
    for (final h in homes)
      if (!_held(h.cells)) h,
  ];

  // Letter squares -> the houses they are in.
  late final _at = () {
    final out = <int, List<({String? word, List<int> cells})>>{};
    for (final r in _standingRuns) {
      for (final c in r.cells) {
        (out[c] ??= []).add((word: r.word, cells: r.cells));
      }
    }
    for (final h in _standingHomes) {
      for (final c in h.cells) {
        (out[c] ??= []).add((word: null, cells: h.cells));
      }
    }
    return out;
  }();

  // Nothing missing: between a letter leaving and the words being read again,
  // a house must not be drawn with a hole in it.
  static bool _whole(List<String?> letters, String? word, List<int> cells) {
    for (var i = 0; i < cells.length; i++) {
      final l = letters[cells[i]];
      if (l == null || (word != null && l != word[i])) return false;
    }
    return true;
  }

  @override
  bool covers(List<String?> letters, int index) => _at[index]?.any((h) => _whole(letters, h.word, h.cells)) ?? false;

  @override
  void tapHouse(int index) => onHouse(index);

  @override
  CustomPainter ground(BoardWindow window) => _GroundPainter(window, art.mapFor(land), fog);

  @override
  CustomPainter houses(BoardWindow window, List<String?> letters) => _HousesPainter(this, window, letters, false);

  @override
  CustomPainter? dropping(BoardWindow window, List<String?> letters) =>
      drop == null ? null : _HousesPainter(this, window, letters, true);
}

/// The Hush over the land, one pixel a square, softened when it is stretched
/// over the board. [closed]: squares under Cloud Cap's closed clouds. [sea]:
/// never covered.
Future<ui.Image> fogPicture(FogMap fog, {required bool Function(int) closed, required Uint8List sea}) {
  final alpha = Uint8List(_n * _n);
  for (var i = 0; i < alpha.length; i++) {
    // A little uneven, like the puffs on the planet.
    if (sea[i] == 0) alpha[i] = 222 + (((i % _n ~/ 2) * 73856093 ^ (i ~/ _n ~/ 2) * 19349663) >> 4) % 28;
  }
  final clear = fog.clearedCells.toList();
  for (final i in clear) {
    final c = i % _n;
    for (final d in const [-_n - 1, -_n, -_n + 1, -1, 1, _n - 1, _n, _n + 1]) {
      final j = i + d;
      if (j < 0 || j >= alpha.length || (j % _n - c).abs() > 1) continue;
      if (sea[j] == 0) alpha[j] = 92; // the edge, where letters may go
    }
  }
  for (final i in clear) {
    alpha[i] = 0;
  }
  for (var i = 0; i < alpha.length; i++) {
    if (sea[i] == 0 && closed(i)) alpha[i] = 246;
  }
  // Softened across and down, so it ends in a drift and not in stairs.
  for (final step in const [1, _n]) {
    final from = Uint8List.fromList(alpha);
    for (var i = 2 * step; i < alpha.length - 2 * step; i++) {
      alpha[i] = (from[i - 2 * step] + 2 * from[i - step] + 2 * from[i] + 2 * from[i + step] + from[i + 2 * step]) ~/ 8;
    }
  }
  final px = Uint8List(_n * _n * 4);
  for (var i = 0; i < alpha.length; i++) {
    final a = alpha[i];
    if (a == 0) continue;
    px[i * 4] = 0xE4 * a ~/ 255;
    px[i * 4 + 1] = 0xEB * a ~/ 255;
    px[i * 4 + 2] = 0xF7 * a ~/ 255;
    px[i * 4 + 3] = a;
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, _n, _n, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.window, this.map, this.fog);

  final BoardWindow window;
  final ui.Image map;
  final ui.Image? fog;

  @override
  void paint(Canvas canvas, Size size) {
    final w = window, cell = w.cell;
    final proj = FlatProjection(size: size, cell: cell, turn: w.turn);
    canvas.save();
    canvas.clipRect(w.rect);
    canvas.drawRect(w.rect, Paint()..color = const Color(0xFF2383CF));
    // From here on in board squares, turned as the board is.
    final o = proj.at(0, 0), x = proj.at(0, 1) - o, y = proj.at(1, 0) - o;
    canvas.save();
    canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
    canvas.drawImageRect(map, Offset.zero & Size(map.width.toDouble(), map.height.toDouble()),
        const Rect.fromLTWH(kMapFrom, kMapFrom, kMapSpan, kMapSpan), Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
    if (!w.far) _bits(canvas, proj);
    if (fog case final fog?) {
      canvas.save();
      canvas.transform(Float64List.fromList([x.dx, x.dy, 0, 0, y.dx, y.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
      canvas.drawImageRect(fog, const Rect.fromLTWH(0, 0, _n + 0.0, _n + 0.0), const Rect.fromLTWH(0, 0, _n + 0.0, _n + 0.0),
          Paint()..filterQuality = FilterQuality.medium);
      canvas.restore();
    }
    if (!w.far) _grid(canvas);
    canvas.restore();
  }

  // Grass, flowers, pebbles and shells, on the same squares as the planet's.
  void _bits(Canvas canvas, FlatProjection proj) {
    final w = window;
    final transforms = <RSTransform>[], rects = <Rect>[];
    for (var r = w.firstRow; r < w.lastRow; r++) {
      for (var c = w.firstCol; c < w.lastCol; c++) {
        final b = boardOfScreen(r, c, w.turn, _n);
        final hash = (b.row * 73856093 ^ b.col * 19349663) & 0x7fffffff;
        final n = (hash >> 7) % 100;
        if (n >= 26) continue;
        final band = bandAt(b.row, b.col);
        if (band == Band.deep) continue;
        final kind = groundBitFor(band, n);
        if (kind < 0) continue;
        transforms.add(RSTransform.fromComponents(
          rotation: 0,
          scale: w.cell * 0.46 / kBitCell,
          anchorX: kBitCell / 2,
          anchorY: kBitCell * 0.9,
          translateX: (c + 0.3 + (hash % 5) / 10) * w.cell,
          translateY: (r + 0.5 + (hash % 4) / 10) * w.cell,
        ));
        rects.add(Rect.fromLTWH(kind * kBitCell, 0, kBitCell, kBitCell));
      }
    }
    if (transforms.isEmpty) return;
    canvas.drawAtlas(groundBits(), transforms, rects, null, null, null, Paint()..filterQuality = FilterQuality.medium);
  }

  void _grid(Canvas canvas) {
    final w = window, cell = w.cell, a = w.rect;
    final bold = w.grid == BoardGridStyle.bold;
    switch (w.grid) {
      case BoardGridStyle.off:
        return;
      case BoardGridStyle.dots:
        final points = [
          for (var r = w.firstRow; r <= w.lastRow; r++)
            for (var c = w.firstCol; c <= w.lastCol; c++) Offset(c * cell, r * cell),
        ];
        canvas.drawPoints(
            ui.PointMode.points,
            points,
            Paint()
              ..color = const Color(0x8C3B4A22)
              ..strokeCap = StrokeCap.round
              ..strokeWidth = (cell * 0.1).clamp(2.6, 5.2));
      case BoardGridStyle.soft:
      case BoardGridStyle.bold:
        // A dark line beside a light one shows on grass, sand, sea and fog.
        final points = [
          for (var c = w.firstCol; c <= w.lastCol; c++) ...[Offset(c * cell, a.top), Offset(c * cell, a.bottom)],
          for (var r = w.firstRow; r <= w.lastRow; r++) ...[Offset(a.left, r * cell), Offset(a.right, r * cell)],
        ];
        canvas.drawPoints(
            ui.PointMode.lines,
            points,
            Paint()
              ..color = bold ? const Color(0x703B4A22) : const Color(0x293B4A22)
              ..strokeWidth = bold ? 1.8 : 1.1);
        canvas.drawPoints(
            ui.PointMode.lines,
            [for (final p in points) p.translate(1, 1)],
            Paint()
              ..color = bold ? const Color(0x73FFFFFF) : const Color(0x4DFFFFFF)
              ..strokeWidth = 1.0);
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.window != window || old.map != map || old.fog != fog;
}

class _HousesPainter extends CustomPainter {
  _HousesPainter(this.scene, this.window, this.letters, this.falling);

  final BuildScene scene;
  final BoardWindow window;
  final List<String?> letters;

  /// Only the one dropping in.
  final bool falling;

  @override
  void paint(Canvas canvas, Size size) {
    final s = scene, drop = s.drop;
    bool dropped(List<int> cells) => drop != null && cells.length == drop.cells.length && drop.cells.toSet().containsAll(cells);
    final runs = falling ? [for (final r in s.runs) if (dropped(r.cells)) r] : s._standingRuns;
    final homes = falling ? [for (final h in s.homes) if (dropped(h.cells)) h] : s._standingHomes;
    if (runs.isEmpty && homes.isEmpty) return;
    final village = GlobeVillage(
      slot: s.slot,
      name: '',
      letters: {for (var i = 0; i < letters.length; i++) if (letters[i] case final l?) i: l},
      buildingRuns: s.runs,
    );
    final proj = FlatProjection(size: size, cell: window.cell, turn: window.turn);
    final rise = falling ? drop!.t : 1.0;
    final things = <TownThing>[
      for (final r in runs)
        if (BuildScene._whole(letters, r.word, r.cells))
          if (WordHouse.of(proj, village, r, rise: rise, fall: window.cell * 5) case final h?) h,
      for (final h in homes)
        if (BuildScene._whole(letters, null, h.cells))
          if (HomeHouse.of(proj, village, h, rise: rise) case final h?) h,
    ]..removeWhere((h) => !falling && !h.outline.getBounds().inflate(window.cell * 3).overlaps(window.rect));
    things.sort((a, b) => b.front.compareTo(a.front));
    final walls = wallsOfVillage(village);
    final plain = tintRowFor(LetterTile.faceTint);
    for (final h in things) {
      h.paint(canvas, colorOf: (c) => walls[c] ?? plain);
    }
  }

  @override
  bool shouldRepaint(_HousesPainter old) =>
      old.scene != scene || old.window != window || !identical(old.letters, letters);
}
