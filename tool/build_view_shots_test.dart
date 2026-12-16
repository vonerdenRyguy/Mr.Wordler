import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/close_up.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/home_house.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/shop/shop_items.dart';
import 'package:namer_app/village/village_layout.dart';

import '../test/widget_test.dart' show loadAppFonts;

// A mock-up of one Build view: the village straight down, with the planet's
// ground and houses. build/shots/bv-*.png is the board part only.
//
// Ryan's village on the A53, copied off the phone (2026-12-15): word, row,
// column, down.
const _o = 445, _c = 239;
const _village = [
  ('WINGS', 0, 0, false), ('TAB', -1, 6, true), ('SLOT', 0, 4, true), ('LABOR', 1, 4, false), //
  ('RAVE', 1, 8, true), ('PAVE', 3, 6, false), ('PLUGS', 3, 6, true), ('STONE', 7, 6, false),
  ('TRAIL', 7, 7, true), ('MAIL', 11, 4, false), ('MUSE', 11, 4, true), ('FIVE', 14, 1, false),
  ('ELOPE', 7, 10, true), ('LODGE', 9, 9, false), ('ANT', 10, 12, false), ('GARB', 9, 12, true),
  ('GARDEN', 5, 13, true), ('BRIDGE', 12, 12, false), ('RAN', 12, 13, true), ('SIN', 14, 11, false),
  ('DROVE', 12, 15, true), ('VIDEO', 15, 15, false), ('GET', 11, 17, true), ('TRAIN', 13, 17, false),
  ('IODINE', 9, 21, true), ('ADO', 10, 19, false), ('IODINE', 12, 21, false), ('TOASTED', 6, 23, true),
  ('FOUR', 7, 22, false), ('MORE', 5, 25, true), ('MIT', 5, 25, false), ('NOT', 3, 27, true),
  ('FUN', 10, 25, true), ('ENTER', 12, 26, true), ('HUT', 14, 24, false), ('HAILED', 14, 24, true),
  ('SHELL', 17, 20, false),
];

// Made up: homes and buildings with nothing standing right behind them.
const _sample = [
  ('VAN', 0, 0, false), ('AREA', 1, 0, false), ('NET', 2, 0, false), ('AID', 1, 3, true), //
  ('WELL', 0, 6, false), ('LOW', 0, 9, true),
  ('HOUSE', 6, 0, false), ('SO', 6, 3, true), ('OAR', 6, 1, true),
  ('TO', 7, 7, false), ('ONE', 8, 7, false), ('BARN', 12, 0, false), ('FARM', 12, 6, false),
];

