import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'globe_art.dart';

/// spec-22 E: one picture from the planet's sprite sheet, for cards and the
/// Journal. With [silhouette] it is a flat shape in that colour (a building
/// not made yet). Shows [fallback] until the art is loaded (and in tests).
class SpritePicture extends StatelessWidget {
  const SpritePicture(this.sprite, {super.key, this.silhouette, this.crop, required this.fallback});

  final GlobeSprite sprite;
  final Color? silhouette;
  final Widget fallback;

  /// Only this part of the sprite's 384 px cell (a square around a small one).
  final Rect? crop;

  @override
  Widget build(BuildContext context) {
    final art = GlobeArt.loaded;
    if (art == null) return fallback;
    return CustomPaint(
      painter: _SpritePainter(art.sprites, crop?.shift(sprite.rect.topLeft) ?? sprite.rect, silhouette),
      size: Size.infinite,
    );
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.image, this.src, this.silhouette);

  final ui.Image image;
  final Rect src;
  final Color? silhouette;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final dst = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (silhouette != null) paint.colorFilter = ColorFilter.mode(silhouette!, BlendMode.srcIn);
    canvas.drawImageRect(image, src, dst, paint);
  }

  @override
  bool shouldRepaint(_SpritePainter old) => old.image != image || old.src != src || old.silhouette != silhouette;
}
