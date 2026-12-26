import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';

// spec-37: the game pictures, drawn in code in the same soft, flat style as
// the island, villagers and planet (they replace four generated JPGs).

enum FairScene { pond, balloon, slide, bottle }

/// A duck afloat, looking left (or right when [flip]), with room on its back
/// for the letter it carries, whose middle is the middle of the box.
class DuckPainter extends CustomPainter {
  const DuckPainter({this.flip = false});
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (flip) canvas.scale(-1, 1);
    final ink = Paint()
      ..color = WColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    // The ring it makes on the water.
    canvas.drawOval(Rect.fromCenter(center: const Offset(1, 27), width: 76, height: 16),
        Paint()..color = const Color(0x55FFFFFF));
    final body = Path()
      ..moveTo(-29, 8)
      ..cubicTo(-30, 27, -14, 29, 2, 29)
      ..cubicTo(22, 29, 32, 20, 35, 1)
      ..cubicTo(28, 6, 22, 5, 16, 4)
      ..lineTo(-18, 4)
      ..close();
    // Head, beak and eye.
    final beak = Path()
      ..moveTo(-34, -12)
      ..quadraticBezierTo(-45, -11, -44, -6)
      ..quadraticBezierTo(-37, -3, -32, -6)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF58B3C));
    canvas.drawPath(beak, ink);
    final head = Path()..addOval(Rect.fromCircle(center: const Offset(-26, -10), radius: 11.5));
    final neck = Path()
      ..moveTo(-33, -2)
      ..lineTo(-16, -5)
      ..quadraticBezierTo(-17, 4, -8, 8)
      ..lineTo(-29, 14)
      ..close();
    final duck = Path.combine(PathOperation.union, Path.combine(PathOperation.union, body, neck), head);
    canvas.drawPath(duck, Paint()..color = const Color(0xFFFFD65C));
    canvas.drawPath(duck, ink);
    // The wing (under the letter until it is picked).
    final wing = Path()
      ..moveTo(-8, 10)
      ..quadraticBezierTo(2, 24, 18, 11);
    canvas.drawPath(wing, ink);
    canvas.drawCircle(const Offset(-29, -13), 2.2, Paint()..color = WColors.ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(DuckPainter old) => old.flip != flip;
}

class FairSceneView extends StatelessWidget {
  const FairSceneView({super.key, required this.scene, this.fit = StackFit.expand});
  final FairScene scene;
  final StackFit fit;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: FairScenePainter(scene),
        child: const SizedBox.expand(),
      );
}