void main() {
  setUpAll(loadAppFonts);
  testWidgets('build view', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      final art = GlobeArt.loaded!;
      for (final (words, names) in [(_village, ['play', 'shore', 'far']), (_sample, ['sample'])]) {
      final letters = <int, String>{};
      final runs = <({String word, List<int> cells})>[];
      for (final (word, r, c, down) in words) {
        final cells = [for (var i = 0; i < word.length; i++) (_o + r + (down ? i : 0)) * kPlanetBoard + _c + c + (down ? 0 : i)];
        for (var i = 0; i < word.length; i++) {
          final was = letters[cells[i]];
          if (was != null && was != word[i]) throw StateError('$word meets $was');
          letters[cells[i]] = word[i];
        }
        if (const {'GARDEN', 'HUT', 'SHELL', 'WELL', 'HOUSE', 'BARN', 'FARM'}.contains(word)) runs.add((word: word, cells: cells));
      }
      final v = GlobeVillage(slot: 0, name: 'Ryan', letters: letters, buildingRuns: runs, buildings: const [], mine: true);
      final tint = tintRowFor([for (final i in kShopItems) if (i.color != null) i].map((i) => i.color!).reduce((a, b) =>
          HSLColor.fromColor(a).hue > 180 && HSLColor.fromColor(a).hue < 230 ? a : b));

      Future<void> shot(String name, double row, double col, double cell, {bool grid = true}) async {
        const size = Size(1080, 1416);
        final proj = FlatProjection(size: size, row: row, col: col, cell: cell);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..clipRect(Offset.zero & size);
        // The planet's own painted ground.
        final map = art.mapFor(const {0, 1, 2, 3, 4, 5, 6, 7});
        final k = map.width / kMapSpan;
        canvas.drawImageRect(
            map,
            Rect.fromLTWH((col - kMapFrom) * k, (row - kMapFrom) * k, size.width / cell * k, size.height / cell * k),
            Offset.zero & size,
            Paint()..filterQuality = FilterQuality.high);
        final r0 = row.floor(), c0 = col.floor(), r1 = (row + size.height / cell).ceil(), c1 = (col + size.width / cell).ceil();
        bool land(int r, int c) => bandAt(r, c) != Band.deep;
        // Squares to play on, only just there.
        if (grid) {
          final line = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = const Color(0x3DFFFFFF);
          for (var r = r0; r < r1; r++) {
            for (var c = c0; c < c1; c++) {
              if (!land(r, c) || letters.containsKey(r * kPlanetBoard + c)) continue;
              canvas.drawRRect(
                  RRect.fromRectAndRadius((proj.at(r + 0.0, c + 0.0) & Size.square(cell)).deflate(cell * 0.045), Radius.circular(cell * 0.16)), line);
            }
          }
        }
        // Grass and flowers.
        for (var r = r0; r < r1; r++) {
          for (var c = c0; c < c1; c++) {
            final hash = (r * 73856093 ^ c * 19349663) & 0x7fffffff;
            final n = (hash >> 7) % 100;
            if (!land(r, c) || letters.containsKey(r * kPlanetBoard + c)) continue;
            final kind = groundBitFor(bandAt(r, c), n);
            if (kind < 0) continue;
            final p = proj.at(r + 0.45 + (hash % 5) / 10, c + 0.3 + (hash % 5) / 10);
            final w = cell * 0.42;
            canvas.drawImageRect(groundBits(), Rect.fromLTWH(kind * kBitCell, 0, kBitCell, kBitCell),
                Rect.fromLTWH(p.dx - w / 2, p.dy - w, w, w), Paint()..filterQuality = FilterQuality.medium);
          }
        }
        final houses = <TownThing>[
          for (final h in blockHomesOf(v)) if (HomeHouse.of(proj, v, h) case final t?) t,
          for (final r in runs) if (WordHouse.of(proj, v, r) case final t?) t,
        ];
        final walls = wallsOfVillage(v);
        int colorOf(int c) => walls[c] ?? tint;
        // Shadows first, all together.
        final shade = Paint()
          ..color = const Color(0x38203010)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.07);
        for (final c in letters.keys) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  proj.at(c ~/ kPlanetBoard + 0.16, c % kPlanetBoard + 0.06) & Size.square(cell), Radius.circular(cell * 0.2)),
              shade);
        }
        for (final h in houses) {
          canvas.drawRect(Rect.fromPoints(h.at(-h.wide / 2 + 0.1, h.foot + h.deep), h.at(h.wide / 2 + 0.22, -0.1)), shade);
        }
        // Far to near.
        final byRow = <(double, void Function())>[
          for (final e in letters.entries)
            if (!houses.any((h) => h.contains(e.key)))
              (
                // Beside a house: after it, so its painted shadow stays off.
                [
                  e.key ~/ kPlanetBoard + 0.5,
                  for (final h in houses)
                    if (e.key ~/ kPlanetBoard >= h.row && e.key ~/ kPlanetBoard < h.row + h.rows) h.row + h.rows - 0.2,
                ].reduce((a, b) => a > b ? a : b),
                () {
                  final at = proj.at((e.key ~/ kPlanetBoard).toDouble(), (e.key % kPlanetBoard).toDouble());
                  final top = (at & Size.square(cell)).deflate(cell * 0.02);
                  // A little front edge, like the tiles on the rack.
                  canvas.drawRRect(
                      RRect.fromRectAndRadius(top.shift(Offset(0, cell * 0.09)), Radius.circular(cell * 0.17)),
                      Paint()..color = HSLColor.fromColor(const Color(0xFF8DB9DE)).withLightness(0.58).toColor());
                  canvas.save();
                  canvas.clipRRect(RRect.fromRectAndRadius(top, Radius.circular(cell * 0.17)));
                  canvas.drawImageRect(
                      blockSheet(),
                      Rect.fromLTWH((e.value.codeUnitAt(0) - 65) * kBlockCell, colorOf(e.key) * kBlockCell, kBlockCell, kBlockCell).deflate(2),
                      top,
                      Paint()..filterQuality = FilterQuality.medium);
                  canvas.restore();
                }
              ),
          for (final h in houses) (h.row + h.rows - (h is HomeHouse ? 0.3 : 0.4), () => h.paint(canvas, colorOf: colorOf)),
        ]..sort((a, b) => a.$1.compareTo(b.$1));
        for (final t in byRow) {
          t.$2();
        }
        for (final (id, r, c) in names.contains('sample') ? const [('v0', 4.6, 6.2), ('v3', 10.4, 5.0)] : const [('v0', 13.4, 9.5), ('v3', 10.2, 16.3), ('v5', 16.2, 23.2)]) {
          final p = proj.at(_o + r, _c + c);
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.scale(cell / 34);
          paintVillagerFigure(canvas, Offset.zero, id, '');
          canvas.restore();
        }
        final image = await rec.endRecording().toImage(1080, 1416);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/bv-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      }

      if (names.contains('sample')) {
        await shot('sample', _o - 2.3, _c - 0.6, 96);
      } else {
        await shot('play', _o + 2.6, _c + 7.4, 98);
        await shot('shore', _o + 8.4, _c + 17.4, 98);
        await shot('far', _o - 5.0, _c - 1.0, 36, grid: false);
      }
      }
    });
  });
}
