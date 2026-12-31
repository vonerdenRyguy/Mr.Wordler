import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Mr. Wordler's gold coin, the same one wherever coins are shown: a milled
/// gold rim round a face with a star pressed into it.
class GoldCoin extends StatelessWidget {
  const GoldCoin({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: const _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter();

  static const _light = Color(0xFFFFE58A), _gold = Color(0xFFFFC93C), _deep = Color(0xFFE79A1B), _edge = Color(0xFFB86E0A);

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero), r = size.shortestSide / 2;
    // Thin enough to stay clear on a chip, and never heavy on a big one.
    final line = (r * .13).clamp(1.2, 3.0).toDouble();
    Shader shade(double radius, List<Color> colors) => LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)
        .createShader(Rect.fromCircle(center: mid, radius: radius));
    canvas
      ..drawCircle(mid, r, Paint()..color = WColors.ink)
      ..drawCircle(mid, r - line, Paint()..shader = shade(r, const [_light, _gold, _deep]))
      ..drawCircle(mid, r * .68, Paint()..color = _edge.withOpacity(.75))
      ..drawCircle(mid + Offset(0, r * .03), r * .62, Paint()..shader = shade(r * .62, const [_gold, _gold, _light]));
    // The star: dark first, a little higher, so it looks pressed in.
    canvas
      ..drawPath(_star(mid - Offset(0, r * .03), r * .47), Paint()..color = _edge)
      ..drawPath(_star(mid + Offset(0, r * .04), r * .43), Paint()..color = const Color(0xFFFFF3BF));
    // A glint on the rim.
    canvas.drawArc(
        Rect.fromCircle(center: mid, radius: r * .8),
        math.pi * 1.08,
        math.pi * .34,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * .1
          ..color = const Color(0xD9FFFFFF));
  }

  static Path _star(Offset mid, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5, q = i.isOdd ? r * .5 : r;
      final p = mid + Offset(math.cos(a), math.sin(a)) * q;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_CoinPainter old) => false;
}