class FairScenePainter extends CustomPainter {
  FairScenePainter(this.scene);
  final FairScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    switch (scene) {
      case FairScene.pond:
        _pond(canvas, size);
      case FairScene.balloon:
        _balloon(canvas, size);
      case FairScene.slide:
        _slide(canvas, size);
      case FairScene.bottle:
        _bottle(canvas, size);
    }
  }

  Paint _p(Color c) => Paint()..color = c;

  Paint _outline(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  void _sky(Canvas canvas, Size s, Color top, Color bottom) {
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom])
            .createShader(Offset.zero & s),
    );
  }

  void _cloud(Canvas canvas, Offset c, double r) {
    final p = _p(Colors.white.withOpacity(0.9));
    canvas.drawCircle(c, r, p);
    canvas.drawCircle(c + Offset(r * 0.9, r * 0.2), r * 0.75, p);
    canvas.drawCircle(c + Offset(-r * 0.9, r * 0.25), r * 0.65, p);
  }

  // ── Duck Pond: water, two lily pads, reeds at the edges ─────────────────
  void _pond(Canvas canvas, Size s) {
    _sky(canvas, s, const Color(0xFF7FD1D6), const Color(0xFF3FA7B8));
    final ripple = _outline(Colors.white.withOpacity(0.35), 2);
    for (var i = 0; i < 6; i++) {
      final y = s.height * (0.12 + i * 0.16);
      final path = Path()..moveTo(s.width * 0.05, y);
      for (var x = 0.05; x < 0.95; x += 0.1) {
        path.quadraticBezierTo(s.width * (x + 0.025), y - 5, s.width * (x + 0.05), y);
        path.quadraticBezierTo(s.width * (x + 0.075), y + 5, s.width * (x + 0.1), y);
      }
      canvas.drawPath(path, ripple);
    }
    // Two lily pads in the quiet corners (the ducks are drawn over the water).
    for (final (x, y) in [(0.36, 0.33), (0.68, 0.68)]) {
      final c = Offset(x * s.width, y * s.height);
      canvas.drawOval(Rect.fromCenter(center: c, width: 34, height: 15), _p(const Color(0xFF5BAA5E)));
      canvas.drawOval(Rect.fromCenter(center: c.translate(0, -2), width: 29, height: 11), _p(const Color(0xFF79C47A)));
    }
    for (final x in [0.03, 0.08, 0.93, 0.97]) {
      for (var k = 0; k < 3; k++) {
        final bx = s.width * (x + k * 0.012);
        canvas.drawLine(Offset(bx, s.height), Offset(bx + (k - 1) * 4, s.height * 0.78),
            _outline(const Color(0xFF3F8F4C), 3));
        canvas.drawOval(Rect.fromCenter(center: Offset(bx + (k - 1) * 4, s.height * 0.76), width: 6, height: 16),
            _p(const Color(0xFF8B5A2B)));
      }
    }
  }

  // ── Big Balloon: sky, clouds, a striped balloon, a basket for the bags ──
  void _balloon(Canvas canvas, Size s) {
    _sky(canvas, s, const Color(0xFF6FC1F0), const Color(0xFFCFEBFA));
    _cloud(canvas, Offset(s.width * 0.14, s.height * 0.2), s.width * 0.05);
    _cloud(canvas, Offset(s.width * 0.86, s.height * 0.3), s.width * 0.06);
    _cloud(canvas, Offset(s.width * 0.8, s.height * 0.08), s.width * 0.04);
    final cx = s.width * 0.5;
    final top = s.height * 0.04;
    final w = s.width * 0.3;
    final h = s.height * 0.62;
    final body = Rect.fromLTWH(cx - w / 2, top, w, h);
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    const stripes = [Color(0xFFE9573F), Color(0xFFFFF3D6), Color(0xFFF6B93B), Color(0xFFFFF3D6)];
    for (var i = 0; i < 8; i++) {
      canvas.drawRect(Rect.fromLTWH(body.left + i * w / 8, top, w / 8 + 1, h), _p(stripes[i % stripes.length]));
    }
    canvas.restore();
    canvas.drawOval(body, _outline(WColors.ink, 3));
    final basket = Rect.fromLTWH(s.width * 0.33, s.height * 0.76, s.width * 0.34, s.height * 0.2);
    for (final dx in [0.0, 0.34]) {
      canvas.drawLine(Offset(cx + (dx == 0 ? -w * 0.28 : w * 0.28), top + h * 0.9),
          Offset(basket.left + dx * s.width, basket.top), _outline(WColors.ink, 2));
    }
    final rr = RRect.fromRectAndRadius(basket, const Radius.circular(10));
    canvas.drawRRect(rr, _p(const Color(0xFFC98B4B)));
    canvas.drawRRect(rr, _outline(WColors.ink, 3));
    canvas.drawLine(Offset(basket.left + 4, basket.top + basket.height * 0.35),
        Offset(basket.right - 4, basket.top + basket.height * 0.35), _outline(const Color(0xFF8B5A2B), 2));
  }

  // ── Helter Skelter: a green hill with a tall painted slide ──────────────
  void _slide(Canvas canvas, Size s) {
    _sky(canvas, s, const Color(0xFF8ED4F5), const Color(0xFFD9F1FB));
    _cloud(canvas, Offset(s.width * 0.82, s.height * 0.16), s.width * 0.05);
    final hill = Path()
      ..moveTo(0, s.height * 0.78)
      ..quadraticBezierTo(s.width * 0.5, s.height * 0.55, s.width, s.height * 0.8)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(hill, _p(const Color(0xFF8CCB5E)));
    // The tower and its spiral slide.
    final x0 = s.width * 0.36, x1 = s.width * 0.64;
    final tower = Rect.fromLTRB(x0, s.height * 0.1, x1, s.height * 0.88);
    canvas.drawRRect(RRect.fromRectAndRadius(tower, const Radius.circular(10)), _p(const Color(0xFFF3E3C3)));
    for (var i = 0; i < 4; i++) {
      final y = tower.top + i * tower.height / 4;
      final path = Path()
        ..moveTo(i.isEven ? x0 : x1, y + 6)
        ..lineTo(i.isEven ? x1 : x0, y + tower.height / 4 - 6);
      canvas.drawPath(path, _outline(i.isEven ? const Color(0xFFE9573F) : const Color(0xFF3F8AD9), 14));
    }
    canvas.drawRRect(RRect.fromRectAndRadius(tower, const Radius.circular(10)), _outline(WColors.ink, 3));
    final flag = Path()
      ..moveTo(s.width * 0.5, tower.top)
      ..lineTo(s.width * 0.5, tower.top - 26)
      ..lineTo(s.width * 0.58, tower.top - 20)
      ..lineTo(s.width * 0.5, tower.top - 14);
    canvas.drawPath(flag, _p(const Color(0xFFF6B93B)));
    canvas.drawLine(Offset(s.width * 0.5, tower.top), Offset(s.width * 0.5, tower.top - 28), _outline(WColors.ink, 2));
  }

  // ── Bottle Words: a strip of sea with a bobbing-ready bottle ────────────
  void _bottle(Canvas canvas, Size s) {
    _sky(canvas, s, const Color(0xFF7CCBF0), const Color(0xFF3F9FD8));
    final wave = _outline(Colors.white.withOpacity(0.45), 2.5);
    for (var row = 0; row < 3; row++) {
      final y = s.height * (0.45 + row * 0.22);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x < s.width; x += 40) {
        path.quadraticBezierTo(x + 10, y - 5, x + 20, y);
        path.quadraticBezierTo(x + 30, y + 5, x + 40, y);
      }
      canvas.drawPath(path, wave);
    }
    final c = Offset(s.width * 0.5, s.height * 0.58);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.5);
    final glass = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 62, height: 26), const Radius.circular(12));
    canvas.drawRRect(glass, _p(const Color(0xCCBFEFEA)));
    canvas.drawRRect(glass, _outline(WColors.ink, 2.5));
    canvas.drawRect(Rect.fromCenter(center: const Offset(-36, 0), width: 14, height: 11), _p(const Color(0xFFC98B4B)));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(4, 0), width: 22, height: 12), const Radius.circular(3)),
        _p(const Color(0xFFFFF3D6)));
    canvas.restore();
    canvas.drawArc(Rect.fromCenter(center: c.translate(0, 14), width: 76, height: 14), 0, math.pi, false, wave);
  }

  @override
  bool shouldRepaint(FairScenePainter oldDelegate) => oldDelegate.scene != scene;
}
