import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'planet.dart';

// What the roads on the planet are paved with (Ryan, 2026-12-25): every square
// is a tile with the letter that made it, like the tiles you build with, in its
// region's own colour. Driftwood boards, log slices and cobbles were tried the
// same day and were too busy to read: all tiles are one plain shape, straight
// and evenly spaced. It is one picture, drawn once, so a whole town's roads are
// two draw calls.

const double kStoneCell = 88;

typedef _Look = ({Color edge, Color road, Color side, Color top, Color ink});

const _looks = <Band, _Look>{
  Band.sunnyShore: (
    edge: Color(0xFFC9A063), road: Color(0xFFE3C084), side: Color(0xFFCBA56A), top: Color(0xFFFFF3D9), ink: Color(0xFF4A3523)),
  Band.meadow: (
    edge: Color(0xFFB98F55), road: Color(0xFFD9B074), side: Color(0xFFBF945A), top: Color(0xFFFCEFD2), ink: Color(0xFF4A3523)),
  Band.whisperWoods: (
    edge: Color(0xFF5E4226), road: Color(0xFF80603A), side: Color(0xFFB98A52), top: Color(0xFFF0D3A0), ink: Color(0xFF412A15)),
  Band.ribbonRiver: (
    edge: Color(0xFF5F8790), road: Color(0xFF86ABB0), side: Color(0xFF93B4B8), top: Color(0xFFE6F3F3), ink: Color(0xFF24434C)),
  Band.ruinHills: (
    edge: Color(0xFF8D6C36), road: Color(0xFFB48F53), side: Color(0xFFC19C60), top: Color(0xFFF6E3B4), ink: Color(0xFF4B3718)),
  Band.echoMountains: (
    edge: Color(0xFF55506B), road: Color(0xFF7C7793), side: Color(0xFF9A95B4), top: Color(0xFFEAE8F5), ink: Color(0xFF332F47)),
  Band.cloudCap: (
    edge: Color(0xFF8FAAD6), road: Color(0xFFB9CDEC), side: Color(0xFFA9C0E4), top: Color(0xFFFFFFFF), ink: Color(0xFF3B5688)),
};

final _bands = _looks.keys.toList();

Band _own(Band band) => _looks.containsKey(band) ? band : (band == Band.deep ? Band.sunnyShore : Band.cloudCap);

/// The road under the tiles: its edge, then its top.
({Color edge, Color road}) roadColors(Band band) {
  final l = _looks[_own(band)]!;
  return (edge: l.edge, road: l.road);
}

/// Where [band]'s tile is on [roadSheet]; [letter] for the letter alone.
Rect stoneRect(Band band, {String? letter}) {
  final col = letter == null ? 0 : 1 + (letter.codeUnitAt(0) - 65).clamp(0, 25);
  return Rect.fromLTWH(col * kStoneCell, _bands.indexOf(_own(band)) * kStoneCell, kStoneCell, kStoneCell);
}

ui.Image? _sheet;
ui.Image roadSheet() => _sheet ??= _draw();

ui.Image _draw() {
  final rec = ui.PictureRecorder(), canvas = Canvas(rec);
  for (final (row, look) in _looks.values.indexed) {
    final y = row * kStoneCell;
    final tile = RRect.fromLTRBR(5, y + 4, kStoneCell - 5, y + kStoneCell - 10, const Radius.circular(17));
    canvas
      ..drawRRect(tile.shift(const Offset(0, 6)), Paint()..color = look.side)
      ..drawRRect(tile, Paint()..color = look.top);
    for (var i = 0; i < 26; i++) {
      final tp = TextPainter(
        text: TextSpan(
            text: String.fromCharCode(65 + i),
            style: TextStyle(fontFamily: 'LilitaOne', fontSize: 60, height: 1, color: look.ink)),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      tp.paint(canvas, Offset((1.5 + i) * kStoneCell - tp.width / 2, y + kStoneCell / 2 - tp.height / 2 - 3));
      tp.dispose();
    }
  }
  return rec.endRecording().toImageSync((27 * kStoneCell).round(), (_looks.length * kStoneCell).round());
}
