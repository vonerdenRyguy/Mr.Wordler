import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'globe_art.dart';
import 'planet.dart' show Band;

/// spec-22 E: one picture from the planet's sprite sheet, for cards and the
/// Journal. With [silhouette] it is a flat shape in that colour (a building
/// not made yet). Shows [fallback] until the art is loaded (and in tests).
class SpritePicture extends StatelessWidget {
  const SpritePicture(GlobeSprite this.sprite, {super.key, this.silhouette, this.crop, required this.fallback})
      : homeKind = 0,
        homeBand = Band.sunnyShore;

  /// A villager home (`HomeKind.index`) in [band]'s style, from homes.png.
  const SpritePicture.home(int kind, Band band, {super.key, this.silhouette, this.crop, required this.fallback})
      : sprite = null,
        homeKind = kind,
        homeBand = band;

  final GlobeSprite? sprite;
  final int homeKind;
  final Band homeBand;
  final Color? silhouette;
  final Widget fallback;

  /// Only this part of the sprite's 384 px cell (a square around a small one).
  final Rect? crop;

  @override
  Widget build(BuildContext context) {
    final art = GlobeArt.loaded;
    if (art == null) return fallback;
    final one = sprite;
    return CustomPaint(
      painter: one == null
          ? _SpritePainter(art.homes, homeArtRect(homeKind, homeBand), silhouette)
          : _SpritePainter(art.sprites, crop?.shift(one.rect.topLeft) ?? one.rect, silhouette),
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
