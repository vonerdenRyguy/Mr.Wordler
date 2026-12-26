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

/// Gathers the corners and triangles of one drawing of the ground, a layer at
/// a time, and only where there is any of that layer.
class GroundMesh {
  final _colors = [for (var i = 0; i < _layers; i++) <int>[]];
  final _order = [for (var i = 0; i < _layers; i++) <int>[]];
  final _at = <double>[];

  /// A corner: where it is on the ground in squares (what the patches are laid
  /// along), and its colours from [groundAt].
  void corner(double across, double down, List<(double, double, double, double)> ground, double much) {
    _at
      ..add(across)
      ..add(down);
    for (var i = 0; i < _layers; i++) {
      _colors[i].add(groundColor(ground[i], much));
    }
  }

  void triangle(int a, int b, int c) {
    for (var i = 0; i < _layers; i++) {
      final of = _colors[i];
      if ((of[a] | of[b] | of[c]) >>> 24 == 0) continue;
      _order[i]
        ..add(a)
        ..add(b)
        ..add(c);
    }
  }

  void paint(ui.Canvas canvas, GlobeArt art, Float32List positions, {ui.ColorFilter? light}) {
    for (var i = 0; i < _layers; i++) {
      if (_order[i].isEmpty) continue;
      final picture = _picture(art, i), k = GlobeArt.grassCells / picture.width;
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, positions,
            textureCoordinates: Float32List.fromList(_at),
            colors: Int32List.fromList(_colors[i]),
            indices: Uint16List.fromList(_order[i])),
        ui.BlendMode.modulate,
        ui.Paint()
          ..colorFilter = light
          ..shader = ui.ImageShader(picture, ui.TileMode.repeated, ui.TileMode.repeated,
              Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
              filterQuality: ui.FilterQuality.medium),
      );
    }
  }
}
