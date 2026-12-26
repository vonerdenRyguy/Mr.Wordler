import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'globe_art.dart';
import 'planet.dart';

/// What the ground is made of close to, over the painted map: patches that
/// repeat (GlobeArt), each in the colour and the thickness it has there.
enum GroundLayer { grass, sand, rock, water }

final _layers = GroundLayer.values.length;

ui.Image _picture(GlobeArt art, int layer) => switch (GroundLayer.values[layer]) {
      GroundLayer.grass => art.grass,
      GroundLayer.sand => art.sand,
      GroundLayer.rock => art.rock,
      GroundLayer.water => art.water,
    };

/// The colour (red, green, blue, how much; 0-1) of each layer at a spot on the
/// board. [sea]: a harbor's open bay, or the Deep.
List<(double, double, double, double)> groundAt(double row, double col, {required bool sea}) {
  final d = math.sqrt(math.pow(row - kLanternRow, 2) + math.pow(col - kLanternCol, 2));
  double ramp(double a, double b) => ((d - a) / (b - a)).clamp(0.0, 1.0).toDouble();
  final deep = d > kShoreEdge;
  if (sea && !deep) return const [(0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (1, 1, 1, 0.34)];
  // Soft patches everywhere, so no edge is a ring.
  final wave = math.sin(row * 0.21 + math.sin(col * 0.17) * 1.6) * math.cos(col * 0.19 + math.sin(row * 0.13) * 1.8);
  final off = (d - 117.5).abs(); // from the middle of the Ribbon River
  final bank = (1 - (off - 3) / 2).clamp(0.0, 1.0).toDouble(), river = (1 - (off - 1.2) / 1.2).clamp(0.0, 1.0).toDouble();
  final beach = ramp(kShoreEdge - 13 + wave, kShoreEdge - 9 + wave) * (1 - ramp(kShoreEdge - 2, kShoreEdge + 0.5));
  final snow = 1 - ramp(35 + wave * 2, 42 + wave * 2);
  final rock = ramp(35 + wave * 2, 42 + wave * 2) * (1 - ramp(74 + wave * 3, 84 + wave * 3));
  final woods = 1 - ramp(164, 170), hills = 1 - ramp(110, 116);
  final light = 0.95 + 0.07 * wave;
  double mix(double a, double b, double c) => (a + (b - a) * woods) * (1 - hills) + c * hills;
  final green = (1 - ramp(kShoreEdge - 13 + wave, kShoreEdge - 9 + wave)) * ramp(74 + wave * 3, 84 + wave * 3) * (1 - bank);
  return [
    (mix(0.98, 0.66, 0.98) * light, mix(1.0, 0.84, 0.92) * light, mix(0.92, 0.66, 0.66) * light, green * (0.94 - 0.33 * hills)),
    // Sand at the shore, and drifts of snow at the top.
    snow > 0 ? (0.95 * light, 0.97 * light, 1.0, 0.78 * snow) : (1.0 * light, 0.90 * light, 0.66 * light, 0.72 * beach),
    (0.93 * light, 0.87 * light, 0.84 * light, 0.6 * rock),
    (1, 1, 1, deep ? 0.34 * ramp(kShoreEdge + 3, kShoreEdge + 8) * (1 - 0.5 * ramp(250, 300)) : 0.26 * river),
  ];
}

/// [c] as a colour, with only [much] of it.
int groundColor((double, double, double, double) c, double much) {
  int part(double v) => (v * 255).round().clamp(0, 255);
  return part(c.$4 * much) << 24 | part(c.$1) << 16 | part(c.$2) << 8 | part(c.$3);
}

/// The same as one number, full strength.
List<int> groundColors(List<(double, double, double, double)> ground) => [for (final c in ground) groundColor(c, 1)];

/// Gathers the corners and triangles of one drawing of the ground, a layer at
/// a time, and only where there is any of that layer. What it gathers in is
/// kept from drawing to drawing, so sliding makes nothing anew.
class GroundMesh {
  GroundMesh() {
    _corners = 0;
    _counts.fillRange(0, _layers, 0);
  }

  static Float32List _at = Float32List(4096);
  static final _colors = [for (var i = 0; i < _layers; i++) Int32List(2048)];
  static final _order = [for (var i = 0; i < _layers; i++) Uint16List(8192)];
  static final _counts = Int32List(_layers);
  static int _corners = 0;

  /// A corner: where it is on the ground in squares (what the patches are laid
  /// along), and its colours from [groundColors].
  void corner(double across, double down, List<int> ground, double much) {
    final n = _corners++;
    if (n * 2 + 2 > _at.length) {
      _at = Float32List(_at.length * 2)..setAll(0, _at);
      for (var i = 0; i < _layers; i++) {
        _colors[i] = Int32List(_colors[i].length * 2)..setAll(0, _colors[i]);
      }
    }
    _at[n * 2] = across;
    _at[n * 2 + 1] = down;
    for (var i = 0; i < _layers; i++) {
      final c = ground[i];
      _colors[i][n] = much >= 1 ? c : ((c >>> 24) * much).round() << 24 | c & 0xFFFFFF;
    }
  }

  void triangle(int a, int b, int c) {
    for (var i = 0; i < _layers; i++) {
      final of = _colors[i];
      if ((of[a] | of[b] | of[c]) & 0xFF000000 == 0) continue;
      final n = _counts[i];
      if (n + 3 > _order[i].length) _order[i] = Uint16List(_order[i].length * 2)..setAll(0, _order[i]);
      final to = _order[i];
      to[n] = a;
      to[n + 1] = b;
      to[n + 2] = c;
      _counts[i] = n + 3;
    }
  }

  void paint(ui.Canvas canvas, GlobeArt art, Float32List positions) {
    final at = Float32List.sublistView(_at, 0, _corners * 2);
    for (var i = 0; i < _layers; i++) {
      if (_counts[i] == 0) continue;
      final picture = _picture(art, i), k = GlobeArt.grassCells / picture.width;
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, positions,
            textureCoordinates: at,
            colors: Int32List.sublistView(_colors[i], 0, _corners),
            indices: Uint16List.sublistView(_order[i], 0, _counts[i])),
        ui.BlendMode.modulate,
        ui.Paint()
          ..shader = ui.ImageShader(picture, ui.TileMode.repeated, ui.TileMode.repeated,
              Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
              filterQuality: ui.FilterQuality.medium),
      );
    }
  }
}
